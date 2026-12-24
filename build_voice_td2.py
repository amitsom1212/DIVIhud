"""Offline audio build pipeline for DIVIhud 2.7.0 (6 namespaces, 177 pure TD2 + SFX clips).

Preserves the verified 79 base clips (sfx=9, vo=55, manny=15) verbatim and incrementally
transcodes 98 new TD2 clips into 3 additional MDL3.audio MS-ADPCM namespaces:
  - build/voice_vo_ext.lua    (mods/local/division_hud/vo_ext, 32 ISAC extended clips)
  - build/voice_radio_ext.lua (mods/local/division_hud/radio_ext, 34 joint radio clips)
  - build/voice_easter.lua    (mods/local/division_hud/easter, 32 idle/banter easter clips)
  - build/voice_dur.lua       (exact duration lookup table for all 177 keys)
  - build/voice_manifest.json (verification metadata for all 6 namespaces)
"""
from __future__ import annotations

import argparse
import array
import csv
import json
import re
import subprocess
import sys
import wave
from pathlib import Path
from tempfile import TemporaryDirectory

from local_config import get_path, get_paths

ROOT = Path(__file__).resolve().parent
WORK_DEFAULT = get_path("work_dir", "DIVIHUD_WORK_DIR", ROOT / "build")
AUDIO_TOOL = ROOT / "For Modder" / "audio_assets.py"
EXT_CATALOG = ROOT / "reference" / "td2_ext_clips.json"

NS_SFX = "mods/local/division_hud/sfx"
NS_VO = "mods/local/division_hud/vo"
NS_MANNY = "mods/local/division_hud/manny"
NS_VO_EXT = "mods/local/division_hud/vo_ext"
NS_RADIO_EXT = "mods/local/division_hud/radio_ext"
NS_EASTER = "mods/local/division_hud/easter"

CSV_PATHS = get_paths("voice_csvs", "DIVIHUD_VOICE_CSVS", ())

SRC_ROOTS = {
    "V": get_path("voice_root_v", "DIVIHUD_VOICE_ROOT_V", ROOT / "base" / "voice_v"),
    "M": get_path("voice_root_m", "DIVIHUD_VOICE_ROOT_M", ROOT / "base" / "voice_m"),
    "S": get_path("voice_root_s", "DIVIHUD_VOICE_ROOT_S", ROOT / "base" / "voice_s"),
}
W_RAR = get_path("watch_sfx_rar", "DIVIHUD_WATCH_SFX_RAR", ROOT / "base" / "watch_sfx.rar")

TARGET_RATE = 24000
TARGET_CHANNELS = 1
MAX_B64_PER_KEY = 12_000_000
MAX_TOTAL_B64 = 44_000_000
MAX_KEYS_PER_NS = 64
MAX_TOTAL_KEYS = 256
PEAK_FALLBACK_TARGET = 0.7943282347  # -2.0 dBFS

# (key, src_code, rel_path, trim_start_sec_or_None, trim_dur_sec_or_None, fade_out_sec_or_None)
SFX_CLIPS = [
    ("sfx_tx_start", "M", "isac_transmission_start.mp3", None, None, None),
    ("sfx_tx_end", "M", "isac_transmission_end.mp3", None, None, None),
    ("sfx_hangup", "S", "tu23_sfx_col_hangup_beep_dff16f31.wav", None, None, None),
    ("sfx_scan_start", "S", "nct_tu6/mm21_deep_chase/sfx/bio_reactor_barge/sfx_mm21_barge_start_beep_6e9230d1.wav", None, None, None),
    ("sfx_scan_end", "S", "nct_tu6/mm21_deep_chase/sfx/bio_reactor_barge/sfx_mm21_barge_beep_end_6e9230d1.wav", None, None, None),
    ("sfx_glitch", "S", "msv_ui/outofgame/loadingscreen/sfx_ui_frontend_whitescreenglitches_lp_v2_a6b5804e_7764ea06.wav", 5.60, 0.85, 0.05),
    ("sfx_jam_off", "S", "sof_scriptedmoments/sof_cs_nz05_sm01/sof_sfx_nz05_sm01_governmentcamp_jammer_disable_6c7bf0e5.wav", None, None, None),
    ("sfx_denied", "S", "nct_tu5/bs04_aquarium/sfx/fish_farm/bs04_fish_farm_alarm_negative_6e9230d1.wav", 0.0, 0.75, 0.05),
    ("sfx_tick", "W", "Audio Files/0047_Div2SingleTic.mp3", None, None, None),
]

