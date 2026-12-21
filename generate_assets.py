"""Generate glyph sheets (upper/lower/punctuation) and TD2 icons for DIVIhud 2.7.0.

Supports dual font profiles:
  - 'borda' (default): local Borda Medium.ttf (private build)
  - 'ofl': SIL OFL 1.1 Rajdhani (public redistribution build, ships licenses/OFL.txt)
"""
import argparse
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

from local_config import get_path, get_paths

ROOT = Path(__file__).resolve().parent
FONT_CANDIDATES = get_paths(
    "borda_fonts",
    "DIVIHUD_BORDA_FONTS",
    (
        Path.home() / "Downloads" / "borda-cufonfonts" / "Borda Medium.ttf",
        Path.home() / "Downloads" / "borda-cufonfonts" / "Borda.ttf",
        ROOT / "fonts" / "Borda Medium.ttf",
        ROOT / "fonts" / "Borda.ttf",
    ),
)
OFL_CANDIDATES = (
    ROOT / "fonts" / "Rajdhani-Medium.ttf",
    ROOT.parent / "fonts" / "Rajdhani-Medium.ttf",
    ROOT / "fonts" / "Rajdhani-Regular.ttf",
    ROOT.parent / "fonts" / "Rajdhani-Regular.ttf",
)
FONT = next((p for p in FONT_CANDIDATES if p.exists()), FONT_CANDIDATES[0])


def resolve_font(font_profile="borda"):
    profile = (font_profile or "borda").lower()
    if profile == "borda":
        path = next((p for p in FONT_CANDIDATES if p.exists()), None)
        if not path:
            raise FileNotFoundError(f"Borda font not found in candidates: {FONT_CANDIDATES}")
        return path, None
    if profile == "ofl":
        path = next((p for p in OFL_CANDIDATES if p.exists()), None)
        if not path:
            raise FileNotFoundError(f"SIL OFL font not found in candidates: {OFL_CANDIDATES}")
        ofl_candidates = (path.parent / "OFL.txt", ROOT / "fonts" / "OFL.txt")
        ofl_license = next((p for p in ofl_candidates if p.exists()), None)
        if not ofl_license:
            raise FileNotFoundError(f"OFL.txt license not found near {path}")
        return path, ofl_license
    raise ValueError(f"Unsupported font profile: {font_profile!r} (expected 'borda' or 'ofl')")
HUNTER_UI = get_path(
    "hunter_ui_spritesheets",
    "DIVIHUD_HUNTER_UI",
    ROOT / "base" / "spritesheets",
)

CHARACTERS = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz/.,%+-:°!?'\"();_"
PLATES = {}
ICONS = ("icon_grenade", "icon_stim", "icon_warn_x")

# (filename, row, col) on 8x8 1024x1024 spritesheets (128x128 per tile)
TD2_ICON_TILES = {
    "icon_grenade": ("ui_hud_elements_spritesheet.png", 2, 0),
    "icon_stim": ("ui_hud_notifications.png", 5, 0),
    "icon_warn_x": ("ui_hud_notifications.png", 0, 2),
}


def _extract_td2_tile(name, size=64, pad_frac=0.10):
    spec = TD2_ICON_TILES.get(name)
    if not spec:
        return None
    filename, row, col = spec
    path = HUNTER_UI / filename
    if not path.exists():
        return None
    sheet = Image.open(path)
    if sheet.mode == "L":
        src = sheet
    else:
        src = sheet.convert("RGBA").getchannel("R")
    tile = src.crop((col * 128, row * 128, (col + 1) * 128, (row + 1) * 128))
    bbox = tile.point(lambda p: 255 if p > 8 else 0).getbbox()
    if not bbox:
        return None
    cropped = tile.crop(bbox)
    cw, ch = cropped.size
    inner = max(1, round(size * (1 - 2 * pad_frac)))
    scale = inner / max(cw, ch)
    nw, nh = max(1, round(cw * scale)), max(1, round(ch * scale))
    resized = cropped.resize((nw, nh), Image.Resampling.LANCZOS)
    alpha = Image.new("L", (size, size), 0)
    alpha.paste(resized, ((size - nw) // 2, (size - nh) // 2))
    rgba = Image.new("RGBA", (size, size), (255, 255, 255, 0))
    rgba.putalpha(alpha)
    return rgba


def _fallback_icon(name, size=64):
    mask = Image.new("L", (128, 128), 0)
    draw = ImageDraw.Draw(mask)
    if name == "icon_grenade":
        draw.rounded_rectangle((29, 41, 101, 111), radius=17, fill=255)
        draw.line([(42, 42), (42, 28), (76, 28), (94, 40)], fill=255, width=10)
        draw.ellipse((71, 12, 93, 34), outline=255, width=7)
        draw.line([(32, 74), (98, 74)], fill=0, width=5)
        draw.line([(61, 47), (61, 103)], fill=0, width=5)
    elif name == "icon_stim":
        draw.polygon([(22, 22), (106, 22), (106, 72), (64, 110), (22, 72)], fill=255)
        draw.rectangle((54, 40, 74, 84), fill=0)
        draw.rectangle((42, 52, 86, 72), fill=0)
    else:
        draw.line((22, 22, 106, 106), fill=255, width=11)
        draw.line((106, 22, 22, 106), fill=255, width=11)
    rgba = Image.new("RGBA", (size, size), (255, 255, 255, 0))
    rgba.putalpha(mask.resize((size, size), Image.Resampling.LANCZOS))
    return rgba


def generate(directory, font_profile="borda"):
    font_path, _ = resolve_font(font_profile)
    directory.mkdir(parents=True, exist_ok=True)
    supersample = 4
    cap = ImageFont.truetype(str(font_path), 64)
    cap_box = cap.getbbox("0", anchor="ls")
    # Reserve vertical headroom for lowercase descenders (g, j, p, q, y, (, ), ,).
    font = ImageFont.truetype(str(font_path), round(64 * 46 * supersample / -cap_box[1]))
    digit_width = max(font.getlength(c) for c in "0123456789")
    metrics = {}
    for char in CHARACTERS:
        name = f"glyph_{ord(char):03}"
        raw_w = digit_width if char.isdigit() else font.getlength(char)
        width = max(6, round(raw_w / supersample) + 2)
        mask = Image.new("L", (width * supersample, 64 * supersample))
        ImageDraw.Draw(mask).text((mask.width / 2, 51 * supersample), char, font=font,
                                  fill=255, anchor="ms")
        size = (32 if width <= 42 else 64, 64)
        rgba = Image.new("RGBA", size, (255, 255, 255, 0))
        rgba.putalpha(mask.resize(size, Image.Resampling.LANCZOS))
        rgba.save(directory / f"{name}.png")
        metrics[char] = width / 64

    for name in ICONS:
        pad = 0.16 if name == "icon_warn_x" else 0.08
        rgba = _extract_td2_tile(name, size=64, pad_frac=pad)
        if rgba is None:
            print(f"[warn] Hunter spritesheet missing for {name}; using procedural fallback")
            rgba = _fallback_icon(name, size=64)
        rgba.save(directory / f"{name}.png")
    return metrics


def lua_metrics(metrics):
    return "{\n" + "".join(
        f"    [{ord(char)}] = {{{width:.6f}, 'glyph_{ord(char):03}'}},\n"
        for char, width in metrics.items()
    ) + "}"


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--font-profile", choices=("borda", "ofl"), default="borda")
    parser.add_argument("--out", type=Path, default=ROOT / "build" / "generated")
    args = parser.parse_args()
    generate(args.out, font_profile=args.font_profile)
