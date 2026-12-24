"""Generate build/voice_subs.lua bilingual captions (EN + ZH + speaker) for all 168 spoken clips.

Preserves all 70 existing VO + Manny captions and merges the 98 new DIVIhud 2.7.0 captions
from reference/td2_ext_clips.json, cross-checked against build/voice_manifest.json.
"""
from __future__ import annotations

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent
WORK_DEFAULT = ROOT / "build"
SCRIPT_DOC = ROOT / "ISAC场景语音清单与触发剧本.md"
EXT_CATALOG = ROOT / "reference" / "td2_ext_clips.json"

ZH_MAP = {
    "vo_auth": "国土战略局特工身份已验证。",
    "vo_disrupt_1": "系统遭受干扰。",
    "vo_disrupt_2": "系统运行异常。",
    "vo_restore_1": "系统恢复上线。",
    "vo_restore_2": "系统已恢复。",
    "vo_uplink_lost": "上行链路中断。",
    "vo_uplink_bad": "上行链路不稳定。",
    "vo_uplink_ok": "上行链路已恢复。",
    "vo_access_denied": "访问被拒。",
    "vo_access_ok": "访问已授权。",
    "vo_ped": "检测到便携式电子设备。",
    "vo_intel": "已获取情报。",
    "vo_panel": "附近发现访问面板。",
    "vo_term_on": "终端已上线。",
    "vo_workstation": "检测到工作站。",
    "vo_upload_ok": "数据上传完成。",
    "vo_echo_1": "附近有回声信号。",
    "vo_echo_corrupt": "附近检测到损坏的回声信号。",
    "vo_cp_1": "检测到敌方控制点。",
    "vo_cp_2": "已识别敌方控制点。",
    "vo_cp_3": "附近有敌方控制点。",
    "vo_guarded_1": "检测到附近有敌军把守的据点。",
    "vo_guarded_2": "附近有敌军驻守。",
    "vo_bcast_1": "检测到敌方广播。",
    "vo_bcast_2": "已截获敌方无线电。",
    "vo_turret_def": "检测到启动中的敌方炮塔防御。",
    "vo_launcher": "检测到活跃发射阵地。",
    "vo_sam": "防空导弹阵地正在上线。",
    "vo_stockpile": "检测到物资储备。",
    "vo_valve": "检测到压力阀门。",
    "vo_power_relay": "检测到电力中继器。",
    "vo_power_over": "检测到电力过载。",
    "vo_toxic": "检测到有毒危害。",
    "vo_survivors": "正在扫描幸存者。",
    "vo_contam_in": "进入污染区域。",
    "vo_contam_out": "离开污染区域。",
    "vo_safe_in": "进入安全区域。",
    "vo_safe_out": "离开安全区域。",
    "vo_supply_in": "空投补给即将到达。",
    "vo_supply_ok": "空投补给成功。",
    "vo_hrt": "检测到高危目标。",
    "vo_reinf": "敌方增援正在赶来。",
    "vo_trauma": "检测到严重创伤。",
    "vo_critical": "生命体征危急。",
    "vo_med_aid": "需要立即医疗支援。",
    "vo_agent_down": "有特工倒地。",
    "vo_agent_dead": "特工生命体征归零。",
    "vo_team_join": "另一名特工已加入小队。",
    "vo_team_left": "一名特工已离开小队。",
    "vo_leader": "你已晋升为小队队长。",
    "vo_obj_poi": "检测到兴趣目标。",
    "vo_tank": "检测到坦克单位。",
    "vo_manny_watch": "破手表，真他妈坑人！",
    "vo_manny_worked": "见鬼，居然真管用了！",
    "vo_manny_thanks": "谢了，ISAC。",
    "m_kill_01": "目标倒下，干得好。",
    "m_kill_02": "干掉目标了，漂亮。",
    "m_kill_03": "目标已清除，干得不错。",
    "m_clear_01": "又解决一个。干得好，特工。",
    "m_clear_02": "看来你又拿下一笔赏金，干得漂亮。",
    "m_spot_01": "那就是目标，特工。",
    "m_spot_02": "那就是你的目标。",
    "m_spot_03": "特工，发现目标。",
    "m_near_01": "目标就在附近。",
    "m_near_02": "目标就在你附近，特工。",
    "m_near_03": "目标就在近处。",
    "m_alert_01": "全体红色警戒，进入战斗岗位！",
    "m_clear_zone_01": "红色警戒解除，一切安全。",
    "m_clear_zone_02": "好了，局势已经稳定，红色警戒解除。",
    "m_thanks_01": "谢谢你守护我们的安全，特工。",
    "vx_scan": "正在扫描。",
    "vx_hostiles": "侦测到敌对目标。",
}

