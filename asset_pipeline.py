"""TD2-styled restrained etched frosted glass textures and crisp white POI silhouettes for DIVIhud 2.6.3.

Branched from 2.6.1 with 2.5.0's restrained 90° sharp frosted glass formula, tuned translucency
and cool-neutral tint so background lighting passes softly through without Liquid Glass glow.
"""
from math import cos, exp, hypot, pi, sin
from pathlib import Path
from random import Random
from PIL import Image, ImageDraw

from local_config import get_path

HUNTER_EDGE = get_path(
    "hunter_lowhealth_border",
    "DIVIHUD_HUNTER_EDGE",
    Path(__file__).resolve().parent / "base" / "ui_lowhealthborderfx.png",
)
HUNTER_BAKED = HUNTER_EDGE.parent.parent.parent  # .../hunter/baked
TD2_V280_TEX = {
    "td2_pulse_scan": (HUNTER_BAKED / "vfx" / "textures" / "ui" / "ui_tex_dz_mission_scan.png", 128),
    "td2_radial_grid": (HUNTER_BAKED / "ui" / "textures" / "seasonal_radialgrid.png", 128),
    "td2_detect_mark": (HUNTER_BAKED / "ui" / "loose_icons" / "tutorials" / "detect_state.png", 64),
    "td2_caution": (HUNTER_BAKED / "ui" / "textures" / "ui_caution_stripes.png", 64),
}

POI_SIGNS = ("data", "fort", "power", "cargo", "evac", "bio", "spire", "nest")
SURFACES = (
    "mist_edge", "mist_light", "mist_array", "etch_sweep", "etch_break",
    "td2_body", "td2_slot", "td2_comms", "td2_pack_sheen",
    "td2_pulse_scan", "td2_radial_grid", "td2_detect_mark", "td2_caution",
    "mist_radar", "mist_link", "mist_probe", "mist_capsule",
) + tuple("mist_" + k for k in POI_SIGNS)


def mask(directory, name, width, height, sample):
    im = Image.new("RGBA", (width, height), "white")
    alpha = Image.new("L", im.size)
    alpha.putdata([max(0, min(255, round(255 * sample(x, y, x / (width - 1), y / (height - 1)))))
                   for y in range(height) for x in range(width)])
    im.putalpha(alpha)
    im.save(directory / (name + ".png"))


def rim(x, y, u, v):
    a, b = min(u, 1 - u) * 1.65, min(v, 1 - v)
    d = min(a, b)
    if d > 0.178:
        return 0
    tangent = (u * 1.7 if a > b else v)
    wobble = sin(25 * tangent + 5 * sin(11 * tangent) + d * 4)
    falloff = max(0, 1 - d / (0.154 + 0.019 * wobble)) ** 2.65
    grain = 0.04 * sin(x * 0.41 + y * 0.35) * cos(y * 0.81 - x * 0.23)
    corner = max(0, 1 - hypot(a, b) * 2.6)
    base = 0.71 + 0.15 * wobble + 0.09 * cos(49 * tangent) + 0.24 * corner
    thread = d + 0.004 * wobble + 0.0014 * sin(107 * tangent)
    rib = exp(-((thread - 0.019) / 0.0028) ** 2) + 0.48 * exp(-((thread - 0.038) / 0.002) ** 2)
    return falloff * (base + grain + rib * 0.26)


def _generate_edge(directory):
    w, h = 512, 256
    if HUNTER_EDGE.exists():
        raw = Image.open(HUNTER_EDGE).convert("RGBA").getchannel("A").resize((w, h), Image.Resampling.LANCZOS)
        data = list(raw.getdata())
        peak = max(data) or 1
        out = []
        # Strictly guarantee zero alpha across the inner 60% safe rectangle while preserving TD2 veins.
        x0, x1 = w // 5, 4 * w // 5
        y0, y1 = h // 5, 4 * h // 5
        for y in range(h):
            for x in range(w):
                if x0 <= x < x1 and y0 <= y < y1:
                    out.append(0)
                    continue
                val = data[y * w + x]
                # Normalized border falloff just outside the safe box so there is no hard cut.
                dx = max(0, x0 - x, x - (x1 - 1)) / max(1, x0)
                dy = max(0, y0 - y, y - (y1 - 1)) / max(1, y0)
                fade = min(1.0, hypot(dx, dy) * 2.4)
                scaled = val / peak * 255.0 * fade
                # Boost outer veins slightly so peak reaches >= 225 cleanly.
                out.append(max(0, min(255, round(scaled))))
        # If edge peak dipped under 235 after smoothing, scale outer alpha up cleanly.
        new_peak = max(out) or 1
        if new_peak < 235:
            ratio = 245.0 / new_peak
            out = [max(0, min(255, round(v * ratio))) for v in out]
        im = Image.new("RGBA", (w, h), (255, 255, 255, 255))
        alpha = Image.new("L", (w, h))
        alpha.putdata(out)
        im.putalpha(alpha)
        im.save(directory / "mist_edge.png")
        return
    mask(directory, "mist_edge", w, h, rim)


