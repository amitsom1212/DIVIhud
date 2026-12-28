"""Build Arsenal ZIPs for DIVIhud 2.8.10 (ESC solo return-to-ship / world-unload crash hotfix A-1~A-7, maybe_register ordering, strict Mission Gate, players 20Hz->3Hz reuse, monster-wave >=16 priority clipping, far-strike >=120m culling, cue.lua frame-sliced async upload & sfx no_free_voice throttle, MITNC-1.1 license upgrade)."""
import argparse
import hashlib
import importlib.util
import json
import shutil
import struct
import zipfile
from pathlib import Path

from build_voice_subs import build_subs
from build_voice_td2 import build_all as build_voice_assets
from asset_pipeline import SURFACES, generate_surfaces
from generate_assets import ICONS, PLATES, generate, lua_metrics, resolve_font
from local_config import get_path

ROOT = Path(__file__).resolve().parent
BASE_ZIP = get_path("base_zip", "DIVIHUD_BASE_ZIP", ROOT / "base" / "DivisionHUD-1.0.78.zip")
OUTPUT_DIR = get_path("output_dir", "DIVIHUD_OUTPUT_DIR", ROOT.parent)
OUTPUT = OUTPUT_DIR / "DIVIhud-2.8.10.zip"
OUTPUT_PUBLIC = OUTPUT_DIR / "DIVIhud-2.8.10-public.zip"
WORK = get_path("work_dir", "DIVIHUD_WORK_DIR", ROOT / "build")
BORDA_README = get_path("borda_readme", "DIVIHUD_BORDA_README", ROOT / "README_PUBLIC.md")
BORDA_POI_LIST = get_path("borda_poi_list", "DIVIHUD_BORDA_POI_LIST", ROOT / "POI_LIST.md")
HOLOHUD_PATCH0 = get_path(
    "holohud_patch0",
    "DIVIHUD_HOLOHUD_PATCH0",
    ROOT.parent.parent / "holoHUD研究" / "_extracted" / "pkg_probe" / "HolographicHUD" / "9ba626afa44a3aa3.patch_0",
)
SCAN3D_MATERIAL_ID = 0x1A546173117E32AD  # content/HolographicHUD/material/scan_root (authorized 2026-12-24 by Ahkmenrah)
MOD = "mods/local/division_hud"
VERSION = "2.8.10"

spec = importlib.util.spec_from_file_location("gui_assets", ROOT / "For Modder" / "gui_assets.py")
gui_assets = importlib.util.module_from_spec(spec)
spec.loader.exec_module(gui_assets)
PATCH = "data/" + gui_assets.ARCHIVE
GPU = PATCH + ".gpu_resources"
STREAM = PATCH + ".stream"

HEADER = struct.Struct("<III20sQQ24s")
TYPE = struct.Struct("<IIQIIII")
ROW = struct.Struct("<7Q6I")


def read_zip(path):
    with zipfile.ZipFile(path) as archive:
        if archive.testzip() is not None:
            raise ValueError(f"CRC check failed: {path}")
        return {item.replace("\\", "/"): archive.read(item) for item in archive.namelist()}


def records(data, gpu):
    magic, type_count, count, _, size, _, _ = HEADER.unpack_from(data)
    if magic != 0xF0000011 or size != len(data):
        raise ValueError("Unexpected MDL3 patch header")
    type_end = HEADER.size + type_count * TYPE.size
    for i in range(count):
        row = ROW.unpack_from(data, type_end + i * ROW.size)
        name, kind, offset, stream_offset, goff, _, _, length, stream_length, glength, _, _, _ = row
        if stream_offset or stream_length or offset + length > len(data) or goff + glength > len(gpu):
            raise ValueError(f"Unsupported or truncated resource {name:016x}")
        yield (kind, name), (row, data[offset:offset + length], gpu[goff:goff + glength])


def merge(base, extension):
    original = dict(records(base[PATCH], base[GPU]))
    added = dict(records(extension[PATCH], extension[GPU]))
    lua = (gui_assets.LUA_TYPE, gui_assets.resource_hash(MOD))
    if not original.keys() & added.keys() == {lua} or base[STREAM] or extension[STREAM]:
        raise ValueError("Expected only the original Lua resource to be replaced")

    combined = original | added
    data, gpu = gui_assets.make_archive(
        (kind, name, payload, pixels) for (kind, name), (_, payload, pixels) in combined.items()
    )
    _, type_count, _, *_ = HEADER.unpack_from(data)
    patched = bytearray(data)
    start = HEADER.size + TYPE.size * type_count
    original_types = {}
    for at in range(HEADER.size, start, TYPE.size):
        entry = TYPE.unpack_from(base[PATCH], at)
        original_types[entry[2]] = entry
    for at in range(HEADER.size, start, TYPE.size):
        generated = TYPE.unpack_from(data, at)
        entry = list(original_types[generated[2]])
        entry[4] = generated[4]
        TYPE.pack_into(patched, at, *entry)
    for i, (key, (row, _, _)) in enumerate(records(data, gpu)):
        previous = original.get(key)
        if previous is not None:
            preserved = list(previous[0])
            for index in (2, 4, 7, 9, 12):
                preserved[index] = row[index]
            ROW.pack_into(patched, start + i * ROW.size, *preserved)
    return bytes(patched), gpu


def legacy_images():
    return [f"{MOD}/img/{prefix}{i}" for prefix, count in (("s", 153), ("b", 20))
            for i in range(1, count + 1)]


VOICE_FILES = (
    "voice_sfx.lua",
    "voice_td2.lua",
    "voice_manny.lua",
    "voice_vo_ext.lua",
    "voice_radio_ext.lua",
    "voice_easter.lua",
    "voice_dur.lua",
    "voice_manifest.json",
)


def ensure_voice_assets(rebuild=False):
    files = [WORK / name for name in VOICE_FILES]
    if rebuild or not all(p.exists() for p in files):
        build_voice_assets(WORK, rebuild_all=rebuild)
    subs_path = WORK / "voice_subs.lua"
    if rebuild or not subs_path.exists():
        build_subs(WORK)
    return {
        name: (WORK / name).read_text(encoding="utf-8")
        for name in (
            "voice_sfx.lua", "voice_td2.lua", "voice_manny.lua",
            "voice_vo_ext.lua", "voice_radio_ext.lua", "voice_easter.lua",
            "voice_dur.lua", "voice_subs.lua",
        )
    }


