# PHASE 16.5.2 — MOBILE CRANE V5 RMX5110 PHYSICAL-DEVICE ACCEPTANCE REPORT

**Project:** `C:\Users\sk\Desktop\ashrafprojects\construction_simulator`  
**Asset Processor:** `C:\Users\sk\Desktop\construction_asset_processor` (read-only; untouched)  
**Flutter / Dart / Flame:** Flutter 3.38.5 / Dart 3.10.4 / Flame 1.35.1  
**Test Date:** 2026-12-21  
**Final Status:** **`PHYSICAL ACCEPTANCE — PASS`**

---

## 1. DEVICE VERIFICATION

Verified via `flutter devices` and `adb -s OVYHIZRSDEHUFQRG`:

| Property | Measured Value |
|---|---|
| Device Model (`ro.product.model`) | `RMX5110` |
| ADB Serial | `OVYHIZRSDEHUFQRG` |
| Android Version (`ro.build.version.release`) | `16` |
| API Level (`ro.build.version.sdk`) | `36` |
| Physical Size (`wm size`) | `1080x2392` |
| Landscape Viewport (`dumpsys window displays`) | `cur=2392x1080 app=2392x1080` |
| Physical Density (`wm density`) | `480` DPI |

---

## 2. BUILD AND INSTALLATION RESULT

- **Build command:** `flutter build apk --debug`
  - **Result:** Succeeded in `65.8s` (`build\app\outputs\flutter-apk\app-debug.apk`, `485,126,570` bytes).
- **Install command:** `adb -s OVYHIZRSDEHUFQRG uninstall com.example.construction_simulator` followed by `adb -s OVYHIZRSDEHUFQRG install build\app\outputs\flutter-apk\app-debug.apk`
  - **Result:** `Performing Streamed Install` → `Success`.
- **Level 8 Selection & Asset Load:**
  - Seeded checksum-verified `app_flutter/terrain_archive/campaign_state.json` (`cda9db18` → `3f91bcfd`) with Levels 1–7 completed and Level 8 unlocked (`0` coins initial balance) so Level 8 could be selected cleanly in Operator Mode.
  - Selected Level 8 (`06_level8_card.png`), verified briefing (`07_level8_briefing.png`: 6 sequential tasks, Work Area `X 1500..4600`, `ERECTED STRUCTURE ZONE`, `4000 COINS`), and confirmed all 38 V5 assets loaded on demand with zero `flutter:E` / `flutter:W` logcat errors.

---

## 3. INITIAL VISUAL INSPECTION (`08_initial_crane.png`)

Inspected the assembled Mobile Crane V5 directly on the `RMX5110` landscape viewport (`2392x1080`):
- **All 5 wheels:** Visible, circular, and seated cleanly on the green ground surface line.
- **Carrier chassis & cabins:** Complete carrier chassis, engine hood, mudguards, accessories, front driver cabin, and upper operator cabin aligned cleanly.
- **Counterweight & rotating upper structure:** Seated cleanly on the slewing ring.
- **Boom & hydraulics:** Boom base and telescopic boom sections nested cleanly with zero gaps; luffing hydraulic cylinder barrel, piston rod, and clevis connected cleanly.
- **Winch, wire rope & hook:** Rear winch drum, dual wire rope lines, boom head pulleys, hook block, and lifting hook visible and connected.
- **Outriggers:** All four outrigger assemblies stowed cleanly on the carrier.
- **Artifacts / Clipping check:** Zero floating components, zero missing sprites, zero white backgrounds or extraction artifacts, zero viewport clipping, and touch controls cleanly positioned along the bottom corners without obscuring the crane.

---

## 4. MECHANICAL SYSTEM RESULTS

Tested sequentially via live touch input on `RMX5110`:

| System | Test Actions | Visual / Runtime Result | Evidence |
|---|---|---|---|
| **A. Carrier movement** | `FWD` (`1800 ms`), `REV` (`800 ms`), `BRAKE` tap | **PASS** — Carrier translates smoothly, all 5 wheels rotate and stay aligned with chassis and ground, `BRAKE` halts motion cleanly. | `09_mech_fwd.png`, `10_mech_rev_brake.png` |
| **B. Upper structure rotation** | `ROT R` (`1000 ms`), `ROT L` (`1000 ms`) | **PASS** — Upper superstructure, cab, counterweight, boom, and hook rotate together while carrier chassis and 5 wheels remain stationary. | `11_mech_slew.png` |
| **C. Boom articulation** | `BM UP` (`1200 ms`), `BM DN` (`1000 ms`) | **PASS** — Boom pivots cleanly at superstructure mount; hydraulic barrel, stage, piston rod, and clevis stay connected throughout pitch travel. | `12_mech_boom_up.png` |
| **D. Telescopic boom** | `EXT` (`1500 ms`), `RET` | **PASS** — Telescopic sections extend and retract along boom axis with overlap preserved and zero gaps or detached sections. | `13_mech_boom_ext.png` |
| **E. Winch and hook** | `HOOK DN` (`1500 ms` / `2500 ms`), `HOOK UP` (`2000 ms`) | **PASS** — Cable extends (`40` → `107` → `160`) and retracts (`160` → `70`), following pulley route with hook block and lifting hook attached. | `14_mech_hook_dn.png`, `19_l8_obj4_attach.png`, `20_l8_obj5_transport.png` |
| **F. Outriggers** | `STAB OFF` → `STAB ON` → `STAB OFF` | **PASS** — Beams extend, legs lower, footpads seat cleanly on the ground surface (`Outrig: ON`), and retract cleanly (`Outrig: OFF`). | `15_mech_outriggers.png`, `18_l8_obj2_outriggers.png` |

---

## 5. SIX INDIVIDUAL MISSION OBJECTIVE RESULTS

Completed all six Level 8 objectives strictly in order in Operator Mode:

| Objective ID | Title | Result | Evidence |
|---|---|---|---|
| `m8_obj_1_position_site` | 1. Position Crane at Lifting Site | **PASS (`1/1 pcs`)** — Unlocked Objective 2 only after driving crane into `X = 1400..2100`; earlier outrigger toggle did not bypass it. | `17_l8_obj1_arrived.png` |
| `m8_obj_2_deploy_outriggers` | 2. Deploy Outrigger Stabilizers | **PASS (`1/1 pcs`)** — Completed upon deploying outriggers (`Outrig: ON`) inside lifting site. | `18_l8_obj2_outriggers.png` |
| `m8_obj_3_slew_lower_hook` | 3. Slew Superstructure & Lower Hook | **PASS (`1/1 pcs`)** — Completed with boom extended/slewed and hook lowered (`Cable: 107`) within reach of `steel_beam_01`. | `18_l8_obj2_outriggers.png` |
| `m8_obj_4_attach_load` | 4. Attach Heavy Beam Load | **PASS (`1/1 pcs`)** — `ATTACH` latched `steel_beam_01` onto the lifting hook (`Load:steel_beam...`), switching button to `RELEASE`. | `19_l8_obj4_attach.png` |
| `m8_obj_5_transport_beam` | 5. Lift & Transport Steel Beam | **PASS (`1/1 pcs`)** — Lifted beam (`Cable: 70`), retracted outriggers (`Outrig: OFF`), and drove to `ERECTED STRUCTURE ZONE` (`X = 3800..5000`). | `20_l8_obj5_transport.png` |
| `m8_obj_6_place_erection` | 6. Place Beam in Erection Slot | **PASS (`1/1 pcs`)** — Lowered hook and tapped `RELEASE`, completing `6 / 6` (`100%`) and triggering `MISSION COMPLETED`. | `21_l8_obj6_completed.png` |

---

## 6. MISSION REWARD AND PROGRESSION VERIFICATION