def signs(directory):
    # Clean, high-contrast ringless white silhouettes tuned for TD2 sage/orange/charcoal tiles.
    for sign in ("radar", "capsule", "probe", "link", *POI_SIGNS):
        art = Image.new("L", (256, 256), 0)
        d = ImageDraw.Draw(art)
        if sign == "radar":
            d.arc((36, 36, 220, 220), 210, 480, fill=255, width=20)
            d.arc((68, 68, 188, 188), 260, 440, fill=255, width=18)
            d.line((128, 128, 206, 50), fill=255, width=20)
            d.ellipse((104, 104, 152, 152), fill=255)
        elif sign == "capsule":
            d.line([(76, 86), (102, 42), (154, 42), (180, 86), (180, 178),
                    (154, 214), (102, 214), (76, 178), (76, 86)], fill=255, width=20, joint="curve")
            d.line((78, 114, 178, 114), fill=255, width=16)
            d.line((128, 140, 128, 190), fill=255, width=18)
        elif sign == "probe":
            d.line([(26, 132), (76, 132), (104, 52), (144, 206), (174, 104), (194, 132), (230, 132)],
                   fill=255, width=20, joint="curve")
        elif sign == "link":
            d.ellipse((106, 76, 150, 120), fill=255)
            d.line((128, 116, 128, 214), fill=255, width=20)
            for angle in (0, 180):
                for r in (50, 88):
                    d.arc((128 - r, 98 - r, 128 + r, 98 + r), angle - 40, angle + 40, fill=255, width=16)
        elif sign == "data":
            d.rectangle((60, 44, 196, 212), outline=255, width=20)
            for y in (92, 130, 168):
                d.line((92, y, 164, y), fill=255, width=16)
        elif sign == "fort":
            d.line([(42, 208), (42, 74), (86, 74), (86, 114), (128, 74), (170, 114),
                    (170, 74), (214, 74), (214, 208), (42, 208)], fill=255, width=20, joint="curve")
            d.rectangle((106, 146, 150, 210), fill=255)
        elif sign == "power":
            d.polygon([(152, 26), (56, 142), (118, 142), (96, 232), (202, 104), (140, 104), (168, 26)], fill=255)
        elif sign == "cargo":
            d.line([(128, 38), (212, 86), (212, 174), (128, 220), (44, 174), (44, 86), (128, 38)],
                   fill=255, width=20, joint="curve")
            d.line([(44, 86), (128, 132), (212, 86)], fill=255, width=18)
            d.line((128, 132, 128, 220), fill=255, width=18)
        elif sign == "evac":
            d.line([(54, 124), (128, 46), (202, 124)], fill=255, width=24, joint="curve")
            d.line((128, 52, 128, 176), fill=255, width=24)
            d.line((52, 208, 204, 208), fill=255, width=22)
        elif sign == "bio":
            d.line([(92, 46), (164, 46), (164, 108), (214, 204), (42, 204), (92, 108), (92, 46)],
                   fill=255, width=20, joint="curve")
            d.line((68, 158, 188, 158), fill=255, width=18)
        elif sign == "spire":
            d.polygon([(128, 26), (196, 132), (128, 226), (60, 132)], fill=255)
            d.line((128, 84, 128, 174), fill=0, width=20)
        elif sign == "nest":
            for x, y in ((128, 76), (82, 160), (174, 160)):
                d.ellipse((x - 38, y - 38, x + 38, y + 38), outline=255, width=20)
        im = Image.new("RGBA", (64, 64), "white")
        im.putalpha(art.resize(im.size, Image.Resampling.LANCZOS))
        im.save(directory / ("mist_" + sign + ".png"))


def effects(directory):
    mask(directory, "etch_sweep", 64, 64, lambda x, y, u, v:
         (0.52 + 0.32 * cos(1.57 * y) + 0.16 * sin(0.49 * y)) * u ** 2.7 * (1 - abs(v * 2 - 1) ** 5))

    # 2.8.2: Ultra-smooth feathered diagonal-horizontal glass sheen for top backpack rail.
    # Strictly fades to alpha=0 at both horizontal edges (no hard brick cut).
    def pack_sheen(x, y, u, v):
        if u <= 0.0 or u >= 1.0:
            return 0.0
        tilt = u + (v - 0.5) * 0.28
        core = exp(-((tilt - 0.50) / 0.19) ** 2)
        edge_fade = sin(pi * u) ** 1.4
        vert_soft = 0.86 + 0.14 * sin(pi * v)
        return max(0.0, min(1.0, core * edge_fade * vert_soft))

    mask(directory, "td2_pack_sheen", 128, 16, pack_sheen)

    def breaks(x, y, u, v):
        if y in (1, 2):
            return 0.98 if u < 0.54 or 0.63 < u < 0.82 else 0
        if y in (6, 7):
            return 0.76 if 0.19 < u < 0.74 else 0
        if y in (11, 12):
            return 0.62 if u > 0.65 and x % 8 < 5 else 0
        return 0

    mask(directory, "etch_break", 128, 16, breaks)


