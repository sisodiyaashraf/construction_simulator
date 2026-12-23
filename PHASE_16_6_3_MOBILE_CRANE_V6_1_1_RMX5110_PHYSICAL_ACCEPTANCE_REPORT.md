# PHASE 16.6.3 — MOBILE CRANE V6.1.1 CONTROLLED RMX5110 PHYSICAL ACCEPTANCE REPORT

**Project:** `C:\Users\sk\Desktop\ashrafprojects\construction_simulator`  
**Asset Processor:** `C:\Users\sk\Desktop\construction_asset_processor` (strict read-only; untouched)  
**Flutter / Dart / Flame:** Flutter 3.38.5 / Dart 3.10.4 / Flame 1.35.1  
**Test Date:** 2026-12-22  
**Final Decision:** **`PASS`** (Mobile Crane V6.1.1 is physically accepted on `RMX5110`, replacing V5 as the active runtime while V5 remains intact as rollback baseline).

---

## 1. PRE-DEVICE CHECK & DEVICE / BUILD INFORMATION

- **Pre-Device Gate:** Confirmed `MobileCraneComponent.useV611Runtime == true`, all 45 V6.1.1 assets registered & on-demand loaded for Level 8, V5 rollback preserved, `flutter analyze` = 0 errors / 0 new warnings, and `flutter test -j 1` = `318 / 318` passed.
- **Target Device (`RMX5110`, ADB serial `OVYHIZRSDEHUFQRG`):**
  - Android: `16` (API `36`)
  - Physical Size: `1080x2392`, Landscape Viewport: `2392x1080`, Density: `480` DPI
- **Build & Install:**
  - Command: `flutter build apk --profile` (`133.7 s`)
  - Output: `build\app\outputs\flutter-apk\app-profile.apk` (`287,947,098` bytes / `274.6 MB`)
  - Install: `adb -s OVYHIZRSDEHUFQRG install -r build\app\outputs\flutter-apk\app-profile.apk` → `Performing Streamed Install` → `Success`
  - Cold-Start Launch (`am start -W`): `LaunchState: COLD`, `TotalTime: 3196 ms`, `WaitTime: 3227 ms`

---

## 2. COMPLETE CRANE VISUAL INSPECTION (`01_v6_1_1_initial_crane.png`)

Inspected the assembled V6.1.1 crane directly in Level 8 on `RMX5110`:
- **Five circular 10-lug tyres:** Visible, circular, and aligned cleanly on the ground surface.
- **Distinct cabins & translucent glass:** Front driver cabin (`v6_1_1_driver_cabin`) is distinct from the upper operator cabin (`v6_1_1_upper_cab_frame` + `v6_1_1_upper_cab_glass`); translucent blue-tinted upper cab glass shows interior seat/armrest/steering wheel and **zero static hydraulic photograph**.
- **No yellow/orange horizontal side hydraulic:** Outrigger pocket is cleanly sealed; charcoal-steel structural outrigger beam is stowed cleanly inside its pocket.
- **Counterweight, boom & pulleys:** 3-tier counterweight aligned under rear turret; rear rope-guide pulley & bracket, telescopic boom sections, boom-tip pulley, boom-lower pulley, hook block, and lifting hook all crisp with zero missing, floating, cracked, or clipped sprites.

---

## 3. MECHANICAL TESTING RESULTS ON RMX5110

| System | Device Actions | Observed Result | Evidence |
|---|---|---|---|
| **Carrier** | `FWD` (`1500 ms`), `REV` (`800 ms`), `BRAKE` | **PASS** — Smooth translation, 5-wheel rotation & ground alignment, immediate stop on `BRAKE`. | `02_mech_fwd.png` |
| **Upper Platform** | `ROT R` (`1000 ms`), `ROT L` (`1000 ms`) | **PASS** — Upper superstructure/cab/counterweight/boom slew smoothly while carrier & 5 wheels stay stationary. | `04_mech_slew.png` |
| **Boom** | `BM DN` to `9.5°`, `BM UP` to `50.0°` | **PASS** — Smooth articulation across `9.5°..50.0°` with zero clipping or popping. | `05_mech_boom_min_9_5.png`, `06_mech_boom_max_50.png` |
| **Hydraulics** | Continuous `BM DN` / `BM UP` (`9.5°..50°`) | **PASS** — Luffing cylinder barrel & chrome piston rod stay connected pin-to-pin and move smoothly behind translucent cab glass with zero static ghost. | `05_mech_boom_min_9_5.png`, `06_mech_boom_max_50.png` |
| **Telescope** | `EXT` (`1800 ms`), `RET` | **PASS** — Nested telescopic sections extend smoothly with preserved overlap, zero gaps, and accurate cable routing. | `07_mech_ext_hook.png` |
| **Pulley & Hook** | `HOOK DN` (`1500 ms` / `2500 ms`), `HOOK UP` (`2000 ms`) | **PASS** — Boom-tip, lower, and rear rope-guide pulleys rotate; cable extends (`40` → `108` → `160`) and retracts (`160` → `70`) cleanly. | `07_mech_ext_hook.png`, `10_l8_obj4_attach.png`, `11_l8_obj5_transport.png` |
| **Outriggers** | `STAB OFF` → `STAB ON` → `STAB OFF` | **PASS** — Charcoal-steel rear beam slides out (`-52 px`), vertical chrome pistons + footpads drop to ground (`Outrig: ON`), mid-front housing remains fixed, zero yellow/orange side hydraulic. | `08_mech_outriggers_deployed.png`, `09_l8_obj1_3.png` |