- `MISSION COMPLETED` modal displayed `Objectives Completed 6 / 6` and `REWARD +4000 COINS (TOTAL 4000)` (`21_l8_obj6_completed.png`).
- Top-left HUD updated to `100%`, `COMPLETED (8/8)`, and `COINS 4000` (`22_perf_hud.png`).
- Campaign selection screen (`23_l8_claimed_wallet.png`) confirmed `8 / 8 COMPLETED`, `4000 COINS` (credited exactly once), and Level 8 card marked `COMPLETED` / `CLAIMED` with `REPLAY`.

---

## 7. FPS AND PERFORMANCE OBSERVATIONS

Measured directly on `RMX5110` during Level 8 gameplay (`22_perf_hud.png`, `23_l8_claimed_wallet.png`, `dumpsys meminfo`):
- **Observed Live HUD FPS:** `52.7 – 52.8 FPS` in Level 8 Mobile Crane V5 (`56.5 FPS` on Level 5 / Level 1).
- **Active Texture RAM (HUD):** `~138.5 MB`.
- **Android Process Memory (`dumpsys meminfo`):** `TOTAL PSS: 483,636 KB` (`~472.3 MB`), `TOTAL RSS: 452,968 KB`, `TOTAL SWAP PSS: 97,400 KB`.
- **Stability & Responsiveness:** Zero crashes, zero ANRs, zero noticeable loading stalls on Level 8 selection, and immediate response on press/hold/release for all touch controls across the `2392x1080` landscape layout.

---

## 8. SCREENSHOTS AND EVIDENCE PATHS

All screenshots captured directly from `RMX5110` (`OVYHIZRSDEHUFQRG`) via `adb screencap` in `verification\phase16_5_2\`:
- `01_app_launch.png` — Initial app launch on RMX5110
- `02_missions_list.png` — Fresh campaign mission list (`0/8`)
- `03_dev_mode.png` — Debug HUD check
- `05_level8_unlocked.png` — Seeded `7/8` campaign state loaded
- `06_level8_card.png` — Level 8 card `UNLOCKED (+4000 COINS)`
- `07_level8_briefing.png` — Level 8 briefing modal
- `08_initial_crane.png` — Initial Mobile Crane V5 assembly
- `09_mech_fwd.png`, `10_mech_rev_brake.png` — Carrier `FWD`, `REV`, `BRAKE`
- `11_mech_slew.png` — Upper structure slewing
- `12_mech_boom_up.png` — Boom raise & hydraulic connection
- `13_mech_boom_ext.png` — Telescopic boom extension
- `14_mech_hook_dn.png` — Winch hook lowering
- `15_mech_outriggers.png` — Outriggers deployed
- `16_l8_obj1_drive.png`, `17_l8_obj1_arrived.png` — Objective 1 completion
- `18_l8_obj2_outriggers.png` — Objectives 2 & 3 completion
- `19_l8_obj4_attach.png` — Objective 4 (`steel_beam_01` attached)
- `20_l8_obj5_transport.png` — Objective 5 (lifted & transported)
- `21_l8_obj6_completed.png` — Objective 6 & `MISSION COMPLETED (+4000 COINS)`
- `22_perf_hud.png` — Live FPS (`52.8`) and texture RAM (`~138.5 MB`)
- `23_l8_claimed_wallet.png` — `8 / 8 COMPLETED`, `4000 COINS`, `CLAIMED`
- `24_level5_regression.png` — Level 5 Telehandler replay regression check (`56.5 FPS`)

---

## 9. RUNTIME ERRORS, DEFECTS & CORRECTIVE CHANGES

- **Logcat Errors (`flutter:E`, `flutter:W`, `AndroidRuntime:E`):** None observed across Level 8 launch, mechanical testing, full 6-objective mission completion, and Level 5 replay regression check.
- **Defects Found:** None.
- **Corrective Code Changes Made:** None required.

---

## 10. FINAL PHYSICAL-DEVICE ACCEPTANCE DECISION

**`PHYSICAL ACCEPTANCE — PASS`**