MANNY_EN_MAP = {
    "vx_scan": "Scanning.",
    "vx_hostiles": "Hostiles detected.",
    "m_kill_01": "Target down. Good job.",
    "m_kill_02": "You got the target. Nice.",
    "m_kill_03": "Target neutralized. Good work.",
    "m_clear_01": "That's another one down. Good job, Agent.",
    "m_clear_02": "Looks like you earned yourself another bounty. Well done.",
    "m_spot_01": "That's the target, Agent.",
    "m_spot_02": "That's your target.",
    "m_spot_03": "Agent, target spotted.",
    "m_near_01": "The target is nearby.",
    "m_near_02": "Target is near you, Agent.",
    "m_near_03": "Target near you.",
    "m_alert_01": "Code Red people, battle stations.",
    "m_clear_zone_01": "Base no longer at Code Red. All clear.",
    "m_clear_zone_02": "Alright, things have calmed down. Code Red no longer in effect.",
    "m_thanks_01": "Thank you for keeping us safe, Agent.",
}


def build_subs(work_dir: Path | None = None) -> Path:
    from generate_assets import CHARACTERS

    work = Path(work_dir) if work_dir is not None else WORK_DEFAULT
    out = work / "voice_subs.lua"
    manifest = json.loads((work / "voice_manifest.json").read_text(encoding="utf-8"))
    vo_keys = sorted(c["key"] for c in manifest["clips"] if not c["key"].startswith("sfx_"))
    if not SCRIPT_DOC.exists() and out.exists():
        old_text = out.read_text(encoding="utf-8")
        existing = dict(re.findall(r'^    \["([^"]+)"\]=(\{.*\}),$', old_text, re.M))
        en_map = dict(MANNY_EN_MAP)
        zh_map = dict(ZH_MAP)
        speaker_map: dict[str, str] = {}
        ext_data = json.loads(EXT_CATALOG.read_text(encoding="utf-8"))
        for group_name in ("vo_ext", "radio_ext", "easter"):
            for item in ext_data[group_name]:
                k = item["key"]
                en_map[k] = item["en"]
                zh_map[k] = item["zh"]
                speaker_map[k] = item["speaker"]
        rows = {}
        for k in vo_keys:
            if k in existing:
                rows[k] = existing[k]
            else:
                speaker = speaker_map.get(k, "ISAC")
                rows[k] = f"{{s={json.dumps(speaker)},en={json.dumps(en_map[k])},zh={json.dumps(zh_map[k], ensure_ascii=False)}}}"
        lines = [f"-- Generated bilingual subtitles (EN + ZH) for DIVIhud 2.8.0 ({len(vo_keys)} spoken clips).", "return {"]
        for key in vo_keys:
            lines.append(f"    [{json.dumps(key)}]={rows[key]},")
        lines.append("}\n")
        out.write_text("\n".join(lines), encoding="utf-8", newline="\n")
        print(f"Updated {out} incrementally ({len(vo_keys)} bilingual captions)")
        return out
    doc = SCRIPT_DOC.read_text(encoding="utf-8")

    # Parse English transcripts from Sections 4.2 & 4.3 tables and merge Manny + 2.7.0 ext catalogs.
    en_map = dict(MANNY_EN_MAP)
    zh_map = dict(ZH_MAP)
    speaker_map: dict[str, str] = {}
    for m in re.finditer(r"^\| `(vo_[a-z0-9_]+)` \| `[^`]+` \| [0-9.]+s \| ([^|]+?) \|$", doc, re.M):
        en_map[m.group(1)] = m.group(2).strip()

    ext_data = json.loads(EXT_CATALOG.read_text(encoding="utf-8"))
    for group_name in ("vo_ext", "radio_ext", "easter"):
        for item in ext_data[group_name]:
            k = item["key"]
            en_map[k] = item["en"]
            zh_map[k] = item["zh"]
            speaker_map[k] = item["speaker"]

    missing_en = [k for k in vo_keys if k not in en_map]
    missing_zh = [k for k in vo_keys if k not in zh_map]
    if missing_en or missing_zh:
        raise AssertionError(f"Missing subtitles: en={missing_en} zh={missing_zh}")

    allowed = set(CHARACTERS + " ")
    bad_chars = {}
    for k in vo_keys:
        missing = sorted({ch for ch in en_map[k] if ch not in allowed})
        if missing:
            bad_chars[k] = missing
    if bad_chars:
        raise AssertionError(f"English captions contain characters missing from glyph CHARACTERS: {bad_chars}")

    lines = [f"-- Generated bilingual subtitles (EN + ZH) for DIVIhud 2.7.0 ({len(vo_keys)} spoken clips).", "return {"]
    for key in vo_keys:
        if key in speaker_map:
            speaker = speaker_map[key]
        elif key.startswith("vo_manny_") or key.startswith("m_"):
            speaker = "MANNY"
        else:
            speaker = "ISAC"
        entry = f"s={json.dumps(speaker)},en={json.dumps(en_map[key])},zh={json.dumps(zh_map[key], ensure_ascii=False)}"
        lines.append(f"    [{json.dumps(key)}]={{{entry}}},")
    lines.append("}\n")

    out = work / "voice_subs.lua"
    out.write_text("\n".join(lines), encoding="utf-8", newline="\n")
    print(f"Generated {out} ({len(vo_keys)} bilingual captions, {len(''.join(lines)):,} chars)")
    return out


if __name__ == "__main__":
    build_subs()