---

## 4. LEVEL 8 MISSION & REWARD ACCEPTANCE

Completed all 6 objectives in original order in Operator Mode (initial `COINS: 0`):
1. `m8_obj_1_position_site` (`1/1 pcs ✓`) — Drove into lifting site (`09_l8_obj1_3.png`)
2. `m8_obj_2_deploy_outriggers` (`1/1 pcs ✓`) — Deployed outriggers (`09_l8_obj1_3.png`)
3. `m8_obj_3_slew_lower_hook` (`1/1 pcs ✓`) — Slewed/lowered hook within reach (`09_l8_obj1_3.png`)
4. `m8_obj_4_attach_load` (`1/1 pcs ✓`) — Attached `steel_beam_01` (`10_l8_obj4_attach.png`)
5. `m8_obj_5_transport_beam` (`1/1 pcs ✓`) — Lifted beam (`Cable: 70`), retracted outriggers, transported to Erection Zone (`11_l8_obj5_transport.png`)
6. `m8_obj_6_place_erection` (`1/1 pcs ✓`) — Lowered & released beam (`12_l8_obj6_completed.png`)

- **Completion & Reward:** `MISSION COMPLETED (6 / 6)`, `REWARD +4000 COINS (TOTAL 4000)`, `COMPLETED (8/8)`, and `14_l8_claimed_and_l7_card.png` confirms `8 / 8 COMPLETED`, `4000 COINS` credited once, and Level 8 `CLAIMED`.

---

## 5. PERFORMANCE, MEMORY, THERMAL & LOGCAT (VS V5 BASELINE)

| Metric | V5 Debug Baseline (Phase 16.5.2) | V6.1.1 Profile (Phase 16.6.3) |
|---|---|---|
| Live HUD FPS (Level 8) | `52.7 – 52.8 FPS` | **`60.3 FPS`** (`13_v6_1_1_perf_hud.png`) |
| Active Texture RAM (HUD) | `~138.5 MB` | **`~150.0 MB`** |
| Android `TOTAL PSS` | `483,636 KB` | **`396,922 KB`** (`~387.6 MB`) |
| Android `TOTAL RSS` / `SWAP PSS` | `452,968 KB` / `97,400 KB` | **`404,964 KB`** / **`61,055 KB`** |
| Battery / Thermal (`dumpsys battery`) | — | `level: 100%`, `temperature: 312` (`31.2 °C`) |
| Crashes / ANRs / Logcat Errors | `0` | **`0`** (`flutter:E`, `flutter:W`, `AndroidRuntime:E` all empty) |

---

## 6. LEVEL 7 REGRESSION TEST (`15_level7_heavy_haul.png`)

- Replayed `07 LEVEL 7 — HEAVY HAUL` from the campaign overlay (`14_l8_claimed_and_l7_card.png` → `15_level7_heavy_haul.png`).
- Verified `HEAVY HAUL` vehicle mounted exclusively (`Pos:(149,120)`, `FPS: 60.3`), `Ramp: UP | Cargo: EMPTY`, `RAMP DN`/`RAMP UP`/`LOAD EQ`/`SECURE`/`UNLOAD` interlock controls intact, `COINS 4000` preserved, and zero missing assets or loading delays.
- V5 rollback (`MobileCraneComponent.useV611Runtime = false`) remains intact.

---

## 7. SCREENSHOTS (`verification\phase16_6_3\`)

- `01_v6_1_1_initial_crane.png` — Complete V6.1.1 crane in Level 8
- `02_mech_fwd.png`, `04_mech_slew.png` — Carrier drive & upper slewing
- `05_mech_boom_min_9_5.png`, `06_mech_boom_max_50.png` — Hydraulics behind translucent cab glass at `9.5°` & `50.0°`
- `07_mech_ext_hook.png` — Telescopic extension & winch hook lowering
- `08_mech_outriggers_deployed.png` — Charcoal-steel rear beam & vertical chrome outriggers deployed
- `09_l8_obj1_3.png`, `10_l8_obj4_attach.png`, `11_l8_obj5_transport.png`, `12_l8_obj6_completed.png` — All 6 Level 8 objectives & `+4000 COINS` completion
- `13_v6_1_1_perf_hud.png` — `60.3 FPS` & `~150.0 MB` Active Texture RAM
- `14_l8_claimed_and_l7_card.png` — `8 / 8 COMPLETED`, `4000 COINS`, `CLAIMED`
- `15_level7_heavy_haul.png` — Level 7 Heavy Haul + Lowboy replay regression (`60.3 FPS`)

---

## 8. REMAINING DEFECTS & FINAL DECISION

- **Remaining Defects:** None.
- **Final Physical-Device Acceptance Decision:** **`PASS`**
