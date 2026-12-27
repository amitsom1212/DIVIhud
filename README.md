# DIVIhud

![DIVIhud 2.8.8 3D Scan Showcase](./assets/01_cover_v288_3d_scan.jpg)

**A Division 2-inspired tactical HUD, 3D holographic scan & SHD Joint Radio Suite for *Helldivers 2*.**  
Built for **pure Lua 5.1**, **MDL3.6**, and **HD2 Data Hub 0.7.5** (zero FFI, zero `bundles.nxa`, zero exe offsets).

> - Authorized independent branch refactored and expanded from the original Division HUD mod by **[@肥仔Aigo_Channel](https://space.bilibili.com/2069615?spm_id_from=333.337.0.0)**.
> - Special thanks to **[@Ahkmenrah](https://space.bilibili.com/473858473?spm_id_from=333.40164.0.0)** (**HolographicHUD**) for generous direct authorization of the `scan_root` 3D holographic scan shader (`2026-12-24`) and invaluable technical reference on world-camera projection & API compatibility.

---

## Downloads

- **GitHub Releases (this repo)**: **`DIVIhud-2.8.9.zip`** — latest release (**Borda Medium** edition), adding deep runtime performance optimizations (cached active camera validation, 4-point pinhole compass basis & zero-alloc clipping, `scan3d` dirty/bounds caching & idle sleep, zero-closure vector reads, combat GC polish, and optional `Low Overhead` preset) on top of the `2.8.8` visual suite.
- **NexusMods / AyakaMods**: **`DIVIhud-2.8.9-public.zip`** — Public **SIL OFL 1.1 (`Rajdhani`)** open-licensed font edition (defaults to pure English, switchable in-game to Bilingual EN+ZH or Chinese).

---

## What's New in 2.8.9

- **Deep Performance Optimization (Zero Visual Regression)** — Decoupled per-frame camera pose validation from enumerating all ~41 `core/units/camera` units, upgraded `Arc.draw_compass` to a reusable 4-point pinhole basis (52 -> 4 `world_to_screen` calls, 0 stationary) with zero-alloc segment clipping, eliminated duplicate camera queries and idle GPU uploads in `scan3d`, removed hot-path closure `pcall`s and combat full `collectgarbage('collect')` hitches, and added optional **Performance Preset (`Balanced` / `Low Overhead`)** plus lightweight 10s `debug_log` perf telemetry.

## What's New in 2.8.x → 2.8.8

- **3D World-Space Holographic Pulse Scan (`scan_root`)** — Terrain- and wall-hugging **TD2 tactical amber-orange 3D waves** driven natively via pure Lua 5.1 + Stingray `ProceduralMesh` / `RenderBuffer` (~380 KB compressed, zero FFI), featuring a **3-wave pulse sequence**, reticle shock arc, 0-byte hidden shader modes (**3D enemy lock rings** + **vertical holo pillars**), and seamless automatic 2D fallback (`3D Holo Scan Wave` toggle).
- **World-Anchored Overlays (Zero Camera Drift)** — Active camera bound via `World.debug_camera_pose` with verified Y-axis projection and render-frame camera caching:
  - **Fig.2 Enemy Lock Brackets**: 4-corner tier-colored brackets with translucent frosted backing, 1px vertical stems, and a `0.55s` **blur-to-sharp reveal** animation.
  - **Ground Compass Ring**: Bold white ticks & amber North marker (`N/E/S/W` or `北/东/南/西`) anchored cleanly at the player's feet.
  - **Stratagem Holo Pillars & Crosshair Rangefinder**: Dual caution rings with countdown tags and live aim-point distance (`18.2M`) in unified **Borda / Rajdhani** typography.
- **Punchy Combat Feedback & Upgraded Enemy Bars** — 5-level TD2 hitmarkers (diamond tapered yellow `weakspot` `#E2BA54`, explosive kill-X rebound, white-core headshot), **Fixed Screen Center vs. Follow Reticle** anchor toggle, **upper-right safe-zone 4-color damage stack**, unsegmented tier-colored enemy HP bars (normal `#D0453E`, elite `#9B6BE8`, heavy `#E5B842`) with a narrow **6-segment weakpoint bar** above, and clean friendly names (filtering `charger_tier2`, `siege_engine`, etc.).
- **Restrained Etched Frosted Glass & Slender End-Capped Top Rail** — Continuous white end-capped backpack rail (`|———   |`) with feathered glass sheen (`td2_pack_sheen.png`), `5 | 5 | 5` 15-segment HP bar (~4.0s blue stim tint), frosted etched crimson **`XX THREATS DETECTED`** banner with unified display numerals, and lively world-anchor follow with 2–4px micro-parallax.
- **Performance & Stability** — Fixed-rect canvas placeholders, quantized `same_pixels` early-exit, module-level `pcall` circuit breaker, respawn settle guard, and strict `userdata` checks preventing `int player.unit` crashes.
- **SHD Joint Tactical Radio (6 Namespaces · 183 Audio Clips · 170 Bilingual Captions · 9 Speakers)** — `ISAC`, `MANNY`, `KELSO`, `DISPATCH`, `PILOT`, `QUARTER`, `RHODES`, `KEENER`, and `NPC` powered by a no-repeat **Shuffle Bag**, 150m/165m jammer hysteresis, tiered idle chatter, fish-tacos continuity, and scan/hit/kill SFX. *(Friendly-fire P0 voice alerts temporarily disabled pending upstream `victim.peer`.)*
- **In-Game Language Switch** — Switch freely between **English**, **Bilingual (EN+ZH)**, and **Chinese**.

![In-Game Action Demo](./assets/06_demo_v288_action.gif)

---

## Requirements & Installation

1. Install **[MDL3.6 Preview](https://github.com/Zer0TheObserver/MDL3-preview/releases/tag/A8FQ)** *(includes **HD2 Data Hub 0.7.5**)* at highest priority. Remove or disable any older `MDL3 3.0` package first.
2. Download `DIVIhud-2.8.9.zip` from [Releases](https://github.com/amitsom1212/DIVIhud/releases/tag/v2.8.9) and import it into Arsenal (disable older `DivisionHUD` versions first).
3. Enable `Division HUD` and deploy.
4. Configure everything in-game under **ESC → MDL3.6 Settings → DIVIhud**.

---

## In-Game Screenshots (2.8.x)

| Stratagem Beacon & Ground Compass | Heavy Explosion & Overheat State |
| :---: | :---: |
| ![Beacon & Threat](./assets/02_ingame_beacon_and_threat.jpg) | ![Explosion & Overheat](./assets/03_ingame_explosion_overheat.jpg) |
| **Barrage Combat** | **Vehicle & Squad Action** |
| ![Barrage Combat](./assets/04_ingame_barrage_combat.jpg) | ![FRV Action](./assets/05_ingame_frv_action.jpg) |

---

## Known Notes

- **Stamina Bar**: `HD2 Data Hub 0.7.5` does not currently expose a stamina value; the bottom hairline tracks weapon heat on heat-based arms and remains a clean accent baseline otherwise.
- **Stim Blue Tint**: Driven by stim count falling edge (`~4.0s` active window) since Data Hub does not currently expose a dedicated stim-active flag.
- **Handheld Throw Arc**: Currently gated off in live builds pending safe `userdata` player-unit binding (`HD2Data` exposes `player.unit` as an integer ID, which cannot be passed directly to Stingray `Unit.*` APIs).
- **Co-Running with `Objective Tracker`**: Intermittent `0xC0000409` fail-fast crashes were observed during non-mission/transition testing when running alongside `Objective Tracker` (suspected contention/overhead on shared engine queries, not yet confirmed). Logged for investigation in an upcoming release with additional crash data.

---

## Contributing & Reporting Issues

Please open a structured Issue using our templates under [Issues](https://github.com/amitsom1212/DIVIhud/issues/new/choose) (`Bug Report`, `Feature Request`, or `Subtitle / POI Fix`).  
See [CONTRIBUTING.md](./CONTRIBUTING.md) for local build setup (`local_paths.example.json`), branch/worktree workflow, and CI checks.

## License & Ownership

- **Source-Available (`MITNC-1.1` — MIT + No Capture License)**: See [LICENSE](./LICENSE) (`SPDX-License-Identifier: LicenseRef-MITNC-1.1`, archived copy at [licenses/MITNC-1.1.txt](./licenses/MITNC-1.1.txt)). Updated from `MITNC-1.0` to the official `MITNC-1.1` terms from `the-shop/mitnc` (see the full license text for exact definitions, exclusions, safe harbors, and 30-day verifiable exit ramp). *(Note: pre-built `2.8.9` release archives still contain the archived `licenses/MITNC-1.0.txt` file from the build step; future builds will bundle `MITNC-1.1.txt` directly.)*
- **Third-Party Assets**: All game-referenced names, text, voice lines, SFX, icons, and textures remain the sole property of their respective copyright holders and studios (**Ubisoft / Massive Entertainment**, **Arrowhead Game Studios / Sony Interactive Entertainment**).
- **Original Base Author**: [@肥仔Aigo_Channel](https://space.bilibili.com/2069615?spm_id_from=333.337.0.0) (authorized independent fork).
- **3D Scan Wave Shader (`scan_root`, `2.8.3+`)**: `content/HolographicHUD/material/scan_root` (`0x1a546173117e32ad`) from **HolographicHUD** by [**@Ahkmenrah**](https://space.bilibili.com/473858473?spm_id_from=333.40164.0.0), used with explicit direct authorization granted on 2026-12-24 (see [licenses/HolographicHUD-scan-shader-AUTH.txt](./licenses/HolographicHUD-scan-shader-AUTH.txt)). The binary material is **not** committed to this public Git tree; release ZIPs bundle it locally via `local_config.py`, and pure Lua builds fall back cleanly to 2D pulse sweeps.
- **Additional Attribution**: See [licenses/Pixel-Tactical-HUD.txt](./licenses/Pixel-Tactical-HUD.txt) and [fonts/OFL.txt](./fonts/OFL.txt) (`Rajdhani`, SIL OFL 1.1).
