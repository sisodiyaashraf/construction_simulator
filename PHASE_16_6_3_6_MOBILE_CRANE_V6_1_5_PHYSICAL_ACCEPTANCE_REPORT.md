# PHASE 16.6.3.6 — MOBILE CRANE V6.1.5 PHYSICAL-DEVICE ACCEPTANCE REPORT

**Flutter Project:** `C:\Users\sk\Desktop\ashrafprojects\construction_simulator`  
**Asset Processor (READ-ONLY):** `C:\Users\sk\Desktop\construction_asset_processor`  
**Accepted Version:** Mobile Crane V6.1.5 (continuous wire rope over V6.1.4 45-asset modular rig)  
**Preserved Rollbacks:** `mobile_crane_v5` (`useV611Runtime = false`), `mobile_crane_v6_1_4` (`enableContinuousWireRope = false`), `mobile_crane_v6_1_3`, `mobile_crane_v6_1_2`, `mobile_crane_v6_1_1`  
**Date:** 2026-12-24  
**Acceptance Status:** **`PASS — PHYSICAL DEVICE ACCEPTED`**

---

## 1. FINAL READINESS AUDIT & AUTOMATED VERIFICATION

- **`flutter analyze`:** **0 errors, 0 new warnings** (only the 2 pre-existing `unused_local_variable 'gesture'` warnings in `test/stage15_2_digging_deformation_test.dart:460` and `test/stage15_3_soil_collection_test.dart:703`).
- **Dedicated Crane Suites:** **16/16 passed** (`phase16_6_3_5_continuous_wire_rope_test.dart`, `phase16_6_3_3_mobile_crane_v6_1_4_test.dart`, `phase16_6_3_3_1_boom_tip_vertical_rope_test.dart`, `phase16_6_2_mobile_crane_v6_1_1_test.dart`).
- **Full Sequential Suite (`flutter test -j 1`):** **333/333 passed** (`0` failed, `0` skipped).
- **Readiness Gate:** All 45 V6.1.4/V6.1.5 components, pivots, 5 wheels, distinct cabins, boom telescoping, hydraulics, outriggers, continuous wire rope, and hanger/hook connections verified prior to device installation.

---

## 2. DEVICE & BUILD INFORMATION

- **Device:** `RMX5110` (`OVYHIZRSDEHUFQRG`, product `RMX5110IN`, `RE6440L1`)
- **OS / API:** Android `16` / API `36`
- **Display:** Landscape `2392 × 1080` (Physical `1080x2392`), `480 dpi`
- **Build:** `flutter build apk --release` (`99.9s`, `build\app\outputs\flutter-apk\app-release.apk`, `265.1 MB`)
- **Installation:** `adb -s OVYHIZRSDEHUFQRG install -r` -> `Success`

---

## 3. PHYSICAL-DEVICE GAMEPLAY & VISUAL RESULTS

| Check | Result | Evidence Screenshot |
|---|---|---|
| **A. Vehicle Presentation** | **PASS** — Full crane in landscape, 5 circular tyres aligned, split upper cabin & driver cabin clear, zero clipping/missing assets. | `verification/phase16_6_3_6/01_launch.png` |
| **B. Boom & Hydraulics** | **PASS** — Retracted, 50% raised, and extended positions tested; luffing barrel & chrome rod remain connected at all angles. | `02_boom_retracted_outriggers.png`, `03_boom_50_pct.png`, `05_boom_extended_wire_rope_hanger.png` |
| **C. Wire-Rope & Hanger** | **PASS** — Single continuous steel wire rope from rear counterweight circular pulley -> along crane stick -> boom-tip circular pulleys -> yellow hanger (`Cable:40 -> Cable:111`); zero duplicate strands or flicker. | `04_boom_100_pct_hook_down.png`, `05_boom_extended_wire_rope_hanger.png` |
| **D. Outriggers & Driving** | **PASS** — Forward drive, `BRAKE`, `STAB OFF -> STAB ON` deploy, and retract all verified; controls do not overlap crane. | `02_boom_retracted_outriggers.png`, `06_level8_progression.png` |
| **E. Campaign & Rewards** | **PASS** — Level 8 entered with all 6 objectives; `8/8 COMPLETED`, `COINS 4000` preserved without duplicate reward; Level 7 and Levels 1–6 remain intact. | `01_launch.png`, `06_level8_progression.png` |

---

## 4. PERFORMANCE & STABILITY (`RMX5110`)

- **Frame Timing (`dumpsys gfxinfo`):** 50th percentile `11 ms` (~90 FPS capability / 60 FPS locked), GPU 50th percentile `3 ms`, 90th GPU `7 ms`, 0 missed vsyncs.
- **Memory (`dumpsys meminfo`):** `TOTAL PSS: 204,346 KB` (~199.6 MB), `GL mtrack: 129,064 KB`, `Native Heap: 9,724 KB`, `Dalvik Heap: 1,636 KB`.
- **Stability (`logcat -d -s flutter AndroidRuntime:E`):** Zero Flutter errors, zero crashes, zero ANRs.

---

## 5. FINAL ACCEPTANCE DECISION

**`PASS — PHYSICAL DEVICE ACCEPTED`**