VO_CLIPS = [
    # 52 TD2 ISAC core clips (Section 4.2)
    ("vo_auth", "M", "isac_shd_agent_credentials_authenticated.mp3", None, None, None),
    ("vo_disrupt_1", "V", "play_vai_sv_shd_abili_als_0101_shd_shd_904238.wav", None, None, None),
    ("vo_disrupt_2", "V", "play_vai_sv_shd_abili_als_0201_shd_shd_904239.wav", None, None, None),
    ("vo_restore_1", "V", "play_vai_sv_shd_abili_arg_0101_shd_shd_904232.wav", None, None, None),
    ("vo_restore_2", "V", "play_vai_sv_shd_abili_arg_0301_shd_shd_904234.wav", None, None, None),
    ("vo_uplink_lost", "V", "play_vai_sv_shd_uplin_upl_0101_shd_shd_904214.wav", None, None, None),
    ("vo_uplink_bad", "V", "play_vai_sv_shd_uplin_upb_0201_shd_shd_904229.wav", None, None, None),
    ("vo_uplink_ok", "V", "play_vai_sv_shd_uplin_upr_0101_shd_shd_904136.wav", None, None, None),
    ("vo_access_denied", "V", "play_vai_sv_shd_syst3_sad_0101_shd_shd_904128.wav", None, None, None),
    ("vo_access_ok", "V", "play_vai_sv_shd_syst3_sig_0101_shd_shd_904226.wav", None, None, None),
    ("vo_ped", "M", "isac_portable_electronic_device_detected.mp3", None, None, None),
    ("vo_intel", "V", "y7s2_ruby/play_vai_sv_shd_syst3_siia_0101_shd_shd_1313883.wav", None, None, None),
    ("vo_panel", "V", "y7s2_ruby/play_vai_sv_shd_syst3_sapn_0101_shd_shd_1313024.wav", None, None, None),
    ("vo_term_on", "V", "y7s2_ruby/play_vai_sv_shd_staup_suto_0101_shd_shd_1313848.wav", None, None, None),
    ("vo_workstation", "V", "y7s2_ruby/play_vai_sv_shd_staup_wsdet_0101_shd_shd_1313866.wav", None, None, None),
    ("vo_upload_ok", "V", "play_vai_sv_shd_syst3_sdu_0201_shd_shd_904199.wav", None, None, None),
    ("vo_echo_1", "V", "play_vai_sv_shd_echo2_ecn_0201_shd_shd_904285.wav", None, None, None),
    ("vo_echo_corrupt", "V", "y7s2_ruby/play_vai_sv_shd_echo2_ecen_0101_shd_shd_1313014.wav", None, None, None),
    ("vo_cp_1", "M", "isac_hostile_control_point_detected.mp3", None, None, None),
    ("vo_cp_2", "M", "isac_hostile_control_point_identified.mp3", None, None, None),
    ("vo_cp_3", "M", "isac_hostile_control_point_nearby.mp3", None, None, None),
    ("vo_guarded_1", "M", "isac_detected_nearby_location_guarded_by_hostiles.mp3", None, None, None),
    ("vo_guarded_2", "M", "isac_hostiles_guarding_location_nearby.mp3", None, None, None),
    ("vo_bcast_1", "M", "isac_hostile_broadcast_detected.mp3", None, None, None),
    ("vo_bcast_2", "M", "isac_hostile_radio_intercepted.mp3", None, None, None),
    ("vo_turret_def", "V", "y7s2_ruby/play_vai_sv_shd_hosti_htdd_0101_shd_shd_1313827.wav", None, None, None),
    ("vo_launcher", "V", "y7s2_ruby/play_vai_sv_shd_hosti_hald_0101_shd_shd_1313828.wav", None, None, None),
    ("vo_sam", "V", "y7s2_ruby/play_vai_sv_shd_staup_susco_0101_shd_shd_1313838.wav", None, None, None),
    ("vo_stockpile", "V", "y7s2_ruby/play_vai_sv_shd_staup_ssdet_0101_shd_shd_1313871.wav", None, None, None),
    ("vo_valve", "V", "y7s2_ruby/play_vai_sv_shd_staup_spvde_0101_shd_shd_1313832.wav", None, None, None),
    ("vo_power_relay", "V", "y7s2_ruby/play_vai_sv_shd_staup_suprd_0101_shd_shd_1313864.wav", None, None, None),
    ("vo_power_over", "V", "y7s2_ruby/play_vai_sv_shd_staup_supod_0101_shd_shd_1313876.wav", None, None, None),
    ("vo_toxic", "V", "y7s2_ruby/play_vai_sv_shd_staup_suthd_0101_shd_shd_1313873.wav", None, None, None),
    ("vo_survivors", "V", "y7s2_ruby/play_vai_sv_shd_staup_susfs_0101_shd_shd_1313870.wav", None, None, None),
    ("vo_contam_in", "V", "play_vai_sv_shd_area_ace_0201_shd_shdur_904265.wav", None, None, None),
    ("vo_contam_out", "V", "play_vai_sv_shd_area_acx_0101_shd_shd_904262.wav", None, None, None),
    ("vo_safe_in", "V", "play_vai_sv_shd_area_sae_0101_shd_shd_904241.wav", None, None, None),
    ("vo_safe_out", "V", "play_vai_sv_shd_area_sax_0101_shd_shd_904244.wav", None, None, None),
    ("vo_supply_in", "V", "play_vai_sv_shd_suppl_sdi_0201_shd_shd_904117.wav", None, None, None),
    ("vo_supply_ok", "V", "play_vai_sv_shd_suppl_sds_0101_shd_shd_904230.wav", None, None, None),
    ("vo_hrt", "V", "play_vai_sv_shd_hosti_hbi_0101_shd_shdur_904333.wav", None, None, None),
    ("vo_reinf", "V", "y7s2_ruby/play_vai_sv_shd_hosti_hrer_0101_shd_shd_1313017.wav", None, None, None),
    ("vo_trauma", "V", "play_vai_sv_shd_healt_phl_0201_shd_shdur_904328.wav", None, None, None),
    ("vo_critical", "V", "play_vai_sv_shd_healt_phl_0101_shd_shdur_904327.wav", None, None, None),
    ("vo_med_aid", "V", "play_vai_sv_shd_healt_phl_0301_shd_shdur_904329.wav", None, None, None),
    ("vo_agent_down", "V", "play_vai_sv_shd_team_ttd_0201_shd_shdur_904159.wav", None, None, None),
    ("vo_agent_dead", "V", "play_vai_sv_shd_healt_hda_0201_shd_shdur_904325.wav", None, None, None),
    ("vo_team_join", "V", "play_vai_sv_shd_team_ttj_0201_shd_shd_904201.wav", None, None, None),
    ("vo_team_left", "V", "play_vai_sv_shd_team_ttl_0201_shd_shd_904151.wav", None, None, None),
    ("vo_leader", "V", "play_vai_sv_shd_team_tpp_0201_shd_shd_904127.wav", None, None, None),
    ("vo_obj_poi", "M", "isac_object_of_interest_detected.mp3", None, None, None),
    ("vo_tank", "V", "y7s2_ruby/play_vai_sv_shd_staup_sutde_0101_shd_shd_1313874.wav", None, None, None),
    # 3 Manny Ortega easter-egg clips (Section 4.3)
    ("vo_manny_watch", "M", "manny_ortega_piece_of_shit_wristwatch.mp3", None, None, None),
    ("vo_manny_worked", "M", "manny_ortega_son_of_a_bitch_it_actually_worked.mp3", None, None, None),
    ("vo_manny_thanks", "M", "manny_ortega_thanks_isac.mp3", None, None, None),
]

