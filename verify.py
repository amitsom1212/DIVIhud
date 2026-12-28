"""Verify DIVIhud 2.8.10 (borda / ofl public) ZIPs, MITNC-1.1, zero-CJK public docs, and ui_lang tests."""
import argparse
import json
import re
import struct
from pathlib import Path

from lupa.lua51 import LuaRuntime

from build import (BASE_ZIP, GPU, MOD, OUTPUT, OUTPUT_PUBLIC, PATCH, ROOT, STREAM, VERSION, WORK,
                   gui_assets, legacy_images, read_zip, records)
from asset_pipeline import SURFACES
from generate_assets import CHARACTERS, ICONS, PLATES, resolve_font


def verify_archive(path, font_profile="borda"):
    from uuid import UUID

    profile = (font_profile or "borda").lower()
    base, release = read_zip(BASE_ZIP), read_zip(path)
    original_manifest = json.loads(base["manifest.json"])
    manifest = json.loads(release["manifest.json"])
    assert UUID(manifest["Guid"]) == UUID(original_manifest["Guid"])
    assert type(manifest["Version"]) is int and manifest["Version"] == original_manifest["Version"] + 24
    assert "DIVIhud" in manifest["Name"] and VERSION in manifest["Name"]
    assert "licenses/MITNC-1.1.txt" in release, "Both builds must ship licenses/MITNC-1.1.txt"
    mitnc_text = release["licenses/MITNC-1.1.txt"].decode("utf-8")
    assert "MITNC-1.1" in mitnc_text and "No Capture License" in mitnc_text and "LicenseRef-MITNC-1.1" in mitnc_text
    assert "licenses/HolographicHUD-scan-shader-AUTH.txt" in release, "Both builds must ship scan_root authorization notice"
    auth_text = release["licenses/HolographicHUD-scan-shader-AUTH.txt"].decode("utf-8")
    assert "Ahkmenrah" in auth_text and "HolographicHUD" in auth_text and "scan_root" in auth_text
    if profile == "ofl":
        assert "Public" in manifest["Name"]
        assert "licenses/OFL.txt" in release, "Public OFL ZIP must bundle licenses/OFL.txt"
        assert "POI_LIST.md" in release, "Public OFL ZIP must ship English POI_LIST.md"
        assert "兴趣点清单.md" not in release, "Public OFL ZIP must not ship Chinese 兴趣点清单.md"
        cjk_pat = re.compile(r"[\u4e00-\u9fff\u3000-\u303f\uff00-\uffef]")
        for doc_name in ("manifest.json", "README.md", "CHANGELOG.md", "POI_LIST.md", "licenses/MITNC-1.1.txt", "licenses/HolographicHUD-scan-shader-AUTH.txt"):
            text = release[doc_name].decode("utf-8")
            assert "borda" not in text.lower(), f"Public {doc_name} must not mention Borda"
            cleaned = text.replace("@肥仔Aigo_Channel", "").replace("好，你直接用就行", "")
            bad = cjk_pat.findall(cleaned)
            assert not bad, f"Public {doc_name} contains unexpected CJK chars: {bad[:10]}"
    assert manifest["Options"][0]["Include"] == ["data"]
    assert not release[STREAM] and release[STREAM] == base[STREAM]
    assert not any(name.lower().endswith((".ttf", ".otf")) for name in release)
    assert release["licenses/Pixel-Tactical-HUD.txt"] == (ROOT / "reference/Pixel-Tactical-HUD.txt").read_bytes()
    fresh = dict(records(release[PATCH], release[GPU]))
    old = dict(records(base[PATCH], base[GPU]))
    lua_key = (gui_assets.LUA_TYPE, gui_assets.resource_hash(MOD))
    assert old.keys() <= fresh.keys()
    for key, (row, cpu, gpu) in old.items():
        if key == lua_key:
            continue
        new_row, new_cpu, new_gpu = fresh[key]
        assert (cpu, gpu) == (new_cpu, new_gpu), key
        assert tuple(row[i] for i in (0, 1, 3, 5, 6, 8, 10, 11)) == tuple(
            new_row[i] for i in (0, 1, 3, 5, 6, 8, 10, 11)
        ), key

    lua_ref = WORK / f"division_hud_{profile}.lua"
    if not lua_ref.exists():
        lua_ref = WORK / "division_hud.lua"
    img_ref = WORK / f"images_{profile}.txt"
    if not img_ref.exists():
        img_ref = WORK / "images.txt"
    off_ref = WORK / f"official_{profile}" / "images.txt"
    if not off_ref.exists():
        off_ref = WORK / "official" / "images.txt"

    _, payload, _ = fresh[lua_key]
    assert struct.unpack_from("<II", payload) == (len(payload) - 8, 2)
    src = payload[8:].decode()
    assert src == lua_ref.read_text(encoding="utf-8")
    assert src.splitlines()[0] == f"-- HD2-Addon: {MOD}"
    assert f"version = '{VERSION}'" in src and "name = 'DIVIhud'" in src

    image_lines = img_ref.read_text(encoding="utf-8").splitlines()
    all_names = set()
    images = {}
    for line in image_lines:
        if line.startswith("lua "):
            assert line == f"lua {MOD}"
            continue
        match = re.fullmatch(r"(\S+)  \(material id ([0-9a-f]{16})\)", line)
        assert match, line
        name, resource = match.groups()
        key = gui_assets.resource_hash(name)
        assert key == int(resource, 16) and name not in all_names
        all_names.add(name)
        _, material, _ = fresh[(gui_assets.MATERIAL_TYPE, key)]
        texture_id, = struct.unpack_from("<Q", material, gui_assets.GUI_TEXTURE_AT)
        assert texture_id == gui_assets.resource_hash(name + "/tex")
        row, texture, pixels = fresh[(gui_assets.TEXTURE_TYPE, texture_id)]
        assert texture[192:196] == b"DDS " and row[4] % 64 == 0
        height, width = struct.unpack_from("<II", texture, 204)
        assert texture[320:324] == struct.pack("<I", 28) and len(pixels) >= width * height * 4
        images[name] = (width, height, pixels[:width * height * 4])

    prefix = MOD + "/img/"
    generated = {prefix + asset for asset in (*PLATES, *ICONS, *SURFACES)}
    supplemental = {prefix + path.stem for path in (ROOT / "artwork").glob("sg_*.png")}
    generated |= supplemental
    generated |= {prefix + f"glyph_{ord(char):03}" for char in CHARACTERS}
    official = off_ref.read_text(encoding="utf-8").splitlines()
    assert generated == {line.split()[0] for line in official if not line.startswith("lua ")}
    assert all_names == generated | set(legacy_images())
    scan3d_key = (gui_assets.MATERIAL_TYPE, 0x1A546173117E32AD)
    has_scan3d = scan3d_key in fresh
    if has_scan3d:
        _, s_cpu, s_gpu = fresh[scan3d_key]
        assert (len(s_cpu), len(s_gpu)) == (2400, 2658800), f"Unexpected scan_root size: {len(s_cpu)}, {len(s_gpu)}"
        assert len(fresh) == len(all_names) * 2 + 2
        print("verified authorized scan_root 3D shader in archive (2,400 B + 2,658,800 B gpu)")
    else:
        assert len(fresh) == len(all_names) * 2 + 1
    glyph_refs = {prefix + name for name in re.findall(r"'\b(glyph_\d{3})'", src)}
    artwork_refs = {prefix + name for name in re.findall(r"'(icon_[a-z_]+)'", src)}
    fx_refs = {prefix + n for n in re.findall(r"'((?:mist|etch|td2)_[a-z_]+)'", src)}
    assert glyph_refs | artwork_refs | supplemental | fx_refs == generated
    assert {prefix + n for n in re.findall(re.escape(prefix) + r"([a-zA-Z][\w]*[0-9]+)'", src)} <= all_names
    dynamic = {prefix + match for match in re.findall(re.escape(prefix) + r"([a-z])' \.\.", src)}
    assert dynamic == {prefix + "b"}
    expected = dict(l.split() for l in (ROOT / "reference/poi_ids.tsv").read_text().splitlines())
    actual = {}
    entries = re.findall(r"^    add\((\d+), '([^']+)', '([^']+)', '([^']+)', \d+, '([^']*)'\)", src, re.M)
    assert len(entries) == 76 and len({e[1] for e in entries}) == 74
    for k, label, icon, title, codes in entries:
        assert prefix + icon in images and len(label) <= 6 and set(title) <= set(CHARACTERS + " ")
        for code in codes.split():
            assert code not in actual
            actual[code] = k
    assert len(expected) == 118 and actual == {**expected, "e176a69136bc9e6d": "34"}
    print("118 Tracker IDs + 1 legacy ID, 76 rules and 74 labels verified.")
    verify_artwork(src, prefix, images, font_profile=profile)
    gpu_limit_mb = 6 if has_scan3d else 3
    assert len(release[GPU]) - len(base[GPU]) <= gpu_limit_mb * 1024 * 1024
    print(f"ZIP/manifest valid ({profile}). {len(all_names)} material/texture pairs and all image names resolve.")
    if prefix + "td2_pack_sheen" in images:
        sw, sh, sdata = images[prefix + "td2_pack_sheen"]
        left_max = max(sdata[(y * sw + 0) * 4 + 3] for y in range(sh))
        right_max = max(sdata[(y * sw + (sw - 1)) * 4 + 3] for y in range(sh))
        center_max = max(sdata[(y * sw + sw // 2) * 4 + 3] for y in range(sh))
        assert left_max == 0 and right_max == 0 and center_max >= 200, (
            f"td2_pack_sheen edges must feather to 0 (L={left_max}, R={right_max}, C={center_max})"
        )
        print(f"td2_pack_sheen feather check passed (edges=0, peak={center_max}).")
    print(f"All {len(legacy_images())} original images have identical CPU and GPU data.")
    return src, all_names, images


def verify_voice_and_subs(src):
    manifest = json.loads((WORK / "voice_manifest.json").read_text(encoding="utf-8"))
    assert manifest["total_clips"] == 183
    assert manifest["sample_rate"] == 24000 and manifest["channels"] == 1 and manifest["codec"] == "adpcm"
    assert manifest["max_key_b64"] < 12_000_000 and manifest["total_b64"] < 44_000_000
    assert len(manifest["namespaces"]) == 6
    for ns, info in manifest["namespaces"].items():
        assert 1 <= info["count"] <= 64, (ns, info)

    lua = LuaRuntime(unpack_returned_tuples=True)
    assert lua.lua_implementation == "Lua 5.1"
    def extract_tbl(marker):
        return lua.execute(src.split(f"local {marker}=(function()\n", 1)[1].split("\n    end)()", 1)[0])

    sfx_tbl = extract_tbl("sfx_data")
    vo_tbl = extract_tbl("vo_data")
    manny_tbl = extract_tbl("manny_data")
    vo_ext_tbl = extract_tbl("vo_ext_data")
    radio_ext_tbl = extract_tbl("radio_ext_data")
    easter_tbl = extract_tbl("easter_data")
    dur_tbl = extract_tbl("DUR")
    subs_tbl = extract_tbl("SUBS")

    groups = {
        "sfx": set(sfx_tbl["sounds"].keys()),
        "vo": set(vo_tbl["sounds"].keys()),
        "manny": set(manny_tbl["sounds"].keys()),
        "vo_ext": set(vo_ext_tbl["sounds"].keys()),
        "radio_ext": set(radio_ext_tbl["sounds"].keys()),
        "easter": set(easter_tbl["sounds"].keys()),
    }
    expected_counts = {"sfx": 13, "vo": 55, "manny": 15, "vo_ext": 34, "radio_ext": 34, "easter": 32}
    all_keys = set()
    for name, ks in groups.items():
        assert len(ks) == expected_counts[name], (name, len(ks))
        assert not (all_keys & ks), f"Duplicate key in {name}: {all_keys & ks}"
        all_keys |= ks
    dur_keys = set(dur_tbl.keys())
    sub_keys = set(subs_tbl.keys())
    spoken_keys = all_keys - groups["sfx"]
    assert all_keys == dur_keys and len(dur_keys) == 183
    assert sub_keys == spoken_keys and len(sub_keys) == 170

    allowed = set(CHARACTERS + " ")
    valid_speakers = {"ISAC", "MANNY", "KELSO", "DISPATCH", "PILOT", "QUARTER", "RHODES", "KEENER", "NPC"}
    seen_speakers = set()
    for k in sub_keys:
        row = subs_tbl[k]
        assert row["s"] in valid_speakers and len(row["en"]) > 0 and len(row["zh"]) > 0, k
        assert set(row["en"]) <= allowed, (k, set(row["en"]) - allowed)
        seen_speakers.add(row["s"])
    assert seen_speakers == valid_speakers, seen_speakers
    print(f"Voice & subtitles verified inside shipped Lua: 6 NS / {len(all_keys)} clips "
          f"(SFX=13, VO=55, MANNY=15, VO_EXT=34, RADIO_EXT=34, EASTER=32), "
          f"bilingual subs={len(sub_keys)}, speakers={len(seen_speakers)}, "
          f"max_key_b64={manifest['max_key_b64']:,}, total_b64={manifest['total_b64']:,}.")


def verify_artwork(src, prefix, images, font_profile="borda"):
    from PIL import Image, ImageFont

    font_path, _ = resolve_font(font_profile)
    font_name = ImageFont.truetype(str(font_path), 64).getname()
    expected_family = "Rajdhani" if font_profile == "ofl" else "Borda"
    assert font_name[0] == expected_family, (font_profile, font_name)
    assert set("abcdefghijklmnopqrstuvwxyz!?'\"();_") <= set(CHARACTERS)
    w, h, data = images[prefix + "mist_edge"]
    edge = Image.frombytes("RGBA", (w, h), data).getchannel("A")
    assert edge.crop((w // 5, h // 5, 4 * w // 5, 4 * h // 5)).getbbox() is None
    assert edge.getextrema()[1] >= 225
    for name in (*SURFACES, *ICONS):
        w, h, data = images[prefix + name]
        assert Image.frombytes("RGBA", (w, h), data).getchannel("A").getbbox(), name
    # Restrained 2.5.0-derived frosted glass sanity checks: translucent center, restrained 1px top line, 90° sharp corners.
    glass_ranges = (
        ("td2_body", 95, 145),
        ("td2_slot", 105, 158),
        ("td2_comms", 115, 165),
    )
    for gname, alo, ahi in glass_ranges:
        gw, gh, gdata = images[prefix + gname]
        gim = Image.frombytes("RGBA", (gw, gh), gdata)
        ga = gim.getchannel("A")
        center_a = ga.getpixel((gw // 2, gh // 2))
        assert alo <= center_a <= ahi, f"{gname} center alpha {center_a} outside [{alo}, {ahi}]"
        for cx, cy in ((0, 0), (gw - 1, 0), (0, gh - 1), (gw - 1, gh - 1)):
            assert ga.getpixel((cx, cy)) > 0, f"{gname} corner ({cx},{cy}) must stay sharp 90° opaque"
        if gname == "td2_body":
            top_a = max(ga.getpixel((tx, 0)) for tx in range(gw))
            assert top_a <= 140, f"td2_body top hairline alpha {top_a} too bright"

    def entries(table):
        block = src.split(f"local {table} = {{", 1)[1].split("}", 1)[0]
        return dict(re.findall(r"\['([^']+)'\] = '([^']+)'", block))

    codes, aliases, assets = (entries(table) for table in ("SG_CODE", "SG_NAME_ICON", "SG_ASSET"))
    assert set(codes.values()) | set(aliases.values()) == assets.keys()
    print(f"All {len(codes)} call-in codes and {len(aliases)} internal-name aliases resolve to artwork.")
    names = re.findall(r"= '(s[0-9]{1,3}|sg_[a-z_]+)'", src)
    for name in set(names):
        w, h, buf = images[prefix + name]
        assert Image.frombytes("RGBA", (w, h), buf).getchannel("A").getextrema()[1] > 25, name


def verify_lua(src, names, font_profile="borda"):
    lua = LuaRuntime(unpack_returned_tuples=True)
    assert lua.lua_implementation == "Lua 5.1"
    lua.execute("assert(_VERSION == 'Lua 5.1' and jit == nil and ffi == nil and bit == nil)")
    compile_lua = lua.eval("function(source) local f, e = loadstring(source); return f, e end")
    script, err = compile_lua(src)
    assert script is not None, err
    assert script()["version"] == VERSION and script()["name"] == "DIVIhud"
    assert src.rstrip().endswith("return M")
    test_source = src.rstrip().removesuffix("return M") + (
        "return {mod=M, renderer=M3, cfg=CFG, register=register_settings, "
        "lookup=StratagemIcons.resolve, stratagem_icons=StratagemIcons, refresh_stratagems=refresh_stratagems, "
        "enemy_name=enemy_name, "
        "places=Places, cue=Cue, guard=M3.guard, pulse=M3.pulse, scan3d=M3.scan3d, arc=M3.arc, draw=draw, state=S, "
        "stratagem_called=on_stratagem_called, mission_started=on_mission_started, "
        "mission_ended=Cue.on_mission_ended, "
        "bughole_destroyed=on_bughole_destroyed, kill_attributed=on_kill_attributed, "
        "zone_damaged=on_zone_damaged, log=log, tp_damage=tp_damage}"
    )
    driver = (ROOT / "verify_hud.lua").read_text(encoding="utf-8-sig")
    cases = re.findall(r"^    add\(\d+,.+\)$", src, re.M)
    assert len(cases) == 76 and driver.count("-- @catalog_cases") == 1
    driver = driver.replace("-- @catalog_cases", "\n".join(cases))
    # Keep verify_hud.lua untouched on disk; adapt its hardcoded version assertion to this build.
    driver = driver.replace("assert(hud.mod.version == '2.8.9' and hud.mod.name == 'DIVIhud')",
                            f"assert(hud.mod.version == '{VERSION}' and hud.mod.name == 'DIVIhud')")
    frames = lua.execute(driver, lambda: lua.execute(test_source), names.__contains__, font_profile)
    print("POI scan and rendering passed for all catalog entries, composite sites, refresh deduplication and 101 sites.")
    print("Standard Lua 5.1 checks passed: default logging, multiplayer join/host changes, settings and pure TD2 layers.")
    print("SHD Joint Tactical Channel tests passed: 6 NS / 183 ADPCM clips, 170 bilingual captions, 9 speakers, "
          "Shuffle Bag non-repeat, Fish Tacos continuity, friendly-fire HOTFIX disabled, tiered idle 60s/120s, "
          "per-layer release, 307ms latency safe placement, and all 2.6.3-2.8.2 regressions.")
    print(f"DIVIhud {VERSION} ({font_profile}) tests passed: EN-only/ZH/BI, MITNC-1.1, live-fixes, RawData facts & lively motion.")
    return frames


def _render_backdrop(frames, images, mode, out_path, font_path, font_profile="borda"):
    from PIL import Image, ImageDraw, ImageFont, ImageOps

    cjk = Path("C:/Windows/Fonts/msyh.ttc")
    surface = Image.new("RGBA", (1920, 1080), (48, 56, 66, 255))
    if mode == "mosaic":
        ref_webp = ROOT.parent / "reference_td2" / "user_v261_live_purple.webp"
        if ref_webp.exists():
            real = ImageOps.mirror(Image.open(ref_webp).convert("RGBA"))
            rw, rh = real.size
            crop = real.crop((int(rw * 0.18), int(rh * 0.06), int(rw * 0.96), int(rh * 0.84)))
            surface = crop.resize((1920, 1080), Image.Resampling.LANCZOS)
        else:
            raise FileNotFoundError(f"Missing real purple hangar backdrop: {ref_webp}")
    else:
        grad = Image.new("RGBA", (1920, 1080))
        px = []
        if mode == "sand":
            # Bright dusty ochre/yellow sandstorm battlefield simulating harsh high-luminance HD2 maps.
            for y in range(1080):
                t = y / 1079
                r = int(208 - 34 * t + (12 if y > 540 else 0))
                g = int(182 - 36 * t + (10 if y > 540 else 0))
                b = int(124 - 32 * t + (8 if y > 540 else 0))
                px.extend([(r, g, b, 255)] * 1920)
        else:
            for y in range(1080):
                t = y / 1079
                r = int(52 + 26 * (1 - t) + (18 if y > 540 else 0))
                g = int(58 + 20 * (1 - t) + (16 if y > 540 else 0))
                b = int(72 + 28 * (1 - t) + (14 if y > 540 else 0))
                px.extend([(r, g, b, 255)] * 1920)
        grad.putdata(px)
        surface.alpha_composite(grad)
    dd = ImageDraw.Draw(surface)
    dd.rectangle((810, 910, 1110, 950), fill=(20, 22, 26, 150), outline=(140, 150, 160, 120))
    try:
        if font_profile == "ofl":
            hint_font = ImageFont.truetype(str(font_path), 16)
            dd.text((960, 930), "Vanilla prompt placeholder (Press 1 2 3 to switch weapons)", anchor="mm", fill=(210, 215, 220, 180), font=hint_font)
        else:
            hint_font = ImageFont.truetype(str(cjk), 18)
            dd.text((960, 930), "原生提示占位（按下 1 2 3 切换武器）", anchor="mm", fill=(210, 215, 220, 180), font=hint_font)
    except OSError:
        pass

    for layer in frames.values():
        for d in layer.values():
            c = d["color"]
            color = tuple(int(c[i]) for i in range(1, len(c) + 1)) if c else (255, 255, 255)
            if len(color) == 3:
                color += (255,)
            if color[3] == 0:
                continue
            x, y = d["x"], d["y"]
            kind, opts = d["kind"], d["opts"]
            if kind == "image":
                w, h, data = images[d["name"]]
                stamp = Image.frombytes("RGBA", (w, h), data).resize(
                    (max(1, round(d["w"])), max(1, round(d["h"]))), Image.Resampling.LANCZOS
                )
                if color != (255, 255, 255, 255):
                    from PIL import ImageChops
                    stamp = ImageChops.multiply(stamp, Image.new("RGBA", stamp.size, color))
                surface.alpha_composite(stamp, (round(x), round(y)))
                continue
            overlay = Image.new("RGBA", surface.size)
            draw = ImageDraw.Draw(overlay)
            if kind in ("rect", "frame"):
                box = (x, y, x + d["w"], y + d["h"])
                if kind == "rect":
                    draw.rectangle(box, fill=color)
                else:
                    draw.rectangle(box, outline=color, width=max(1, round(opts)))
            elif kind == "line":
                draw.line((x, y, opts[1], opts[2]), fill=color, width=max(1, round(opts[3])))
            elif kind == "triangle":
                draw.polygon([(x, y), (opts[1], opts[2]), (opts[3], opts[4])], fill=color)
            elif kind == "circle":
                r = d["w"]
                draw.ellipse((x - r, y - r, x + r, y + r), outline=color, width=1)
            elif kind == "text":
                sz = max(1, round(opts["size"]))
                fp = cjk if (cjk.exists() and any(ord(ch) > 127 for ch in d["name"])) else font_path
                font = ImageFont.truetype(str(fp), sz)
                anchor = {"center": "mt", "right": "rt"}.get(opts["align"], "lt")
                draw.text((x, y), d["name"], anchor=anchor, fill=color, font=font)
            surface.alpha_composite(overlay)

    surface.convert("RGB").save(out_path)
    print(f"Mock render ({mode}): {out_path}")


def preview_frame(frames, images, font_profile="borda"):
    font_path, _ = resolve_font(font_profile)
    stem = f"DIVIhud-{VERSION}-public" if font_profile == "ofl" else f"DIVIhud-{VERSION}"
    _render_backdrop(frames, images, "dark", WORK / f"{stem}-preview-dark.png", font_path, font_profile)
    _render_backdrop(frames, images, "sand", WORK / f"{stem}-preview-sand.png", font_path, font_profile)
    _render_backdrop(frames, images, "mosaic", WORK / f"{stem}-preview-mosaic.png", font_path, font_profile)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--font-profile", choices=("borda", "ofl"), default="borda")
    parser.add_argument("path", nargs="?", type=Path, default=None)
    parser.add_argument("--preview", action="store_true")
    args = parser.parse_args()
    zip_path = args.path or (OUTPUT_PUBLIC if args.font_profile == "ofl" else OUTPUT)
    src, names, images = verify_archive(zip_path, font_profile=args.font_profile)
    verify_voice_and_subs(src)
    frames = verify_lua(src, names, font_profile=args.font_profile)
    if args.preview:
        preview_frame(frames, images, font_profile=args.font_profile)