def compile_source(metrics, rebuild_voice=False, font_profile="borda"):
    main = (ROOT / "src/division_hud.lua").read_text(encoding="utf-8")
    profile = (font_profile or "borda").lower()
    lang_marker = "--[[default_ui_lang]] 'bi'"
    menu_marker = "--[[en_menu]] false"
    assert main.count(lang_marker) == 1, "Missing or duplicated default_ui_lang marker"
    assert main.count(menu_marker) == 1, "Missing or duplicated en_menu marker"
    main = main.replace(lang_marker, "'en'" if profile == "ofl" else "'bi'")
    main = main.replace(menu_marker, "true" if profile == "ofl" else "false")
    waist = (ROOT / "src/waist.lua").read_text(encoding="utf-8")
    waist = waist.replace("-- @terminal", (ROOT / "src/terminal.lua").read_text(encoding="utf-8"))
    cue = (ROOT / "src/cue.lua").read_text(encoding="utf-8")
    voice = ensure_voice_assets(rebuild=rebuild_voice)
    for marker, filename in (
        ("-- @voice_sfx", "voice_sfx.lua"),
        ("-- @voice_td2", "voice_td2.lua"),
        ("-- @voice_manny", "voice_manny.lua"),
        ("-- @voice_vo_ext", "voice_vo_ext.lua"),
        ("-- @voice_radio_ext", "voice_radio_ext.lua"),
        ("-- @voice_easter", "voice_easter.lua"),
        ("-- @voice_dur", "voice_dur.lua"),
        ("-- @voice_subs", "voice_subs.lua"),
    ):
        assert cue.count(marker) == 1, f"Missing or duplicated cue marker: {marker}"
        cue = cue.replace(marker, voice[filename].rstrip())
    assert main.count("-- @cue") == 1
    main = main.replace("-- @cue", cue)
    for module in ("guard", "materials", "motion", "places", "hologram", "pulse", "scan3d", "arc"):
        marker = "-- @" + module
        assert main.count(marker) == 1
        main = main.replace(marker, (ROOT / "src" / (module + ".lua")).read_text(encoding="utf-8"))
    mapping = (ROOT / "src/stratagem_icons.lua").read_text(encoding="utf-8")
    if (main.count("-- @waist") != 1 or main.count("-- @stratagem_icons") != 1
            or waist.count("--[[glyph_metrics]] {}") != 1):
        raise ValueError("Missing or duplicated renderer source marker")
    main = main.replace("-- @stratagem_icons", mapping)
    return main.replace("-- @waist", waist.replace("--[[glyph_metrics]] {}", lua_metrics(metrics)))


def _sanitize_public_text(text):
    return (
        text.replace("`borda`（默认）：Borda Medium，产出 `DIVIhud-2.7.0.zip`；", "默认构建参数已切换为开源合规字体。")
        .replace("`--font-profile borda | ofl`", "`--font-profile ofl`")
        .replace("--font-profile borda | ofl", "--font-profile ofl")
        .replace("--font-profile borda", "--font-profile ofl")
        .replace("Borda Medium", "Rajdhani (SIL OFL 1.1)")
        .replace("Borda", "Rajdhani (SIL OFL 1.1)")
        .replace("borda", "ofl")
    )


def load_scan3d_material():
    """Extract only the authorized `scan_root` material from local HolographicHUD patch_0.

    Returns (kind, material_id, payload, gpu_bytes) if available locally, or None for clean CI/2D builds.
    Never commits the third-party binary blob to the public Git repository.
    """
    patch_path = Path(HOLOHUD_PATCH0)
    gpu_path = Path(str(patch_path) + ".gpu_resources")
    if not (patch_path.is_file() and gpu_path.is_file()):
        print(f"note: scan_root shader source not found at {patch_path}; building pure-2D pulse fallback")
        return None
    data = patch_path.read_bytes()
    gpu = gpu_path.read_bytes()
    magic, type_count, file_count, _ = struct.unpack_from("<IIII", data, 0)
    if magic != 0xF0000011:
        raise ValueError(f"Unexpected HolographicHUD patch header magic: 0x{magic:08x}")
    off = 72 + type_count * 32
    for _ in range(file_count):
        row = ROW.unpack_from(data, off)
        off += ROW.size
        fid, kind, d_off, s_off, g_off, _, _, d_len, s_len, g_len, _, _, _ = row
        if fid == SCAN3D_MATERIAL_ID and kind == gui_assets.MATERIAL_TYPE:
            if s_off or s_len:
                raise ValueError("scan_root unexpectedly requires stream data")
            payload = data[d_off:d_off + d_len]
            gbytes = gpu[g_off:g_off + g_len]
            print(f"bundled authorized scan_root shader (Ahkmenrah/HolographicHUD): {len(payload):,} B + {len(gbytes):,} B gpu")
            return (kind, fid, payload, gbytes)
    raise ValueError("scan_root material id not found in HolographicHUD patch_0")


def append_extra_resources(patched, gpu, extras):
    if not extras:
        return patched, gpu
    combined = [(kind, name, payload, pixels) for (kind, name), (_, payload, pixels) in records(patched, gpu)]
    existing_keys = {(kind, name) for kind, name, _, _ in combined}
    for item in extras:
        if (item[0], item[1]) in existing_keys:
            raise ValueError(f"Duplicate resource key {item[1]:016x}")
        combined.append(item)
    return gui_assets.make_archive(combined)