MANNY_CLIPS = [
    ("m_kill_01", "V", "play_vai_sv_vhqcoo_btk_0101_vhqcoo_radno_904017.wav", None, None, None),
    ("m_kill_02", "V", "play_vai_sv_vhqcoo_btk_0201_vhqcoo_radno_904018.wav", None, None, None),
    ("m_kill_03", "V", "play_vai_sv_vhqcoo_btk_0301_vhqcoo_radno_904019.wav", None, None, None),
    ("m_clear_01", "V", "play_vai_sv_vhqcoo_bcp_0101_vhqcoo_radno_904026.wav", None, None, None),
    ("m_clear_02", "V", "play_vai_sv_vhqcoo_bcp_0301_vhqcoo_radno_904028.wav", None, None, None),
    ("m_spot_01", "V", "play_vai_sv_vhqcoo_btf_0101_vhqcoo_radno_904035.wav", None, None, None),
    ("m_spot_02", "V", "play_vai_sv_vhqcoo_btf_0301_vhqcoo_radno_904037.wav", None, None, None),
    ("m_spot_03", "V", "tu21/play_vai_sv_vhqcoo_btf_0202_vhqcoo_dry_1258992.wav", None, None, None),
    ("m_near_01", "V", "play_vai_sv_vhqcoo_btn_0101_vhqcoo_radno_904023.wav", None, None, None),
    ("m_near_02", "V", "play_vai_sv_vhqcoo_btn_0201_vhqcoo_radno_904024.wav", None, None, None),
    ("m_near_03", "V", "play_vai_sv_vhqcoo_btn_0301_vhqcoo_radno_904025.wav", None, None, None),
    ("m_alert_01", "V", "play_vai_sv_vhqcoo_pis_0201_vhqcoo_radno_904003.wav", None, None, None),
    ("m_clear_zone_01", "V", "play_vai_sv_vhqcoo_brn_0201_vhqcoo_radno_904006.wav", None, None, None),
    ("m_clear_zone_02", "V", "play_vai_sv_vhqcoo_brn_0101_vhqcoo_radno_904005.wav", None, None, None),
    ("m_thanks_01", "V", "tu21/play_vai_sv_vhqcoo_bcp_0202_vhqcoo_dry_1258989.wav", None, None, None),
]


def _inspect_wav(path: Path) -> tuple[int, int, int, int, int, float]:
    with wave.open(str(path), "rb") as wf:
        ch = wf.getnchannels()
        sr = wf.getframerate()
        sw = wf.getsampwidth()
        nframes = wf.getnframes()
        raw = wf.readframes(nframes)
    samples = array.array("h")
    samples.frombytes(raw)
    if sys.byteorder != "little":
        samples.byteswap()
    peak = max((abs(s) for s in samples), default=0)
    dur = nframes / sr if sr > 0 else 0.0
    return ch, sr, sw, nframes, peak, dur


