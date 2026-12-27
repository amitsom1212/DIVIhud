# DIVIhud 2.8.9 (Public Edition)

Tactical HUD overlay for **Helldivers 2**, built around a clean, sharp-cornered *The Division 2* visual language with frosted etched glass panels, a 15-segment `5 | 5 | 5` health bar, slender end-capped continuous white backpack rail with feathered glass sheen, dynamic stratagem ready pulses, Fig.2-styled tier-colored unsegmented enemy HP bars (red/purple/gold) with a narrow 6-segment weakpoint bar above, refined center-anchored 5-level TD2 hitmarkers with diamond weakspot X, 4-color floating damage column, frosted crimson threat banner & dual-wave amber pulse scan with 4-corner lock brackets + 1px stems, non-bounce throw arc estimate & `D.strikes()` markers, Stingray bone world-anchor follow with 2-4px parallax, and a 6-namespace SHD tactical voice channel.

This Public Edition defaults to **pure English** across all HUD readouts, popups, subtitles, and MDL Settings, ships baked glyph sheets from the open-source **Rajdhani** typeface (SIL Open Font License 1.1), and lets you switch freely between **English / Bilingual (EN+ZH) / Chinese** in-game.

## Requirements

- **MDL3.6 `3.6.0-dev.1`** (remove/disable legacy MDL3 3.0 before installing)
- **HD2 Data Hub `0.7.5`**
- Pure Lua 5.1 runtime (no LuaJIT / `ffi` / `bit` / `PhysicsWorld.raycast`); EAC-compatible MDL3 addon packaging
- Enable only one HUD overlay mod at a time

## Highlights (2.8.9)

- **Deep Performance Optimization (Zero Visual Regression)**: Decoupled active camera validation from 41-camera enumeration (`units_by_resource` drops to ~1/sec), switched `Arc.draw_compass` to a reusable 4-point pinhole basis (52 -> 4 `world_to_screen` calls, 0 stationary) with zero-alloc segment clipping, eliminated duplicate camera scans and idle `update_buffer` / `set_bounding_box` uploads in `scan3d`, replaced hot-path closure `pcall`s, and removed combat full `collectgarbage('collect')` hitches.
- **Optional Performance Preset & 10s Perf Stats**: Added `Performance Preset` (`Balanced` default / `Low Overhead` caps decorative fx & compass to 30Hz and trims secondary 3D rings while keeping HP/ammo/stratagems accurate) plus lightweight 10s perf stats when `debug_log` is enabled.

## Highlights (2.8.8)

