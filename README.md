# DIVIhud

![DIVIhud 2.8.8 Cover](./assets/01_cover_banner.png)

**A Division 2-inspired tactical HUD & SHD Joint Radio Suite for *Helldivers 2*.**  
Built for **pure Lua 5.1**, **MDL3.6**, and **HD2 Data Hub 0.7.5**.

> Authorized independent branch refactored and expanded from the original Division HUD mod by **[@肥仔Aigo_Channel](https://space.bilibili.com/2069615?spm_id_from=333.337.0.0)**.

---

## Downloads

- **GitHub Releases (this repo)**: **`DIVIhud-2.8.8.zip`** — latest release (**Borda Medium** edition), featuring the authorized **`scan_root` 3D holographic scan wave**, **3 consecutive pulse scan waves**, **kill/weakspot impact feedback**, unified display-font rangefinder & threat banner numerals, and the **repositioned upper-right safe-zone damage count column**.
- **NexusMods / AyakaMods**: Public **SIL OFL 1.1 (`Rajdhani`)** edition for platforms requiring open-licensed fonts.

---

## Highlights

- **Restrained Etched Frosted Glass** — Cool-neutral translucent plates with subtle micro-grain sheen and a single 1px top highlight rail, legible across dark night maps, purple skies, and desert dust storms.
- **3-Layer Top Status Stack**:
  1. Auto-hiding **Backpack Ammo Rail**;
  2. **`5 | 5 | 5` 15-Segment Health Bar** (10 HP/pip, instant-drop hit flash, white trailing ghost bar, and **~4.0s blue stim tint**);
  3. **Stamina / Weapon Heat Hairline** (live heat bar + `SINK x` readout on heat arms).
- **Compact Tactical Waist Panel** — Orange low-ammo/overheat flip (`≤25%` / `LOCK`), recoil micro-kick, refill shimmer, 3 nearest POI distances (`0.35s` throttled, `8m` hysteresis), 2 nearest POI icons & tags, TD2 grenade/stim silhouettes, and centered stratagems with multi-slot concurrent ready flashes.
- **SHD Joint Tactical Radio** — **6 audio namespaces / 177 TD2 voice lines / 9 speakers** (`ISAC`, `MANNY`, `KELSO`, `DISPATCH`, `PILOT`, `QUARTER`, `RHODES`, `KEENER`, `NPC`) powered by a no-repeat **Shuffle Bag**, dynamic combat/POI/TK triggers, 60s/120s idle chatter, and cross-character continuity.
- **Right-Side Live EQ Subtitles & 4-Corner Anchor Popups** — Positioned cleanly beneath the waist panel to avoid native bottom-center prompts.
- **Combat Feedback & `5 | 5` Squad Overlay** — Crosshair hit/armor/kill markers, 3-color vertical damage stack, slim heavy enemy bar, locked-coordinate `5 | 5` squad cover, and repositioned lower-left safe latency readout.

![HUD Dynamics Demo](./assets/05_demo_hud_dynamics.gif)

![SHD Radio Roster Demo](./assets/06_demo_radio_roster.gif)

---

## Requirements & Installation

1. Install **[MDL3.6 Preview](https://github.com/Zer0TheObserver/MDL3-preview/releases/tag/A8FQ)** *(includes **HD2 Data Hub 0.7.5**)* at highest priority. Remove or disable any older `MDL3 3.0` package first.
2. Download `DIVIhud-2.8.8.zip` from [Releases](https://github.com/amitsom1212/DIVIhud/releases) and import it into Arsenal (disable older `DivisionHUD` versions first).
3. Enable `Division HUD` and deploy.
4. Configure everything in-game under **ESC → MDL3.6 Settings → DIVIhud**.

---

## Screenshots

| Waist Panel Breakdown | Radio & Anchor Popups | Combat & Squad Bars |
| :---: | :---: | :---: |
| ![Waist Panel](./assets/02_closeup_waist_panel.png) | ![Radio & Popups](./assets/03_closeup_radio_and_anchors.png) | ![Combat & Squad](./assets/04_closeup_combat_and_squad.png) |

---

## Known Notes

- **Stamina Bar**: `HD2 Data Hub 0.7.5` does not currently expose a stamina value; the bottom hairline tracks weapon heat on heat-based arms and remains a clean accent baseline otherwise.
- **Stim Blue Tint**: Driven by stim count falling edge (`~4.0s` active window) since Data Hub does not currently expose a dedicated stim-active flag.

---

- **In-Game Language Switch (`2.7.1+`)**: Switch between **English**, **Bilingual (EN+ZH)**, and **Chinese** across subtitles, speaker tags, warning badges, POI discovery cards, weapon mode cards, enemy health bars, and MDL Settings.

---

## Contributing & Reporting Issues

Please open a structured Issue using our templates under [Issues](https://github.com/amitsom1212/DIVIhud/issues/new/choose) (`Bug Report`, `Feature Request`, or `Subtitle / POI Fix`).  
See [CONTRIBUTING.md](./CONTRIBUTING.md) for local build setup (`local_paths.example.json`), branch/worktree workflow, and CI checks.

## License & Ownership

- **Free & Open-Source (`MITNC-1.0` — MIT + NO CLAUDE)**: See [LICENSE](./LICENSE). Standard MIT permissions apply to everyone worldwide, expressly excluding Anthropic, PBC, its affiliates, employees/contractors acting on its behalf, crawlers/training/evaluation pipelines, and Claude / Claude Code products.
- **Third-Party Assets**: All game-referenced names, text, voice lines, SFX, icons, and textures remain the sole property of their respective copyright holders and studios (**Ubisoft / Massive Entertainment**, **Arrowhead Game Studios / Sony Interactive Entertainment**).
- **Original Base Author**: [@肥仔Aigo_Channel](https://space.bilibili.com/2069615?spm_id_from=333.337.0.0) (authorized independent fork).
- **3D Scan Wave Shader (`scan_root`, `2.8.3+`)**: `content/HolographicHUD/material/scan_root` (`0x1a546173117e32ad`) from **HolographicHUD** by [**@Ahkmenrah**](https://space.bilibili.com/473858473?spm_id_from=333.40164.0.0), used with explicit direct authorization granted on 2026-12-24 (see [licenses/HolographicHUD-scan-shader-AUTH.txt](./licenses/HolographicHUD-scan-shader-AUTH.txt)). Special thanks to **@Ahkmenrah** for the `scan_root` 3D holographic scan shader authorization and for technical assistance on world-camera projection / API compatibility reference. The binary material is **not** committed to this public Git tree; release ZIPs bundle it locally via `local_config.py`, and pure Lua builds fall back cleanly to 2D pulse sweeps.
- **Additional Attribution**: See [licenses/Pixel-Tactical-HUD.txt](./licenses/Pixel-Tactical-HUD.txt).