def _probe_raw_duration(src: Path, start: float | None, dur: float | None) -> float:
    if dur is not None:
        return dur
    cmd = ["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "default=noprint_wrappers=1:nokey=1", str(src)]
    res = subprocess.run(cmd, capture_output=True, text=True, check=True)
    return float(res.stdout.strip()) - (start or 0.0)


def _transcode_peak_fallback(src: Path, out: Path, start: float | None, dur: float | None, fade_out: float | None) -> float:
    raw_wav = out.with_suffix(".raw.wav")
    cmd = ["ffmpeg", "-y", "-v", "error"]
    if start is not None and start > 0:
        cmd += ["-ss", f"{start:.3f}"]
    cmd += ["-i", str(src)]
    if dur is not None:
        cmd += ["-t", f"{dur:.3f}"]
    cmd += ["-ac", str(TARGET_CHANNELS), "-ar", str(TARGET_RATE), "-c:a", "pcm_s16le", str(raw_wav)]
    subprocess.run(cmd, check=True)

    _, _, _, nframes, peak, raw_dur = _inspect_wav(raw_wav)
    if peak <= 0 or nframes <= 0:
        raise RuntimeError(f"Source decoded to silence: {src}")
    gain = (PEAK_FALLBACK_TARGET * 32767.0) / peak
    filters = [f"volume={gain:.6f}"]
    if fade_out is not None and raw_dur > fade_out:
        filters.append(f"afade=t=out:st={raw_dur - fade_out:.3f}:d={fade_out:.3f}")
    cmd2 = ["ffmpeg", "-y", "-v", "error", "-i", str(raw_wav), "-af", ",".join(filters),
            "-ac", str(TARGET_CHANNELS), "-ar", str(TARGET_RATE), "-c:a", "pcm_s16le", str(out)]
    subprocess.run(cmd2, check=True)
    raw_wav.unlink(missing_ok=True)
    return raw_dur


def _transcode_clip(key: str, src: Path, out: Path, start: float | None, dur: float | None, fade_out: float | None) -> tuple[float, int, str]:
    raw_dur = _probe_raw_duration(src, start, dur)
    filters = ["loudnorm=I=-16:TP=-1.5:LRA=11"]
    if fade_out is not None and dur is not None and dur > fade_out:
        filters.append(f"afade=t=out:st={dur - fade_out:.3f}:d={fade_out:.3f}")
    elif fade_out is not None and raw_dur > fade_out:
        filters.append(f"afade=t=out:st={raw_dur - fade_out:.3f}:d={fade_out:.3f}")

    cmd = ["ffmpeg", "-y", "-v", "error"]
    if start is not None and start > 0:
        cmd += ["-ss", f"{start:.3f}"]
    cmd += ["-i", str(src)]
    if dur is not None:
        cmd += ["-t", f"{dur:.3f}"]
    cmd += ["-af", ",".join(filters), "-ac", str(TARGET_CHANNELS), "-ar", str(TARGET_RATE), "-c:a", "pcm_s16le", str(out)]
    subprocess.run(cmd, check=True)

    ch, sr, sw, nframes, peak, out_dur = _inspect_wav(out)
    method = "loudnorm"
    if peak < 500 or nframes <= 0 or out_dur > raw_dur + 0.3:
        print(f"  [fallback] {key}: loudnorm produced dur={out_dur:.3f}s (raw={raw_dur:.3f}s) peak={peak}; using peak normalization")
        _transcode_peak_fallback(src, out, start, dur, fade_out)
        ch, sr, sw, nframes, peak, out_dur = _inspect_wav(out)
        method = "peak-norm"

    if ch != TARGET_CHANNELS or sr != TARGET_RATE or sw != 2 or nframes <= 0 or peak < 500:
        raise AssertionError(f"Transcode assertion failed for {key}: ch={ch} sr={sr} sw={sw} nframes={nframes} peak={peak}")
    return round(out_dur, 3), peak, method


def _pack_namespace(wavs: list[Path], out_lua: Path, temp_dir: Path) -> dict[str, int]:
    tmp_lua = temp_dir / out_lua.name
    tmp_lua.unlink(missing_ok=True)
    cmd = [sys.executable, "-X", "utf8", str(AUDIO_TOOL), *(str(p) for p in wavs), "--codec", "adpcm", "--out", str(tmp_lua)]
    res = subprocess.run(cmd, capture_output=True, text=True, check=True)
    text = tmp_lua.read_text(encoding="utf-8")
    out_lua.write_text(text, encoding="utf-8", newline="\n")
    meta = json.loads(res.stdout.strip().splitlines()[-1])
    print(f"  packed {out_lua.name}: clips={meta['clips']} audio_bytes={meta['audio_bytes']:,} lua_bytes={len(text):,}")
    sizes = dict(re.findall(r'^\["([^"]+)"\]="([^"]*)",$', text, re.M))
    return {k: len(v) for k, v in sizes.items()}


def _verify_lua_compile(paths: list[Path]) -> None:
    from lupa.lua51 import LuaRuntime

    lua = LuaRuntime(unpack_returned_tuples=True)
    assert lua.lua_implementation == "Lua 5.1"
    for path in paths:
        src = path.read_text(encoding="utf-8")
        tbl = lua.execute(src)
        assert tbl is not None, f"Failed to load {path.name}"


def _load_csv_relpaths() -> dict[str, str]:
    idx: dict[str, str] = {}
    prefix = "hunter/voice/pc/english(us)/"
    for csv_path in CSV_PATHS:
        if not csv_path.exists():
            raise FileNotFoundError(f"Missing transcript CSV: {csv_path}")
        with csv_path.open("r", encoding="utf-8-sig", newline="") as f:
            for row in csv.DictReader(f):
                fn = (row.get("filename") or "").strip()
                rp = (row.get("rel_path") or "").strip().replace("\\", "/")
                if fn and rp:
                    if rp.lower().startswith(prefix):
                        rp = rp[len(prefix):]
                    idx[fn] = rp
    return idx


def _load_ext_groups() -> dict[str, list[tuple[str, str, str, None, None, None]]]:
    data = json.loads(EXT_CATALOG.read_text(encoding="utf-8"))
    idx = _load_csv_relpaths()
    result: dict[str, list[tuple[str, str, str, None, None, None]]] = {}
    for group_name, ns in (("vo_ext", NS_VO_EXT), ("radio_ext", NS_RADIO_EXT), ("easter", NS_EASTER)):
        items = data[group_name]
        clips = []
        for item in items:
            key = item["key"]
            fn = item["filename"]
            rel = idx.get(fn)
            if not rel:
                raise FileNotFoundError(f"CSV rel_path not found for {key}: {fn}")
            src = SRC_ROOTS["V"] / rel
            if not src.exists():
                raise FileNotFoundError(f"Audio source missing on disk for {key}: {src}")
            clips.append((key, "V", rel, None, None, None))
        result[ns] = clips
    return result


def _write_dur_and_manifest(work: Path, entries: list[dict], ns_b64: dict[str, tuple[int, int]]) -> dict:
    dur_map = {e["key"]: e["dur"] for e in entries}
    dur_lines = [
        f"-- Generated durations (seconds) for DIVIhud 2.7.0 audio ({len(ns_b64)} namespaces, {len(entries)} clips).",
        "return {",
    ]
    for key in sorted(dur_map):
        dur_lines.append(f"    [{json.dumps(key)}]={dur_map[key]:.3f},")
    dur_lines.append("}\n")
    dur_lua = work / "voice_dur.lua"
    dur_lua.write_text("\n".join(dur_lines), encoding="utf-8", newline="\n")

    total_b64 = sum(e["b64_len"] for e in entries)
    max_b64 = max((e["b64_len"] for e in entries), default=0)
    assert len(entries) <= MAX_TOTAL_KEYS, f"Exceeded global key ceiling: {len(entries)} > {MAX_TOTAL_KEYS}"
    assert max_b64 < MAX_B64_PER_KEY, f"Exceeded per-key b64 ceiling: {max_b64}"
    assert total_b64 < MAX_TOTAL_B64, f"Exceeded total b64 ceiling: {total_b64}"
    for ns, (cnt, _) in ns_b64.items():
        assert 1 <= cnt <= MAX_KEYS_PER_NS, f"Namespace {ns} key count out of range: {cnt}"

    manifest = {
        "namespaces": {
            ns: {"count": cnt, "total_b64": tb64}
            for ns, (cnt, tb64) in ns_b64.items()
        },
        "total_clips": len(entries),
        "total_b64": total_b64,
        "max_key_b64": max_b64,
        "sample_rate": TARGET_RATE,
        "channels": TARGET_CHANNELS,
        "codec": "adpcm",
        "clips": entries,
    }
    manifest_path = work / "voice_manifest.json"
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return manifest


def _transcode_ns(
    ns: str,
    label: str,
    clips: list[tuple[str, str, str, float | None, float | None, float | None]],
    out_lua: Path,
    temp: Path,
) -> tuple[list[dict], dict[str, int]]:
    for key, code, rel, *_ in clips:
        p = SRC_ROOTS[code] / rel
        if not p.exists():
            raise FileNotFoundError(f"Missing audio source for {key}: {p}")
    wav_dir = temp / label
    wav_dir.mkdir()
    wavs = []
    entries = []
    print(f"Transcoding {len(clips)} {label} clips to {TARGET_RATE} Hz mono PCM16 ...")
    for key, code, rel, start, dur, fade in clips:
        src = SRC_ROOTS[code] / rel
        out_wav = wav_dir / f"{key}.wav"
        actual_dur, peak, method = _transcode_clip(key, src, out_wav, start, dur, fade)
        wavs.append(out_wav)
        entries.append({
            "key": key,
            "ns": ns,
            "dur": actual_dur,
            "ch": TARGET_CHANNELS,
            "sr": TARGET_RATE,
            "sw": 2,
            "peak": peak,
            "norm": method,
            "codec": "adpcm",
            "source": f"{code}/{rel}",
            "trim": [start, dur, fade] if (start is not None or dur is not None or fade is not None) else None,
        })
    b64_map = _pack_namespace(wavs, out_lua, temp)
    for entry in entries:
        blen = b64_map[entry["key"]]
        if blen <= 0 or blen >= MAX_B64_PER_KEY:
            raise AssertionError(f"Invalid base64 length for {entry['key']}: {blen}")
        entry["b64_len"] = blen
    return entries, b64_map


def _transcode_manny(temp: Path, work: Path) -> tuple[list[dict], dict[str, int], Path]:
    manny_lua = work / "voice_manny.lua"
    entries, manny_b64 = _transcode_ns(NS_MANNY, "manny", MANNY_CLIPS, manny_lua, temp)
    return entries, manny_b64, manny_lua


def build_ext_only(work_dir: Path | None = None) -> dict:
    work = Path(work_dir) if work_dir is not None else WORK_DEFAULT
    work.mkdir(parents=True, exist_ok=True)
    sfx_lua = work / "voice_sfx.lua"
    vo_lua = work / "voice_td2.lua"
    manny_lua = work / "voice_manny.lua"
    manifest_path = work / "voice_manifest.json"
    if not (sfx_lua.exists() and vo_lua.exists() and manny_lua.exists() and manifest_path.exists()):
        raise FileNotFoundError("Existing 79-clip base voice artifacts required for incremental 2.7.0 build")

    existing = json.loads(manifest_path.read_text(encoding="utf-8"))
    kept_entries = [e for e in existing["clips"] if e["ns"] in (NS_SFX, NS_VO, NS_MANNY)]
    assert len(kept_entries) == 79, f"Expected 79 kept base clips, got {len(kept_entries)}"
    ext_groups = _load_ext_groups()
    assert len(ext_groups[NS_VO_EXT]) == 32
    assert len(ext_groups[NS_RADIO_EXT]) == 34
    assert len(ext_groups[NS_EASTER]) == 32

    seen_keys = {e["key"] for e in kept_entries}
    for ns, clips in ext_groups.items():
        assert len(clips) <= MAX_KEYS_PER_NS, (ns, len(clips))
        for key, *_ in clips:
            assert key not in seen_keys, f"Duplicate key across namespaces: {key}"
            seen_keys.add(key)

    vo_ext_lua = work / "voice_vo_ext.lua"
    radio_ext_lua = work / "voice_radio_ext.lua"
    easter_lua = work / "voice_easter.lua"
    with TemporaryDirectory(prefix="divhud_ext_") as td:
        temp = Path(td)
        vx_entries, vx_b64 = _transcode_ns(NS_VO_EXT, "vo_ext", ext_groups[NS_VO_EXT], vo_ext_lua, temp)
        rx_entries, rx_b64 = _transcode_ns(NS_RADIO_EXT, "radio_ext", ext_groups[NS_RADIO_EXT], radio_ext_lua, temp)
        ex_entries, ex_b64 = _transcode_ns(NS_EASTER, "easter", ext_groups[NS_EASTER], easter_lua, temp)

    all_entries = kept_entries + vx_entries + rx_entries + ex_entries
    ns_b64 = {
        NS_SFX: (
            sum(1 for e in kept_entries if e["ns"] == NS_SFX),
            sum(e["b64_len"] for e in kept_entries if e["ns"] == NS_SFX),
        ),
        NS_VO: (
            sum(1 for e in kept_entries if e["ns"] == NS_VO),
            sum(e["b64_len"] for e in kept_entries if e["ns"] == NS_VO),
        ),
        NS_MANNY: (
            sum(1 for e in kept_entries if e["ns"] == NS_MANNY),
            sum(e["b64_len"] for e in kept_entries if e["ns"] == NS_MANNY),
        ),
        NS_VO_EXT: (len(vx_entries), sum(vx_b64.values())),
        NS_RADIO_EXT: (len(rx_entries), sum(rx_b64.values())),
        NS_EASTER: (len(ex_entries), sum(ex_b64.values())),
    }
    manifest = _write_dur_and_manifest(work, all_entries, ns_b64)
    _verify_lua_compile([sfx_lua, vo_lua, manny_lua, vo_ext_lua, radio_ext_lua, easter_lua, work / "voice_dur.lua"])
    print(f"OK (incremental 2.7.0): {manifest['total_clips']} clips "
          f"(SFX={ns_b64[NS_SFX][0]}, VO={ns_b64[NS_VO][0]}, MANNY={ns_b64[NS_MANNY][0]}, "
          f"VO_EXT={ns_b64[NS_VO_EXT][0]}, RADIO_EXT={ns_b64[NS_RADIO_EXT][0]}, EASTER={ns_b64[NS_EASTER][0]}), "
          f"max_key_b64={manifest['max_key_b64']:,}, total_b64={manifest['total_b64']:,} "
          f"(~{manifest['total_b64'] / 1024 / 1024:.2f} MiB b64)")
    return manifest


SFX_V280_DELTA = [
    ("sfx_kill_confirm", "S", "tu23_sfx_ui_bonuskill_6c7bf0e5.wav", 0.0, 0.45, 0.04),
    ("sfx_headshot", "W", "Audio Files/0046_Chirp.mp3", 0.0, 0.25, 0.03),
    ("sfx_weakspot", "S", "y8s2/ca04/ambience/emitters/y8s2_sfx_amb_lunartag_arenabeephi_04ae6944.wav", 0.0, 0.16, 0.03),
    ("sfx_pulse_scan", "W", "Audio Files/0006_DZScan.mp3", None, None, None),
]

VO_EXT_V280_DELTA = [
    ("vx_scan", "V", "play_vai_sv_shd_scan_sob_0101_shd_shd_904162.wav", None, None, None),
    ("vx_hostiles", "V", "play_vai_sv_shd_hosti_hnd_0201_shd_shdur_904340.wav", None, None, None),
]


def _merge_lua_ns(existing_lua: Path, extra_lua: Path) -> dict[str, int]:
    """Append newly packed entries from extra_lua into existing_lua, preserving old entries verbatim."""
    old_text = existing_lua.read_text(encoding="utf-8")
    new_text = extra_lua.read_text(encoding="utf-8")
    old_pairs = dict(re.findall(r'^\["([^"]+)"\]="([^"]*)",$', old_text, re.M))
    new_pairs = dict(re.findall(r'^\["([^"]+)"\]="([^"]*)",$', new_text, re.M))
    added = []
    for k, v in new_pairs.items():
        if k not in old_pairs:
            added.append(f'["{k}"]="{v}",')
    if added:
        marker = "\n}}"
        idx = old_text.rfind(marker)
        if idx < 0:
            raise ValueError(f"Could not find closing table marker in {existing_lua}")
        merged = old_text[:idx] + "\n" + "\n".join(added) + old_text[idx:]
        existing_lua.write_text(merged, encoding="utf-8", newline="\n")
    final_pairs = {**old_pairs, **new_pairs}
    return {k: len(v) for k, v in final_pairs.items()}


def build_v280_delta(work_dir: Path | None = None) -> dict:
    """Incrementally append 4 SFX + 2 ISAC VO clips for DIVIhud 2.8.0 (177 -> 183)."""
    work = Path(work_dir) if work_dir is not None else WORK_DEFAULT
    manifest_path = work / "voice_manifest.json"
    sfx_lua = work / "voice_sfx.lua"
    vo_ext_lua = work / "voice_vo_ext.lua"
    existing = json.loads(manifest_path.read_text(encoding="utf-8"))
    existing_keys = {e["key"] for e in existing["clips"]}
    want_sfx = [c for c in SFX_V280_DELTA if c[0] not in existing_keys]
    want_vo = [c for c in VO_EXT_V280_DELTA if c[0] not in existing_keys]
    if not want_sfx and not want_vo:
        print("OK (v280 delta already present):", existing["total_clips"], "clips")
        return existing

    new_entries = []
    with TemporaryDirectory(prefix="divhud_v280_") as td:
        temp = Path(td)
        extract_dir = temp / "rar"
        extract_dir.mkdir()
        rar_files = [rel for _, code, rel, *_ in want_sfx if code == "W"]
        if rar_files:
            if not W_RAR.exists():
                raise FileNotFoundError(f"Missing RAR archive: {W_RAR}")
            subprocess.run(["tar", "-xf", str(W_RAR), "-C", str(extract_dir), *rar_files], check=True)

        if want_sfx:
            wav_dir = temp / "sfx_delta"
            wav_dir.mkdir()
            wavs, sfx_entries = [], []
            for key, code, rel, start, dur, fade in want_sfx:
                src = (extract_dir / rel) if code == "W" else (SRC_ROOTS[code] / rel)
                if not src.exists():
                    raise FileNotFoundError(f"Missing SFX source for {key}: {src}")
                out_wav = wav_dir / f"{key}.wav"
                actual_dur, peak, method = _transcode_clip(key, src, out_wav, start, dur, fade)
                wavs.append(out_wav)
                sfx_entries.append({
                    "key": key, "ns": NS_SFX, "dur": actual_dur,
                    "ch": TARGET_CHANNELS, "sr": TARGET_RATE, "sw": 2,
                    "peak": peak, "norm": method, "codec": "adpcm",
                    "source": f"{code}/{rel}",
                    "trim": [start, dur, fade] if (start is not None or dur is not None or fade is not None) else None,
                })
            tmp_sfx_lua = temp / "sfx_delta.lua"
            _pack_namespace(wavs, tmp_sfx_lua, temp)
            sfx_b64 = _merge_lua_ns(sfx_lua, tmp_sfx_lua)
            for e in sfx_entries:
                e["b64_len"] = sfx_b64[e["key"]]
            new_entries.extend(sfx_entries)

        if want_vo:
            wav_dir = temp / "vo_delta"
            wav_dir.mkdir()
            wavs, vo_entries = [], []
            for key, code, rel, start, dur, fade in want_vo:
                src = SRC_ROOTS[code] / rel
                if not src.exists():
                    raise FileNotFoundError(f"Missing VO source for {key}: {src}")
                out_wav = wav_dir / f"{key}.wav"
                actual_dur, peak, method = _transcode_clip(key, src, out_wav, start, dur, fade)
                wavs.append(out_wav)
                vo_entries.append({
                    "key": key, "ns": NS_VO_EXT, "dur": actual_dur,
                    "ch": TARGET_CHANNELS, "sr": TARGET_RATE, "sw": 2,
                    "peak": peak, "norm": method, "codec": "adpcm",
                    "source": f"{code}/{rel}", "trim": None,
                })
            tmp_vo_lua = temp / "vo_delta.lua"
            _pack_namespace(wavs, tmp_vo_lua, temp)
            vo_b64 = _merge_lua_ns(vo_ext_lua, tmp_vo_lua)
            for e in vo_entries:
                e["b64_len"] = vo_b64[e["key"]]
            new_entries.extend(vo_entries)

    all_entries = existing["clips"] + new_entries
    ns_b64 = {}
    for ns in (NS_SFX, NS_VO, NS_MANNY, NS_VO_EXT, NS_RADIO_EXT, NS_EASTER):
        rows = [e for e in all_entries if e["ns"] == ns]
        ns_b64[ns] = (len(rows), sum(e["b64_len"] for e in rows))
    manifest = _write_dur_and_manifest(work, all_entries, ns_b64)
    _verify_lua_compile([sfx_lua, vo_ext_lua, work / "voice_dur.lua"])
    print(f"OK (v280 delta): {manifest['total_clips']} clips "
          f"(SFX={ns_b64[NS_SFX][0]}, VO_EXT={ns_b64[NS_VO_EXT][0]}), "
          f"total_b64={manifest['total_b64']:,} (~{manifest['total_b64'] / 1024 / 1024:.2f} MiB b64)")
    return manifest


def build_all(work_dir: Path | None = None, rebuild_all: bool = False) -> dict:
    work = Path(work_dir) if work_dir is not None else WORK_DEFAULT
    work.mkdir(parents=True, exist_ok=True)
    if (not rebuild_all and (work / "voice_sfx.lua").exists()
            and (work / "voice_td2.lua").exists() and (work / "voice_manny.lua").exists()
            and (work / "voice_manifest.json").exists()):
        return build_ext_only(work)

    ext_groups = _load_ext_groups()
    base_clips = [(NS_SFX, *c) for c in SFX_CLIPS] + [(NS_VO, *c) for c in VO_CLIPS]
    assert len(SFX_CLIPS) == 9 and len(VO_CLIPS) == 55 and len(MANNY_CLIPS) == 15
    assert len(ext_groups[NS_VO_EXT]) == 32 and len(ext_groups[NS_RADIO_EXT]) == 34 and len(ext_groups[NS_EASTER]) == 32
    keys_seen = set()
    all_check = base_clips + [(NS_MANNY, *c) for c in MANNY_CLIPS]
    for ns, clips in ext_groups.items():
        all_check += [(ns, *c) for c in clips]
    for _, key, *_ in all_check:
        assert key not in keys_seen, f"Duplicate key: {key}"
        keys_seen.add(key)

    if not W_RAR.exists():
        raise FileNotFoundError(f"Missing RAR archive: {W_RAR}")
    for _, key, code, rel, *_ in base_clips:
        if code == "W":
            continue
        p = SRC_ROOTS[code] / rel
        if not p.exists():
            raise FileNotFoundError(f"Missing audio source for {key}: {p}")

    manifest_entries = []

    with TemporaryDirectory(prefix="divhud_voice_") as td:
        temp = Path(td)
        extract_dir = temp / "rar"
        extract_dir.mkdir()
        subprocess.run(
            ["tar", "-xf", str(W_RAR), "-C", str(extract_dir), "Audio Files/0047_Div2SingleTic.mp3"],
            check=True,
        )
        w_file = extract_dir / "Audio Files" / "0047_Div2SingleTic.mp3"
        if not w_file.exists():
            raise FileNotFoundError(f"tar extraction did not produce {w_file}")

        wav_dir_sfx = temp / "sfx"
        wav_dir_vo = temp / "vo"
        wav_dir_sfx.mkdir()
        wav_dir_vo.mkdir()

        sfx_wavs, vo_wavs = [], []
        print(f"Transcoding {len(base_clips)} base clips to {TARGET_RATE} Hz mono PCM16 ...")
        for ns, key, code, rel, start, dur, fade in base_clips:
            src = w_file if code == "W" else (SRC_ROOTS[code] / rel)
            out_wav = (wav_dir_sfx if ns == NS_SFX else wav_dir_vo) / f"{key}.wav"
            actual_dur, peak, method = _transcode_clip(key, src, out_wav, start, dur, fade)
            if ns == NS_SFX:
                sfx_wavs.append(out_wav)
            else:
                vo_wavs.append(out_wav)
            manifest_entries.append({
                "key": key,
                "ns": ns,
                "dur": actual_dur,
                "ch": TARGET_CHANNELS,
                "sr": TARGET_RATE,
                "sw": 2,
                "peak": peak,
                "norm": method,
                "codec": "adpcm",
                "source": f"{code}/{rel}",
                "trim": [start, dur, fade] if (start is not None or dur is not None or fade is not None) else None,
            })

        sfx_lua = work / "voice_sfx.lua"
        vo_lua = work / "voice_td2.lua"
        sfx_b64 = _pack_namespace(sfx_wavs, sfx_lua, temp)
        vo_b64 = _pack_namespace(vo_wavs, vo_lua, temp)
        base_b64 = {**sfx_b64, **vo_b64}
        for entry in manifest_entries:
            blen = base_b64[entry["key"]]
            if blen <= 0 or blen >= MAX_B64_PER_KEY:
                raise AssertionError(f"Invalid base64 length for {entry['key']}: {blen}")
            entry["b64_len"] = blen

        manny_entries, manny_b64, manny_lua = _transcode_manny(temp, work)
        vo_ext_lua = work / "voice_vo_ext.lua"
        radio_ext_lua = work / "voice_radio_ext.lua"
        easter_lua = work / "voice_easter.lua"
        vx_entries, vx_b64 = _transcode_ns(NS_VO_EXT, "vo_ext", ext_groups[NS_VO_EXT], vo_ext_lua, temp)
        rx_entries, rx_b64 = _transcode_ns(NS_RADIO_EXT, "radio_ext", ext_groups[NS_RADIO_EXT], radio_ext_lua, temp)
        ex_entries, ex_b64 = _transcode_ns(NS_EASTER, "easter", ext_groups[NS_EASTER], easter_lua, temp)
        manifest_entries.extend(manny_entries + vx_entries + rx_entries + ex_entries)

    ns_b64 = {
        NS_SFX: (len(SFX_CLIPS), sum(sfx_b64.values())),
        NS_VO: (len(VO_CLIPS), sum(vo_b64.values())),
        NS_MANNY: (len(MANNY_CLIPS), sum(manny_b64.values())),
        NS_VO_EXT: (len(vx_entries), sum(vx_b64.values())),
        NS_RADIO_EXT: (len(rx_entries), sum(rx_b64.values())),
        NS_EASTER: (len(ex_entries), sum(ex_b64.values())),
    }
    manifest = _write_dur_and_manifest(work, manifest_entries, ns_b64)
    _verify_lua_compile([sfx_lua, vo_lua, manny_lua, vo_ext_lua, radio_ext_lua, easter_lua, work / "voice_dur.lua"])
    print(f"OK: {manifest['total_clips']} clips across 6 namespaces, "
          f"all {TARGET_RATE} Hz mono, max_key_b64={manifest['max_key_b64']:,}, total_b64={manifest['total_b64']:,} "
          f"(~{manifest['total_b64'] / 1024 / 1024:.2f} MiB b64)")
    return manifest


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--work", type=Path, default=WORK_DEFAULT)
    parser.add_argument("--rebuild-all", action="store_true", help="Re-transcode all 177 clips including existing 79")
    parser.add_argument("--v280-delta", action="store_true", help="Append 4 SFX + 2 ISAC VO clips for DIVIhud 2.8.0")
    args = parser.parse_args()
    if args.v280_delta:
        build_v280_delta(args.work)
    else:
        build_all(args.work, rebuild_all=args.rebuild_all)


if __name__ == "__main__":
    main()