- **Unified Display Typography & Cleaner Rangefinder**: Rangefinder and threat banner numerals now share the open-licensed **Rajdhani** display typeface; the rangefinder avoids the white backpack rail band for unobstructed readability.
- **Safer Damage Count Column**: Moved the damage count column to the upper-right safe zone below the native top-right mission/objective bar, clear of both the main HUD stack and native corner UI.
- **Attribution**: Formal thanks to [**@Ahkmenrah**](https://space.bilibili.com/473858473?spm_id_from=333.40164.0.0) (**HolographicHUD**) for the authorized `scan_root` 3D holographic scan shader and world-camera projection / API compatibility technical reference.

## Highlights (2.8.7)

- **World Projection Y-Flip & Per-Frame Camera Cache**: Fixed `M3.project_fn` bottom-left-to-top-left Y inversion (`M3.sh - sy * py`) so the ground compass stays welded to your feet and enemy lock markers track camera pitch accurately; eliminated low-rate camera caching lag via per-render-frame `M3.cam_seq`.
- **3-Wave High-Impact Pulse Scan**: Emits 3 consecutive amber-orange scan waves (`pulse_waves`, default 3, 3.55s interval, descending gains 1.00/0.78/0.56) with stronger `scan3d` parameters (`strength=4.8`, `width=2.2m`), a crisp `0.22s` segmented center shock arc, and a tighter frosted crimson threat banner.
- **Punchier Kill/Weakspot/Head Hitmarkers & Bolder Ground Compass**: Added `1.38x -> 1.0x` kill pop with `0.40s` linger, inner burst ticks, restrained `0.18s` shock ring, sharper `#E6BE52` diamond weakspot snap, `0.06s` white headshot core flash, and thicker ground compass ticks (`2.6/3.4/4.2*s`, labels `13/15*s`).

## Highlights (2.8.6)

- **`scan3d` `callable`/`rawget` Fix & Amber Strike Scan Rings**: Resolved false `ProceduralMesh/RenderBuffer API missing` detection on MDL3.6 (supports `userdata` namespaces, `__call` metatables, and per-field `type(...)` diagnostics), and extended `scan_root` (`mode 0.01`, `#E86C2A`) to active `D.strikes()` landing rings with automatic 2D fallback.
- **World-Bound Camera Selection (`debug_camera_pose`)**: Matches the true active render camera every frame so the brightened/thickened ground compass (`#F8FAFC` / `#E86C2A` North) and progressive-reveal (`0.55s`) enemy lock markers stay locked to 3D world coordinates across camera rotations.
- **Sealed Enemy Codename Bypasses**: Unified marker prewarm, `enemy_card`, and `Pulse.poll` through `enemy_name()` (`siege_engine` -> friendly localized/EN title).

## Highlights (2.8.5)

- **Projection & Backface Alignment + Holo Lock Backing**: Unified `M3.project_fn` with `enemy_bar_screen` (`depth > 0.5` culling + `NaN/Inf` guard + `* M3.px, * M3.py` reference pixel conversion), plus restrained translucent holo backing inside Fig.2 4-corner lock brackets.
- **Enemy Codename Guard & Hitmarker Anchor Switch**: Auto-built `ENEMY_SEM_ZH` tail lookup (`charger_tier2` never leaks raw codename); added `Hitmarker Anchor` (`Fixed Screen Center` default / `Follow Reticle`).
- **`scan_root` Hidden Modes & TD2 Holo Additions**: Unlocked `mode 0.01` 3D enemy ground lock rings (`pulse_3d_rings`) and `mode -20` vertical holo beacons (`holo_pillars`) at 0 extra shader bytes; added stratagem holo pillar + dual caution rings + countdown, crosshair aim-point rangefinder (`rangefinder`), and pure Lua ground compass ring (`ground_compass`).

## Highlights (2.8.3)

- **Authorized 3D World-Space Holographic Scan Wave (`M3.scan3d`)**: Integrates the original `content/HolographicHUD/material/scan_root` shader (`0x1a546173117e32ad`, ~380 KB compressed) via pure Lua 5.1 and native Stingray `ProceduralMesh` / `RenderBuffer` APIs (zero FFI, zero `bundles.nxa`, zero exe offsets), tinted to TD2 tactical amber-orange (`#E86C2A`). Direct authorization granted on 2026-12-24 by **Ahkmenrah** (**HolographicHUD**, Bilibili); see `licenses/HolographicHUD-scan-shader-AUTH.txt`. Toggle via `3D Holo Scan Wave` (`pulse_3d`, default `ON`); falls back silently to pure 2D dual-wave pulse if disabled or unavailable.

## Highlights (2.8.2)

- **Throw Arc Fix & Center-Anchored Hitmarkers**: Decoupled `Arc.detect_throw_kind` from empty `strikes = {}` tables (fixing the Lua `not {}` dead bug), added `animation_find_variable` + `animation_get_variable` dual compatibility, and locked hitmarkers strictly to the fixed screen aim center with refined minimalist TD2 strokes.
- **Fig.2 Pulse Lock & Enemy Weakpoint Bar**: Pure 2D dual-wave amber pulse scan (`15s` cooldown, manual trigger helper) with 4-corner tier-colored lock brackets, crisp 1px vertical stems, and overhead carets/distances (max 8); unsegmented solid enemy HP bars colored by tier (normal `#D0453E`, elite `#9B6BE8`, heavy `#E5B842`) plus a narrow 6-segment weakpoint bar directly above (hidden when no zone data exists); frosted etched crimson threat banner (`td2_body` + semi-transparent crimson tint).
- **Slender End-Capped Backpack Rail & World-Anchor Follow**: Minimalist continuous white rail with 1px vertical end-caps and feathered `td2_pack_sheen.png` sweep; Stingray bone world-anchor projection (`backpack`/`spine3`/`spine2`/`torso`) with damped follow/parallax and `HUD Follow Mode` setting (`World Anchor` / `Screen Elastic` / `Locked`).
- **One-Shot Unknown Stratagem Log**: Logs each unmapped stratagem icon once (`stratagem_unknown:`) so newly added stratagems (such as Shield Breaker) can be identified quickly in-game.

## Highlights (2.8.0)

- **P0 Performance & Robustness Guard**: Fixed-rect placeholders across the 15-segment player HP bar, 20-segment backpack rail, and enemy cards to avoid MDL3 ordered canvas rebuilds; quantized `same_pixels` early-exit for `canvas_waist`; `0.45s` Q-mark prewarm + instant withdraw; module-level `pcall` circuit breaker (`50ms` / `6ms x 3`, exponential backoff `2s -> 16s`); `1.2s` respawn settle guard; `0.5s` FOV cache; and `120 <-> 30 Hz` adaptive fx step decoupled from Hub data sampling.
- **5-Level TD2 Hitmarker & 4-Color Damage Column**:
  - `kill` (thick `#C33848` X + inner orange micro-ticks), `head` (`#DF433D` X), `weakspot` (4-petal tapered diamond yellow X `#E2BA54`, combo refresh to `0.36s`), `armor` (`#73AFAD`), and `hit` (`#B93C4C`), all with 1px dark backing outline and 4-way reticle flash.
  - Right-aligned vertical damage column (`layout = 'column'`, white / `#73AFAD` / `#E28A2B` / `#DF433D`, max 9 rows, `1.05s` life).
- **20-Segment All-Backpack Top Rail & Pulse Scan**:
  - Supports all valid `D.backpacks()` types (`deposit`, `shield`, `directional_shield`, `jump_pack`, `hover_pack`, `recharge`, `health`, `warp_pack`, `guard_dog`, `explosive`); strictly hides and reclaims `top_pad` when absent or `'other'`, with restrained `etch_sweep` shimmer (`alpha <= 160`).
  - Pure Lua dark-orange pulse wave (`alpha <= 36`), enemy markers (max 8), `#AB4C4B` `XX THREATS DETECTED` banner, and `5Hz -> 10Hz` 3s burst polling (`D.entities` + `D.marks`).
- **Strikes & Basic Non-Bounce Throw Arc Estimate**:
  - 4-point pinhole projection basis with Liang-Barsky HUD rectangle clipping so markers never cover the waist panel or subtitles.
  - `D.strikes()` barrage landing rings and Eagle flight paths, plus pure Lua 2D **basic non-bounce throw parabola estimate** (`#FBEBE1` dashed arc, `#E98231` landing ring, `05M` tag). *Note: basic non-bounce estimate for reference only.*
- **SHD Joint Tactical Channel (6 namespaces / 183 audio clips / 170 captions / 9 speakers)**:
  - Expanded in 2.8.0 with `sfx_kill_confirm`, `sfx_headshot`, `sfx_weakspot`, `sfx_pulse_scan`, `vx_scan`, and `vx_hostiles`.
  - *Notice*: Friendly-fire P0 voice alerts (`Cue.on_friendly_fire`) are temporarily disabled in 2.8.0 to eliminate false positives until upstream `kill_attributed` supplies `victim.peer`.
- **Language Switch (`HUD / Subtitle Language`)**: Toggle instantly between `English` (default in Public Edition), `Bilingual (EN+ZH)`, and `Chinese`.
- **Restrained TD2 Waist Panel**: 90-degree sharp etched frosted glass plates (`td2_body` 46%, `td2_slot` 51%, `td2_comms` 54%), 15-segment `5 | 5 | 5` rectangular 150 HP bar with 4.0s blue stim window, 3 nearest POI distances, grenade/stim tiles, and centered ready stratagem icons (`carryablebombsting` separated from `s123`).
- **Safe Latency Placement & SIL OFL 1.1 Typography**: Defaults to the lower mid-left safe slot; baked glyph sheets from **Rajdhani** (`licenses/OFL.txt`).

## Key Settings (ESC -> MDL Settings -> DIVIhud)

| Setting | Default | Notes |
|---|---|---|
| `HUD / Subtitle Language` | `English` | `English` / `Bilingual (EN+ZH)` / `Chinese` |
| `HUD Follow Mode` | `World Anchor` | `World Anchor` (bone projection) / `Screen Elastic` / `Locked` |
| `Pulse Scan & Threat Banner` | `ON` | Toggle dual-wave amber pulse, Fig.2 lock markers, and frosted crimson banner |
| `3D Holo Scan Wave` | `ON` | Use authorized HolographicHUD `scan_root` 3D world-space shader wave (auto-fallback to 2D) |
| `Pulse Opacity` | `1.0` | `0.0 - 1.0` multiplier for pulse layer opacity |
| `Throw Arc & Strikes (Est.)` | `ON` | Basic non-bounce throw arc estimate (reference only) + `D.strikes()` |
| `Voice Mode` | `TD2 ISAC` | `Off` / `SFX Only` / `TD2 ISAC` |
| `Voice Volume` / `SFX Volume` | `40` / `30` | `0` mutes the respective layer |
| `Joint Radio Channel` | `ON` | Controls `radio_ext` (releases namespace immediately when OFF) |
| `Idle & Banter Easter Eggs` | `ON` | Controls `easter` (releases namespace immediately when OFF) |
| `Easter Egg Frequency` | `Low` | Multiplies banter probability only (`Low` / `Medium` / `High`) |
| `Manny Radio` / `Manny Chatter` | `ON` / `Normal` | Controls `manny` namespace and reply rate |
| `Jammer 150m Alert` | `ON` | 150m enter / 165m exit hysteresis + 60m cognitive disruptor |
| `Comms Subtitles` | `ON` | Right-aligned comms box directly below waist panel |
| `Latency Position` | `Safe Default` | `Safe Default` / `Top Left` / `Mid Left` / `Off` |

## Credits & Attribution

- Original HUD concept and base framework credited to **`@肥仔Aigo_Channel`** (Bilibili).
- 3D world-space scan shader (`content/HolographicHUD/material/scan_root`) authored by [**@Ahkmenrah**](https://space.bilibili.com/473858473?spm_id_from=333.40164.0.0) (**HolographicHUD**, Bilibili) and used with explicit direct authorization granted on 2026-12-24; special thanks for the `scan_root` shader authorization and world-camera projection / API compatibility technical reference — see `licenses/HolographicHUD-scan-shader-AUTH.txt`.
- Stratagem vector icon artwork under `licenses/Pixel-Tactical-HUD.txt`.
- Baked display typeface: **Rajdhani** under the SIL Open Font License 1.1 (`licenses/OFL.txt`).
- Nearby POI unit catalog reference aligned with Objective Tracker 0.8.2 (see `POI_LIST.md`).

## License

- Original code, scripts, and documentation are licensed under **`MITNC-1.1` (MIT + No Capture License, `LicenseRef-MITNC-1.1`)** — updated from `MITNC-1.0` (see repository `LICENSE` / `licenses/MITNC-1.1.txt` for full terms, including exclusions, safe harbors, and notice requirements; pre-built `2.8.9` archives may still contain the archived `licenses/MITNC-1.0.txt` copy from the build step).
- All game text, voice lines, sound effects, icons, and textures referenced from *Tom Clancy's The Division 2* and *Helldivers 2* remain the property of **Ubisoft / Massive Entertainment** and **Arrowhead Game Studios / Sony Interactive Entertainment**.