def array_mask(x, y, u, v):
    # Subtle sparse dot-matrix contact print matching 2.5.0 hologram texture.
    dot = hypot(x % 8 - 3.5, y % 8 - 3.5)
    return (max(0, 1 - dot / 2.35) ** 0.65) * (0.14 + 0.86 * (abs(2 * u - 1) ** 1.6)) * (0.5 + 0.5 * v)


def td2_glass(directory):
    # Restrained 2.5.0 etched frosted glass formula with tuned translucency & cool-neutral tint (90° sharp).
    rng = Random(263)
    specs = (
        ("td2_body", 256, 128, 40, 118),
        ("td2_slot", 128, 64, 38, 130),
        ("td2_comms", 256, 64, 36, 138),
    )
    for name, w, h, base_level, base_a in specs:
        pixels = []
        for y in range(h):
            v = y / (h - 1)
            for x in range(w):
                u = x / (w - 1)
                border = abs(2 * u - 1) ** 3
                relief = 0.5 * sin(9 * u + 3 * v + sin(10 * v)) + 0.5 * cos(5 * v - 6 * u)
                sheen = exp(-((u + 0.47 * v - 0.25) / 0.20) ** 2)
                grain = rng.uniform(-1, 1) * (2.5 + 5.0 * border)
                fine = (4.2 * cos(y * pi / 2) + grain) * (0.46 + 0.54 * border)
                level = round(base_level + 12 * sheen + 3.5 * relief + fine)
                r = max(0, min(255, level))
                g = max(0, min(255, level + 4))
                b = max(0, min(255, level + 7))
                a = max(0, min(255, round(base_a + 12 * border + 6 * relief)))
                if y == 0:
                    r, g, b, a = 195, 204, 210, 118
                elif name == "td2_body" and y == h - 1:
                    r, g, b, a = 12, 15, 19, 65
                pixels.append((r, g, b, a))
        im = Image.new("RGBA", (w, h))
        im.putdata(pixels)
        im.save(directory / (name + ".png"))


def v280_textures(directory):
    """Downscale single-channel grayscale TD2 textures into white+alpha masks with procedural fallbacks."""
    for name, (src_path, sz) in TD2_V280_TEX.items():
        if src_path.exists():
            raw = Image.open(src_path)
            if raw.mode == "L":
                alpha = raw.resize((sz, sz), Image.Resampling.LANCZOS)
            else:
                rgba = raw.convert("RGBA")
                a_ch = rgba.getchannel("A")
                if a_ch.getextrema()[0] < 250:
                    alpha = a_ch.resize((sz, sz), Image.Resampling.LANCZOS)
                else:
                    alpha = rgba.convert("L").resize((sz, sz), Image.Resampling.LANCZOS)
            if alpha.getbbox() is None:
                alpha = None
        else:
            alpha = None
        if alpha is None:
            alpha = Image.new("L", (sz, sz), 0)
            d = ImageDraw.Draw(alpha)
            if name == "td2_pulse_scan":
                d.ellipse((6, 6, sz - 7, sz - 7), outline=210, width=max(2, sz // 32))
                d.ellipse((sz // 4, sz // 4, 3 * sz // 4, 3 * sz // 4), outline=110, width=max(1, sz // 64))
            elif name == "td2_radial_grid":
                d.ellipse((4, 4, sz - 5, sz - 5), outline=180, width=2)
                d.line((sz // 2, 4, sz // 2, sz - 5), fill=90, width=1)
                d.line((4, sz // 2, sz - 5, sz // 2), fill=90, width=1)
            elif name == "td2_detect_mark":
                d.line([(8, 16), (sz // 2, sz - 10), (sz - 8, 16)], fill=240, width=max(2, sz // 10))
            else:
                for off in range(-sz, sz * 2, max(8, sz // 8)):
                    d.line([(off, 0), (off - sz, sz)], fill=190, width=max(4, sz // 16))
        out = Image.new("RGBA", (sz, sz), (255, 255, 255, 255))
        out.putalpha(alpha)
        out.save(directory / (name + ".png"))


def generate_surfaces(directory):
    directory.mkdir(parents=True, exist_ok=True)
    effects(directory)
    td2_glass(directory)
    _generate_edge(directory)
    v280_textures(directory)
    mask(directory, "mist_light", 128, 64, lambda x, y, u, v:
         max(0, 1 - hypot(2 * u - 1, 2 * v - 1)) ** 1.7)
    mask(directory, "mist_array", 256, 64, array_mask)
    signs(directory)
