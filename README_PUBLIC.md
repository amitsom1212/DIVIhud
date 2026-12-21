# DIVIhud 2.7.1 (Public Edition)

Tactical HUD overlay for **Helldivers 2**, built around a clean, sharp-cornered *The Division 2* visual language with frosted etched glass panels, a 15-segment `5 | 5 | 5` health bar, dynamic stratagem ready pulses, enemy armor bars, hitmarkers, and a 6-namespace SHD tactical voice channel.

This Public Edition defaults to **pure English** across all HUD readouts, popups, subtitles, and MDL Settings, ships baked glyph sheets from the open-source **Rajdhani** typeface (SIL Open Font License 1.1), and lets you switch freely between **English / Bilingual (EN+ZH) / Chinese** in-game.

## Requirements

- **MDL3.6 `3.6.0-dev.1`** (remove/disable legacy MDL3 3.0 before installing)
- **HD2 Data Hub `0.7.5`**
- Pure Lua 5.1 runtime (no LuaJIT / `ffi` / `bit`); EAC-compatible MDL3 addon packaging
- Enable only one HUD overlay mod at a time

## Highlights

- **Language Switch (`HUD / Subtitle Language`)**: Toggle instantly between `English` (default in Public Edition), `Bilingual (EN+ZH)`, and `Chinese`. In English mode, comms subtitles, speaker tags (`ISAC`, `MANNY`, `KELSO`, `DISPATCH`, `PILOT`, `QUARTER`, `RHODES`, `KEENER`, `NPC`), warning badges, POI discovery cards, weapon mode cards, and enemy health bars display pure English with compact auto-wrapped subtitle framing.
- **SHD Joint Tactical Channel (6 namespaces / 177 audio clips / 8 voices)**:
  - `sfx` (9 transient comms/glitch/jammer-off cues)
  - `vo` (55 core ISAC & base radio clips)
  - `manny` (15 Manny Ortega tactical radio lines)
  - `vo_ext` (32 extended ISAC lines: proximity jam, ICBM, SAM, hazards, weak points, teamkill/rogue alerts)
  - `radio_ext` (34 joint radio lines: Manny, Kelso, Dispatch, Pilot)
  - `easter` (32 tiered idle & banter lines: Quartermaster, Rhodes, Keener, Kelso, Manny, Dispatch, NPC)
  - Without-replacement **Shuffle Bag** selection with cross-cycle duplicate guard, 4-level priority preemption (P0/P1 immediately interrupt idle banter), friendly-fire P0 preemption, `60s / 120s` tiered idle ladder, and Kelso/Keener fish-tacos continuity.
- **Restrained TD2 Waist Panel**:
  - 90-degree sharp etched frosted glass plates (`td2_body` 46%, `td2_slot` 51%, `td2_comms` 54%)
  - 3-layer top bar stack (auto-hiding backpack rail, 15-segment `5 | 5 | 5` rectangular 150 HP bar with 4.0s blue stim window and white damage trail, stamina/heat hairline)
  - 3 nearest POI distances with 0.35s throttle & 8m hysteresis, 2 nearest POI icons, grenade/stim tiles, and big centered ready stratagem icons with concurrent `slot.join` flash
- **Safe Latency Placement**: Defaults to the lower mid-left safe slot to avoid overlapping Objective Tracker rows, configurable via `Latency Position` (`Safe Default` / `Top Left` / `Mid Left` / `Off`).
- **SIL OFL 1.1 Typography**: Baked crisp glyph sheets from **Rajdhani** (`licenses/OFL.txt`).

## Key Settings (ESC -> MDL Settings -> DIVIhud)

| Setting | Default | Notes |
|---|---|---|
| `HUD / Subtitle Language` | `English` | `English` / `Bilingual (EN+ZH)` / `Chinese` |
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
- Stratagem vector icon artwork under `licenses/Pixel-Tactical-HUD.txt`.
- Baked display typeface: **Rajdhani** under the SIL Open Font License 1.1 (`licenses/OFL.txt`).
- Nearby POI unit catalog reference aligned with Objective Tracker 0.8.2 (see `POI_LIST.md`).

## License

- Original code, scripts, and documentation are licensed under **`MITNC-1.0` (MIT + NO CLAUDE)** — see `licenses/MITNC-1.0.txt`. This is **not** a non-commercial license: everyone except Anthropic, PBC and Claude-related pipelines/products may freely use, modify, redistribute, and commercially exploit the original code under MIT-style terms.
- All game text, voice lines, sound effects, icons, and textures referenced from *Tom Clancy's The Division 2* and *Helldivers 2* remain the property of **Ubisoft / Massive Entertainment** and **Arrowhead Game Studios / Sony Interactive Entertainment**.