def build(output=None, rebuild_voice=False, font_profile="borda"):
    profile = (font_profile or "borda").lower()
    if output is None:
        output = OUTPUT_PUBLIC if profile == "ofl" else OUTPUT
    if output.resolve() == BASE_ZIP.resolve():
        raise ValueError("The output must be different from the original ZIP")
    _, ofl_license = resolve_font(profile)

    work = WORK / f"generated_{profile}"
    metrics = generate(work, font_profile=profile)
    generate_surfaces(work)
    lua_src = compile_source(metrics, rebuild_voice=rebuild_voice, font_profile=profile)
    lua_path = WORK / f"division_hud_{profile}.lua"
    lua_path.write_text(lua_src, encoding="utf-8", newline="\n")
    (WORK / "division_hud.lua").write_text(lua_src, encoding="utf-8", newline="\n")

    font_images = [work / f"glyph_{ord(char):03}.png" for char in metrics]
    pictures = font_images + [work / f"{name}.png" for name in (*PLATES, *ICONS, *SURFACES)]
    pictures += sorted((ROOT / "artwork").glob("sg_*.png"))
    compiled = WORK / f"official_{profile}"
    if compiled.exists():
        shutil.rmtree(compiled)
    gui_assets.main(["--mod", MOD, "--out", str(compiled), "--lua", str(lua_path),
                     *(str(path) for path in pictures)])
    extension = {name: (compiled / name).read_bytes() for name in (PATCH, GPU, STREAM)}

    base = read_zip(BASE_ZIP)
    patched, gpu = merge(base, extension)
    scan3d_res = load_scan3d_material()
    if scan3d_res is not None:
        patched, gpu = append_extra_resources(patched, gpu, [scan3d_res])
    manifest = json.loads(base["manifest.json"])
    manifest["Version"] += 24
    mitnc_bytes = (ROOT / "licenses" / "MITNC-1.1.txt").read_bytes()
    holo_auth_bytes = (ROOT / "licenses" / "HolographicHUD-scan-shader-AUTH.txt").read_bytes()
    if profile == "ofl":
        manifest["Name"] = f"DIVIhud {VERSION} Public (MDL3)"
        manifest["Description"] = (
            "TD2-styled tactical HUD overlay for Helldivers 2 (Public Edition, pure English default, "
            "switchable in-game to Bilingual EN+ZH or Chinese). Features sharp etched frosted glass plates, "
            "15-segment 5|5|5 health bar, 5|5 squad overlay, 5-level TD2 hitmarkers with diamond weakspot X, "
            "4-color right damage column, 20-segment all-backpack top rail with restrained sweep, "
            "dark-orange pulse scan and threat banner, non-bounce throw arc estimate and D.strikes() markers, "
            "P0 fixed-rect/early-exit/circuit-breaker guards, and 6-namespace SHD Joint Tactical Channel "
            "(183 TD2 voice/SFX clips, 170 captions). Typeface: Rajdhani (SIL OFL 1.1). License: MITNC-1.1 "
            "(MIT + No Capture License; third-party game assets belong to Ubisoft/Massive and Arrowhead/SIE). "
            "Original HUD concept credited to @肥仔Aigo_Channel (Bilibili). "
            "3D scan wave shader (`scan_root`) used with direct authorization from Ahkmenrah (HolographicHUD, https://space.bilibili.com/473858473?spm_id_from=333.40164.0.0). "
            "Requires MDL3.6 3.6.0-dev.1 and HD2 Data Hub 0.7.5."
        )
        manifest["Options"][0]["Name"] = "DIVIhud Public"
        manifest["Options"][0]["Description"] = (
            f"DIVIhud {VERSION} Public - TD2 Dynamic Polish / 3D Holo Scan / Rajdhani (SIL OFL 1.1) / 183 TD2 Audio Clips / MITNC-1.1"
        )
        changelog_en = (
            "# 2.8.10 (DIVIhud Public)\n\n"
            "- **[P0 Fix] ESC Solo Return-to-Ship / World-Unload Crash (A-1–A-7)**: fixed crashes when returning to ship alone via ESC and during world unload.\n"
            "- **[P0 Fix] `maybe_register` Ordering & Strict Mission Gate**: corrected registration order and enforced a strict mission gate.\n"
            "- **[P1 Perf] `players` Reuse 20Hz→3Hz**: reduced `players` collection from 20Hz to 3Hz with reuse.\n"
            "- **[P1 Perf] Monster-Wave Priority Clipping (≥16)**: priority clipping when monster waves reach 16+.\n"
            "- **[P1 Perf] Far-Strike Culling (≥120m)**: excluded strikes beyond 120m.\n"
            "- **[P1 Perf] `cue.lua` Frame-Sliced Async Upload & `sfx no_free_voice` Throttle**: frame-sliced async upload in cue.lua plus throttled sfx no_free_voice.\n"
            "- **[License] MITNC-1.0 → MITNC-1.1**: upgraded license to MITNC-1.1 (No Capture License).\n\n"
            "# 2.8.9 (DIVIhud Public)\n\n"
            "- **[P0 Perf] Decoupled Active Camera Validation**: `M.get_camera()` now validates the cached camera "
            "handle via 1x `World.debug_camera_pose` + 1x `Camera.world_pose` per frame (zero `units_by_resource` "
            "and zero 41-camera enumeration on steady frames; rescans only on world change, pose mismatch, or 1.0s check).\n"
            "- **[P0 Perf] Compass 4-Point Pinhole Basis & Zero-Alloc Clipping**: `Arc.draw_compass` projects via "
            "a reusable 4-point pinhole basis (52 -> 4 `world_to_screen` calls, 0 on stationary frames) with precomputed "
            "trig tables; `stroke_seg` skips `clip_line` table allocation whenever segments do not intersect HUD panels.\n"
            "- **[P0 Perf] `scan3d` Dirty/Bounds Cache & Idle Sleep**: Reuses `M.get_camera()` position (eliminates "
            "secondary `units_by_resource` lookup), caches primary/FX bounding boxes, skips unchanged FX buffer uploads, "
            "and sleeps with 0 GPU uploads when no wave or FX quads are active.\n"
            "- **[P1 Perf] Zero-Closure Reads, GC Polish & Low Overhead Preset**: Replaced hot-path closure `pcall`s "
            "with direct table reads / named helpers, removed combat full `collectgarbage('collect')` hitches, "
            "skipped disabled-feature loops, added optional 10s perf stats under `debug_log`, and added "
            "`Performance Preset` (`Balanced` / `Low Overhead`).\n"
            "- Architectural optimization patterns independently rewritten in pure Lua 5.1; thanks to "
            "**@Ahkmenrah** (HolographicHUD) for open design inspiration and `scan_root` shader authorization.\n\n"
            "# 2.8.8 (DIVIhud Public)\n\n"
            "- **[P1] Unified Display Numerals (Rangefinder & Threat Banner)**: Rangefinder distance now renders cleanly as "
            "`18.2M` via `Waist.glyph` (`Rajdhani` in Public Edition) with automatic clearance from the top backpack rail "
            "end-cap; threat banner `%02d` counter now uses `Waist.glyph` centered seamlessly between localized words.\n"
            "- **[P1] Upper-Right Safe-Zone Damage Column**: Repositioned `layout='column'` damage stack to `sw*0.80` / "
            "`sh*0.54` (bottom-left origin, clamped below top-right native objective tracker `yt >= 152*s` and strictly "
            "clear of the mid-right waist panel and threat banner).\n"
            "- **[P2] Attribution & Release Notes**: Added formal thanks and Bilibili link for **@Ahkmenrah** "
            "(https://space.bilibili.com/473858473?spm_id_from=333.40164.0.0, **HolographicHUD**) for `scan_root` 3D scan "
            "shader authorization and camera/API technical reference across `2.8.x - 2.8.8`.\n\n"
            "# 2.8.7 (DIVIhud Public)\n\n"
            "- **[P0 Fix] World Projection Y-Flip & Render-Frame Camera Cache**: Flipped `M3.project_fn` from Stingray "
            "`world_to_screen` bottom-left origin (Y-up) into MDL3.gui top-left origin (`M3.sh - sy * py`), fixing the "
            "overhead compass \"halo\" and inverted pitch tracking; switched `M.get_camera()` caching from tick `S.now` "
            "to per-render-frame `M3.cam_seq` with `feet_raw_y`/`head_raw_y` proof logging in `proj_diag:`.\n"
            "- **[P1] Multi-Wave High-Impact Pulse Scan**: Default 3 consecutive waves (`CFG.pulse_waves`, 3.55s interval, "
            "1.00/0.78/0.56 descending gains), stronger daylight `scan3d` wave (`STRENGTH=4.8`, `WIDTH=2.2m`), crisp "
            "`0.22s` segmented crosshair shock-arc flash on trigger, and tighter high-contrast frosted crimson banner.\n"
            "- **[P1] Punchier Kill / Weakspot / Head Hitmarkers**: Enhanced `kill` burst (`1.38x -> 1.0x` snap pop, "
            "`0.40s` linger, white-to-amber inner ticks, restrained `0.18s` shock ring), sharper `#E6BE52` diamond "
            "weakspot snap, and `0.06s` white headshot core flash (stays dead-center by default).\n"
            "- **[P1] Bolder Ground Compass**: Thickened ticks to `2.6/3.4/4.2*s` (`+1.4*s` dark shadow) and enlarged "
            "cardinal labels (`13*s` / North `15*s`).\n\n"
            "# 2.8.6 (DIVIhud Public)\n\n"
            "- **[P0 Fix] `scan3d` Native API Probe**: Replaced rigid `type()=='table'` / `'function'` checks with "
            "`rawget` (supporting `sr.*` and `_G.*`) + `is_ns` (`table`/`userdata`) + `callable` (`__call` metatable), "
            "resolving the false `ProceduralMesh/RenderBuffer API missing` skip on MDL3.6, and added exact per-field "
            "`type(...)` diagnostics on any missing field.\n"
            "- **[P0 Fix] World-Bound Camera & Projection**: Upgraded `M.get_camera()` to match the active main render "
            "camera via `World.debug_camera_pose` (`dist^2 <= 16`, `dot >= 0.98`, minimizing `dist^2 + 100*(1-dot)`), "
            "aligning `M3.project_fn` culling against that exact pose plus one-shot `proj_diag:` logging so the ground "
            "compass and enemy lock markers stay welded to 3D world space across camera rotation.\n"
            "- **[P1] Brighter, Bolder Ground Compass**: Upgraded ticks and letters to crisp pure white (`#F8FAFC`) with "
            "amber-orange North (`#E86C2A`), thicker strokes (`1.7/2.3/2.8*s`), and thin dark backing shadows.\n"
            "- **[P1] Progressive Scan Reveal**: Enemy lock brackets now reveal smoothly over `0.55s` from expanded, "
            "misty capture state into crisp tight lock with rising 1px stem and sharpening distance readout.\n"
            "- **[P1 Fix] Sealed `siege_engine` Bypass**: Routed marker prewarm (`L6654`), `enemy_card` fallback, and "
            "`Pulse.poll` through `enemy_name()` (`siege_engine` -> localized name / `SIEGE ENGINE`).\n"
            "- **[P2] Amber 3D Strike Scan Rings**: Reused authorized `scan_root` (`mode 0.01`, `#E86C2A`) for active "
            "`D.strikes()` landing zones, yielding seamlessly back to 2D dual caution rings when unavailable.\n\n"
            "# 2.8.5 (DIVIhud Public)\n\n"
            "- **[P0 Fix] Projection & Backface Culling Alignment**: Unified `M3.project_fn` with `enemy_bar_screen` + `enemy_card` "
            "(strict `depth > 0.5` culling, `NaN/Inf` guard, and physical-to-`1920x1080` reference pixel conversion `* M3.px, * M3.py`), "
            "fixing misplaced pulse lock brackets at 1440p/ultrawide and behind-camera mirroring. Added subtle translucent holo backing "
            "inside Fig.2 4-corner lock brackets.\n"
            "- **[P0 Fix] `scan3d` Diagnostics & Daylight Visibility**: Added one-shot forced logs (`initialized` / `unavailable` / "
            "`first trigger` / `skipped`), `cam_pos` fallback for `me_pos`, `3D Scan Wave Intensity` slider (`pulse_3d_strength`, default `3.8`), "
            "and `Manual Pulse Test` trigger (`pulse_test`).\n"
            "- **[P1 Fix] Enemy Codename Guard**: Auto-built `ENEMY_SEM_ZH` tail lookup (`charger_tier2` -> localized name / friendly EN title) "
            "and blocked raw internal codenames & bare body-part labels.\n"
            "- **[P1] Hitmarker Anchor Switch**: Added `Hitmarker Anchor` (`hitmarker_anchor`: `Fixed Screen Center` default / `Follow Reticle`).\n"
            "- **[Slice A] `scan_root` 0-Extra-Byte Hidden Modes**: Unlocked `mode 0.01` tier-colored 3D ground lock rings (`pulse_3d_rings`) "
            "and `mode -20` amber/cool-white vertical holo pillars (`holo_pillars`) sharing the exact same authorized material.\n"
            "- **[Slice B/C/D] Restrained TD2 Holo Additions**: Stratagem vertical holo pillar + dual caution rings + `MM:SS` countdown; "
            "crosshair aim-point rangefinder (`rangefinder`, e.g. `39.5m`); pure Lua 2D ground compass tick ring (`ground_compass`, `N/E/S/W`).\n"
            "- **[Slice E]** Reserved `CFG.vehicle` spec for `2.8.6` (fixed lower-left screen anchor, never chassis-locked).\n\n"
            "# 2.8.4 (DIVIhud Public)\n\n"
            "- **[P0 Crash Hotfix]** Fixed instant native C++ crash on mission load introduced in `2.8.2` (and inherited by `2.8.3`). "
            "`HD2Data` `player.unit` is an integer ID, NOT a Stingray `Unit` userdata; passing it to `Unit.node` / `Unit.world_pose` "
            "or `Unit.animation_find_variable` / `animation_get_variable` caused an unrecoverable engine crash that `pcall` cannot catch. "
            "All `Unit.*` calls now strictly require a live `userdata` unit (plus `has_node` / `has_animation_state_machine` guards), "
            "and world-anchor follow falls back cleanly to safe `HD2Data` `ST.position` + `S.aim_fwd` projection.\n\n"
            "# 2.8.3 (DIVIhud Public)\n\n"
            "- Integrated the authorized 3D world-space holographic scan wave shader (`content/HolographicHUD/material/scan_root`, "
            "id `0x1a546173117e32ad`, ~380 KB compressed) using pure Lua 5.1 + native Stingray `ProceduralMesh` / `RenderBuffer` "
            "(zero FFI, zero `bundles.nxa`, zero exe offsets), tinted to TD2 tactical amber-orange (`#E86C2A`).\n"
            "- Direct authorization granted on 2026-12-24 by original author **Ahkmenrah** (**HolographicHUD**, Bilibili); "
            "see `licenses/HolographicHUD-scan-shader-AUTH.txt` for full provenance.\n"
            "- Added `3D Holo Scan Wave` toggle (`pulse_3d`, default ON). When active, the 2D radial pulse ring yields cleanly "
            "to the 3D wave while preserving Fig.2 4-corner lock brackets, 1px stems, and the frosted crimson threat banner. "
            "Falls back silently to pure 2D if unavailable or disabled, with full GPU/unit cleanup on world change.\n\n"
            "# 2.8.2 (DIVIhud Public)\n\n"
            "- Fixed P0 throw arc dead logic: decoupled `Arc.detect_throw_kind` from empty `strikes = {}` table "
            "(Lua `not {}` is false), added `animation_find_variable` + `animation_get_variable` dual compatibility, "
            "and added low-frequency `throw_kind=` state-change logging.\n"
            "- Anchored hitmarkers strictly to fixed screen aim center (`cross_x/cross_y`, never chasing dynamic "
            "`ret_x/ret_y`) and refined strokes into crisp minimalist TD2 geometry.\n"
            "- Prevented torso/limb/part sub-events from overwriting main enemy names or spawning bare part-name cards; "
            "forwarded `e.zones` through `snap_event` for live weakpoint tracking.\n"
            "- Added one-shot unknown stratagem icon diagnostic logging (`stratagem_unknown:`) so unmapped new "
            "stratagems (such as Shield Breaker) can be identified in one mission.\n"
            "- Upgraded Pulse Scan (pure 2D `MDL3.gui`): dual-wave amber radial sweep (`alpha` up to 74, `15s` cooldown, "
            "`manual_trigger`), Fig.2 4-corner enemy lock brackets (red/purple/gold) + crisp 1px vertical stem + "
            "overhead caret and distance label (max 8).\n"
            "- Rebuilt enemy HP bars (Fig.2): continuous unsegmented solid fill strictly colored by tier "
            "(normal `#D0453E`, elite `#9B6BE8`, heavy `#E5B842`) with a narrow 6-segment weakpoint bar directly above "
            "(strictly hidden when no usable zone data exists).\n"
            "- Converted threat banner to `2.6.3` etched frosted glass (`td2_body`) with restrained semi-transparent "
            "crimson tint, and refined top backpack rail with 1px end-caps and feathered `td2_pack_sheen.png` sweep.\n"
            "- Upgraded HUD follow to Stingray bone world-anchor projection (`backpack`/`spine3`/`spine2`/`torso`) "
            "with damped `follow`/`steady`/`AIM_EASE`, 2-4px parallax, and `follow_mode` setting "
            "(`World Anchor` / `Screen Elastic` / `Locked`).\n\n"
            "# 2.8.1 (DIVIhud Public)\n\n"
            "- Fixed P0 invisible HUD on drop: isolated every sub-module inside `M3.hud` with independent `pcall` "
            "and guaranteed `finish()` (one failing sub-layer never calls `M3.drop()`); relaxed `Guard` circuit-breaker "
            "thresholds for 25-30 FPS combat (`120ms` / `28ms x 4`); improved `S.landed` detection so players sprinting "
            "right out of the Hellpod see the HUD promptly; always clear `M3.waist_sig` on `M3.drop()` and fresh canvases.\n"
            "- Rebuilt top backpack rail as a single continuous solid white bar (no segments) with a high-contrast "
            "intermittent scan sweep (~3.8s period, ~0.55s dark etched band + cyan-white blade).\n"
            "- Deepened threat banner crimson backing (`#AE3635`, alpha 240) with subtle shadow & crisp 1px edges.\n"
            "- Fixed enemy low-HP color regression: remaining HP stays clean pure white (heavy) or tactical orange (normal); "
            "restrained tactical red (`#D03026`) now marks ONLY the active damage-loss trail segment.\n"
            "- Upgraded lively `waist.lua` inertia/follow motion, added 1-3px foreground micro-parallax and subtle "
            "horizontal glass micro-scanlines (zero neon pollution; `reduce_motion` zeroes all offsets).\n"
            "- Integrated objective `RawData 1.007.200` facts: 10 signed 32-bit `armor_set` throw-boost IDs (`1.3x`/`1.2x`), "
            "3 high-frequency weakspot zone hashes (`2354409673`, `2601604451`, `2976822860`), expanded zone keywords, "
            "and `helmet`/`head_armor` -> `armor` classification.\n\n"
            "# 2.8.0 (DIVIhud Public)\n\n"
            "- Slice 0 hotfixes: hard-disabled false-positive friendly-fire P0 voice alerts (`Cue.on_friendly_fire`) "
            "pending upstream `victim.peer`; separated `carryablebombsting` (Stone Burner) from portable hellbomb (`s123`).\n"
            "- Slice 1 P0 performance & robustness base: fixed-rect placeholders across 15-seg player HP and enemy cards "
            "to avoid MDL3 ordered canvas rebuilds, quantized `same_pixels` early-exit for `canvas_waist`, "
            "0.45s Q-mark prewarm + instant withdraw, module-level `pcall` circuit breaker (50ms / 6msx3), "
            "1.2s respawn settle guard, 0.5s FOV cache, and 120<->30 Hz adaptive fx step.\n"
            "- Slice 2 combat feedback: 5-level TD2 hitmarker (`kill` / `head` / diamond tapered yellow `weakspot` `#E2BA54` "
            "/ `armor` / `hit`) with 4-way reticle flash, 1px dark outline, new TD2 hit/head/weakspot/kill SFX, "
            "and right-aligned 4-color floating damage column (`white`/`#73AFAD`/`#E28A2B`/`#DF433D`).\n"
            "- Slice 3 top rail & pulse: 20-segment white backpack rail supporting all valid `D.backpacks()` types "
            "with restrained `etch_sweep` shimmer, dark-orange pulse scan (`alpha <= 36`), enemy markers (max 8), "
            "`XX THREATS DETECTED` banner (`#AB4C4B`), and `sfx_pulse_scan` / `vx_scan` / `vx_hostiles` (183 clips / 170 captions).\n"
            "- Slice 4A strikes & non-bounce throw arc estimate: 4-point pinhole basis, Liang-Barsky HUD obstacle clipping, "
            "`D.strikes()` landing rings and Eagle flight paths, and basic non-bounce throw parabola estimate (for reference only).\n\n"
            "# 2.7.1\n\n"
            "- Added in-game HUD / Subtitle Language switch (`ui_lang`: English / Bilingual EN+ZH / Chinese), "
            "defaulting to pure English in the Public Edition across subtitles, speaker tags, warning badges, "
            "POI discovery cards, weapon mode cards, enemy health bars, and MDL Settings.\n"
            "- Added compact auto-wrapping layout for pure-English comms subtitles (single/two-line adaptive height).\n"
            "- Replaced all public package metadata and docs (`manifest.json`, `README.md`, `CHANGELOG.md`, `POI_LIST.md`) "
            "with pure English documentation; original HUD concept credited to @肥仔Aigo_Channel (Bilibili).\n"
            "- Added `licenses/MITNC-1.0.txt` (MIT + NO CLAUDE, NOT non-commercial) alongside `licenses/OFL.txt` "
            "and `licenses/Pixel-Tactical-HUD.txt`.\n\n"
            "# 2.7.0\n\n"
            "- Expanded SHD Joint Tactical Channel to 6 namespaces / 177 TD2 MS-ADPCM clips (8 voices) and 168 captions "
            "across 9 speakers with Shuffle Bag non-repeat selection, 4-level priority preemption, friendly-fire P0 alerts, "
            "60s/120s tiered idle ladder, and Kelso/Keener fish-tacos continuity.\n"
            "- Added Safe Default latency placement to avoid overlapping Objective Tracker rows, plus `Latency Position` setting.\n"
            "- Added dual-font build pipeline (`Rajdhani`, SIL OFL 1.1 for Public Edition).\n\n"
            "# 2.6.3\n\n"
            "- Restrained 90-degree etched frosted glass plates (`td2_body` 46%, `td2_slot` 51%, `td2_comms` 54%) "
            "and rectangular `5|5|5` player HP / `5|5` squad health bar grouping with exact vanilla squad mask alignment.\n\n"
            "# 2.6.1\n\n"
            "- Centered big ready stratagem icons (no `RDY`), concurrent `slot.join` flash pulses, "
            "`SINK x` heat weapon sub readout, `Places.nearest` 0.35s throttle + 8m hysteresis, and Manny Ortega radio namespace.\n\n"
            "# 2.6.0\n\n"
            "- Rebranded to DIVIhud with sharp TD2 layout, 3-layer top bar stack, 4.0s blue stim window, "
            "right-aligned comms subtitle box, warning badges, and crosshair hitmarkers.\n\n"
            "# 2.5.0\n\n"
            "- Added Phase 1 TD2 ISAC scene audio (64 clips) and 150m/165m stratagem jammer hysteresis zones.\n\n"
            "# 2.0.0 - 2.4.1\n\n"
            "- Added 76-rule nearby POI detection, low-HP signal interference, unified motion timeline, "
            "multiplayer session safeguards, and pure Lua 5.1 verification.\n"
        )
        members = {
            PATCH: patched, GPU: gpu, STREAM: base[STREAM],
            "manifest.json": (json.dumps(manifest, indent=2, ensure_ascii=False) + "\n").encode("utf-8"),
            "README.md": (ROOT / "README_PUBLIC.md").read_bytes(),
            "POI_LIST.md": (ROOT / "POI_LIST.md").read_bytes(),
            "CHANGELOG.md": changelog_en.encode("utf-8"),
            "licenses/MITNC-1.1.txt": mitnc_bytes,
            "licenses/HolographicHUD-scan-shader-AUTH.txt": holo_auth_bytes,
            "licenses/Pixel-Tactical-HUD.txt": (ROOT / "reference/Pixel-Tactical-HUD.txt").read_bytes(),
            "licenses/OFL.txt": ofl_license.read_bytes(),
        }
    else:
        manifest["Name"] = f"DIVIhud {VERSION} (MDL3)"
        manifest["Description"] = (
            "TD2 动态细节、3D 全息扫描与深度性能优化版（纯 Lua 5.1 + MITNC-1.1）："
            "友伤误判热修禁用、石焚器图标分离、活跃相机句柄轻校验（告别每帧扫 41 相机）、"
            "零闭包向量取值与 `arc` 零分配裁剪/罗盘 4 点针孔基底缓存、`scan3d` 去重查相机与脏检查/空闲休眠、"
            "移除局内强制全量 GC、新增「性能预设（平衡/低开销）」与 `debug_log` 10s 性能统计；"
            "保持 `2.8.8` 全部已验收视觉与 183 条音频 / 170 字幕不变。"
            "鸣谢 @Ahkmenrah（HolographicHUD，https://space.bilibili.com/473858473?spm_id_from=333.40164.0.0）授权 `scan_root` 着色器及提供架构参考。"
            "需要 MDL3.6 3.6.0-dev.1 和 HD2 Data Hub 0.7.5。"
        )
        manifest["Options"][0]["Description"] = f"DIVIhud {VERSION} · 深度性能优化 / 低开销预设 / 3D全息扫描波 / 183条SHD音频 / MITNC-1.1"
        changelog_zh = (
            "# 2.8.10 (DIVIhud)\n\n"
            "- **[P0 修复] ESC 独自返回飞船 / 卸载世界崩溃（A-1～A-7）**：修复 ESC 独自返回飞船及卸载世界时的崩溃。\n"
            "- **[P0 修复] `maybe_register` 顺序与严格任务门控**：修正注册顺序并强制严格任务门控。\n"
            "- **[P1 性能] `players` 复用 20Hz→3Hz**：将 players 采集频率从 20Hz 降至 3Hz 并复用。\n"
            "- **[P1 性能] 怪潮 ≥16 优先级裁剪**：怪潮数量达到 16+ 时优先级裁剪。\n"
            "- **[P1 性能] 远距 ≥120m 打击剔除**：剔除 120m 以外的打击。\n"
            "- **[P1 性能] `cue.lua` 分帧异步上传与 `sfx no_free_voice` 节流**：cue.lua 分帧异步上传并节流 sfx no_free_voice。\n"
            "- **[协议] MITNC-1.0 → MITNC-1.1**：升级至 MITNC-1.1（No Capture License）。\n\n"
            "# 2.8.9 (DIVIhud)\n\n"
            "深度性能优化版（洁净室重写，保持 `2.8.8` 全部已验收视觉与功能默认零回退）：\n"
            "- **[P0] 活跃相机句柄轻校验**：`M.get_camera()` 将“校验已缓存句柄实时姿态”与“重扫 41 个相机列表”彻底解耦，平时每帧仅 1 次 `debug_camera_pose` + 1 次 `Camera.world_pose`（零 `units_by_resource`、零滞后），仅切世界/失效/1.0s 兜底才重扫。\n"
            "- **[P0] 罗盘 4 点针孔基底 + `arc` 零分配裁剪**：脚底罗盘从每帧 52 次 `world_to_screen` 压至最多 4 次（静止帧 0 次），预计算三角函数表；`stroke_seg` 无交集快速直绘并复用裁剪缓冲，砍掉热路径表分配。\n"
            "- **[P0] `scan3d` 去重复查相机 + `bounds` 缓存 + 脏检查/空闲休眠**：复用 `M.get_camera()` 坐标，消除二次 `units_by_resource`；静止光柱/未变 FX 跳过上传，空闲时 0 次 `update_buffer` / `set_bounding_box`。\n"
            "- **[P1] 零闭包读取、GC 优化与「性能预设」**：高频向量取值改用零闭包直读/命名函数；移除局内突刺式强制 `collectgarbage('collect')`；关闭功能彻底零采样；新增「性能预设（平衡 / 低开销 High FPS）」及 `debug_log` 10s 性能日志统计。\n\n"
            "# 2.8.8 (DIVIhud)\n\n"
            "发版前最终微调（基于实机已验收的 `2.8.7`）：\n"
            "- **[P1] 距离预测（测距仪）与威胁横幅数字字体统一**：测距仪统一改用 `Waist.glyph` 显示简洁 `18.2M`（自用版自动呈现 Borda Medium，公开版为 Rajdhani），并动态避让顶部背包白条左端帽；威胁横幅中文/双语模式下保留 `侦测到` 与 `个威胁`，将中间 `%02d` 拆出用 `Waist.glyph` 绘制并三段总宽精确居中。\n"
            "- **[P1] 伤害计数列移至右上安全区**：`layout='column'` 默认锚点移至屏幕右上偏下（`sw*0.80` / `sh*0.54`，左下原点），既严格远离主 HUD 腰挂面板与威胁横幅，又夹持在最右上角原生任务目标框 / FPS 面板之下（`yt >= 152*s`）。\n"
            "- **[P2] 正式鸣谢 `@Ahkmenrah`**：感谢 **[@Ahkmenrah](https://space.bilibili.com/473858473?spm_id_from=333.40164.0.0)**（**HolographicHUD**）授权 `content/HolographicHUD/material/scan_root` 3D 全息扫描着色器并提供世界相机投影与 API 兼容技术参考。\n\n"
            "# 2.8.4 - 2.8.7 (DIVIhud)\n\n"
            "- **2.8.7**：修复 `M3.project_fn` 左下原点 Y 轴翻转（`M3.sh - sy * py`，根治「天使光环」与俯仰反转）并补 `feet_raw_y`/`head_raw_y` 铁证日志；`M.get_camera()` 切为渲染帧级 `M3.cam_seq` 缓存；上线 3 轮连扫高冲击脉冲波（`3.55s` 间隔、`1.00/0.78/0.56`、`STRENGTH=4.8`、`WIDTH=2.2m`、`0.22s` 中心分段冲击弧、紧凑横幅 `214×31`）；强化击杀/弱点/爆头反馈；脚底罗盘再加粗至 `2.6/3.4/4.2*s`。\n"
            "- **2.8.6**：重写 `scan3d` 原生 API 探针（兼容 `userdata` / `__call` / `_G`），`scan3d` 零 FFI 实机成功跑通；改造 `M.get_camera()` 走 `World.debug_camera_pose` 世界绑定；新增 `0.55s` 模糊→清晰渐变揭示与 `siege_engine` 封口；`scan_root` 复用琥珀橙打击落点扫描圈。\n"
            "- **2.8.5**：统一 `M3.project_fn` 参考像素转换与背面剔除、锁定框半透全息底衬、`ENEMY_SEM_ZH` 末段反查、`hitmarker_anchor` 双模式开关、`scan_root` 隐藏模式（`0.01` 敌环 / `-20` 光柱）、战备光柱与测距仪/罗盘。\n"
            "- **2.8.4 [P0 闪退热修]**：根治将 `HD2Data` 整数 `player.unit` 传入 Stingray `Unit.*` C API 导致的进局即硬崩问题，全面增加 `type(u) == 'userdata'`、`alive`、`has_node`、`has_animation_state_machine` 门卫。\n\n"
            "# 2.8.3 (DIVIhud)\n\n"
            "整合已获授权的 3D 贴地/贴墙全息扫描着色器（`M3.scan3d`）：\n"
            "- 通过纯 Lua 5.1 + Stingray 原生 `ProceduralMesh` / `RenderBuffer` 直接驱动 `content/HolographicHUD/material/scan_root`（零 FFI、零 `bundles.nxa`、零 exe 偏移），默认着色为 TD2 战术琥珀橙 `{232, 108, 42}`（压缩仅增 ~380 KB）；\n"
            "- 感谢原作者 **Ahkmenrah**（**HolographicHUD**）于 2026-12-24 直接授权使用，详见 `licenses/HolographicHUD-scan-shader-AUTH.txt`；\n"
            "- 新增 `3D 全息扫描波` 设置项（`pulse_3d`，默认开）；激活时自动隐藏多余 2D 假圆波，保留图 2 四角方标/1px 引线与磨砂绯红威胁横幅；关闭或环境不支持时无缝回退纯 2D，换图/卸载完整释放资源。\n\n"
            "# 2.8.2 (DIVIhud)\n\n"
            "实机 6 大问题修复 + RawData 事实补齐 + 灵动随动与克制全息微质感升级：\n"
            "- [P0] 修复落地 HUD 消失：`M3.hud` 全部子模块独立 `pcall` 隔离并保证 `finish()` 配对（绝不因单一子层报错触发 `M3.drop()`）；`Guard` 熔断阈值按 25–30 FPS 实机放宽（`120ms / 28ms×4`）；优化 `S.landed` 落地跑动即刻显示；`M3.drop()` 与空画布必重置 `M3.waist_sig`。\n"
            "- [P1] 顶栏背包条恢复为**连续不分格纯白实心条**，新增高反差间歇性扫描带（~3.8s 周期 / 0.55s 暗冷切凹 + 亮白微青刃）。\n"
            "- [P1] 威胁横幅加深为扎实绯红 `#AE3635`（`alpha=240`）+ 深黑微影托底 + 锐利 1px 上下边线。\n"
            "- [P1] 修复敌人低血量变红退化：剩余血量始终保持纯白（重甲）/ 战术橙（普通），战术红 `#D03026` 仅标识本次扣血残影区间。\n"
            "- [P1] 放开 `waist.lua` 随动惯性阻尼幅度，增加 1–3px 前后景微视差与极淡水平扫描纹（`reduce_motion` 一键归零）。\n"
            "- [P1] 接入 `RawData 1.007.200` 与客观事实表：10 个 `armor_set` 伺服辅助数值 ID（`1.3×`/`1.2×`）、3 个高频弱点哈希与扩展部位关键词（`helmet`/`head_armor` 归为 `armor`）。\n\n"
            "# 2.8.0 (DIVIhud)\n\n"
            "按 v2 定稿完成 Slice 0–4A 实施（纯 Lua 5.1 洁净室重写，MITNC-1.0）：\n"
            "- Slice 0：硬禁用友伤误判 P0 语音、分离石焚器 `carryablebombsting`（不再误显 `s123`）；\n"
            "- Slice 1：15 格血槽与敌人血条固定矩形占位防重建、`canvas_waist` 量化 `same_pixels` 早退、0.45s Q 标记预热与即时撤回、模块熔断器/1.2s 复活守卫/FOV 0.5s 缓存/120↔30 Hz 动效降频；\n"
            "- Slice 2：五级命中叉（含 8 三角菱形收尖弱点黄叉 `#E2BA54`）、B5 1px 暗描边、TD2 命中/爆头/弱点/击杀音效、准星右侧四色漂浮伤害列；\n"
            "- Slice 3：全类型 `D.backpacks()` 20 格白条与克制扫光、低 α 暗橙脉波、敌方角标（上限 8）、`侦测到 XX 个威胁` 横幅与脉冲扫描语音（183 条音频 / 170 条字幕）；\n"
            "- Slice 4A：4 点针孔投影基底 + Liang-Barsky 避让裁剪、`D.strikes()` 落点与飞鹰航线、基础无弹跳抛物线估算（仅供参考）。\n\n"
            "# 2.7.1 (DIVIhud)\n\n"
            "语言切换、public 包纯英化与 MITNC-1.0 协议落盘（基于 2.7.0 基线，视觉/玻璃/5|5|5 血槽/177 条音频零改动）：\n"
            "- 新增「语言 / Language」设置项（ui_lang：纯英文 / 双语 EN+ZH / 仅中文），自用版默认双语，public 版默认纯英文；\n"
            "- 纯英文模式下：字幕栏隐藏中文后缀并自适应单/双行紧凑高度、警告角标/兴趣点闪回（76 条英文短名）/武器模式卡/敌人血条全部输出纯英文；\n"
            "- DIVIhud-2.7.1-public.zip 全部文档与元数据纯英化（POI_LIST.md 替代 兴趣点清单.md），并新增零 CJK 硬断言；\n"
            "- 双包随附 licenses/MITNC-1.0.txt（MIT + NO CLAUDE，非 Non-Commercial）与第三方游戏资产版权声明。\n\n"
            "# 2.7.0 (DIVIhud)\n\n"
            "SHD 联合战术频道扩容与双字体发布（6 命名空间 / 177 条纯净全境2 MS-ADPCM 语音、168 条双语字幕、Shuffle Bag、307 ms 延迟安全空位）。\n\n"
            "# 2.6.3 (DIVIhud)\n\n"
            "克制收官微调：回归 2.5.0 克制蚀刻磨砂玻璃 + 克制 5|5|5 与 5|5 直角分组血槽。\n\n"
        )
        members = {
            PATCH: patched, GPU: gpu, STREAM: base[STREAM],
            "manifest.json": (json.dumps(manifest, indent=2, ensure_ascii=False) + "\n").encode("utf-8"),
            "README.md": BORDA_README.read_bytes(),
            "兴趣点清单.md": BORDA_POI_LIST.read_bytes(),
            "CHANGELOG.md": (changelog_zh + base["CHANGELOG.md"].decode("utf-8")).encode("utf-8"),
            "licenses/MITNC-1.1.txt": mitnc_bytes,
            "licenses/HolographicHUD-scan-shader-AUTH.txt": holo_auth_bytes,
            "licenses/Pixel-Tactical-HUD.txt": (ROOT / "reference/Pixel-Tactical-HUD.txt").read_bytes(),
        }

    images_txt = (
        (compiled / "images.txt").read_text(encoding="utf-8")
        + "".join(f"{name}  (material id {gui_assets.resource_hash(name):016x})\n"
                  for name in legacy_images())
    )
    (WORK / f"images_{profile}.txt").write_text(images_txt, encoding="utf-8")
    (WORK / "images.txt").write_text(images_txt, encoding="utf-8")

    output.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(output, "w") as archive:
        for name, content in sorted(members.items()):
            info = zipfile.ZipInfo(name, (2026, 12, 21, 0, 0, 0))
            archive.writestr(info, content, compress_type=zipfile.ZIP_DEFLATED, compresslevel=9)
    print(f"{output} ({output.stat().st_size:,} bytes) [font={profile}]")
    print(f"SHA-256 {hashlib.sha256(output.read_bytes()).hexdigest()}")
    return output


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--font-profile", choices=("borda", "ofl"), default="borda")
    parser.add_argument("--output", type=Path, default=None)
    parser.add_argument("--rebuild-voice", action="store_true", help="Re-transcode all 177 voice clips from source")
    args = parser.parse_args()
    build(args.output, rebuild_voice=args.rebuild_voice, font_profile=args.font_profile)
