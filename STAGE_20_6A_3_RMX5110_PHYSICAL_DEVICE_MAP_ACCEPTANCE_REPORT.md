# STAGE 20.6A.3 — RMX5110 PHYSICAL DEVICE MAP & VEHICLE ICON ACCEPTANCE REPORT

**Project:** `C:\Users\sk\Desktop\ashrafprojects\construction_simulator`  
**Target Device:** Realme RMX5110 (`OVYHIZRSDEHUFQRG`, product `RMX5110IN`), Android 16 / API 36, landscape `2392 × 1080` (`480 dpi`)  
**Installed Package:** `com.example.construction_simulator` (`versionName=0.1.0`, `versionCode=1`, `app-debug.apk`, `663.07 MB` / `695,280,223 bytes`) via in-place `adb install -r`  
**Verification Mode:** Verification-only (no production Dart code modified)  
**Overall Verdict:** **PASS** (all visual, real-time tracking, terrain, vehicle-switching, stability, and save-preservation checks passed on physical hardware)

---

## 1. Pre-Install Protection & Save Preservation

| Check | Result | Evidence |
|---|---|---|
| ADB device verification (`OVYHIZRSDEHUFQRG`, Android 16 / API 36) | **PASS** | `adb devices -l`, `ro.build.version.release=16`, `ro.build.version.sdk=36` |
| Recorded installed version prior to install | **PASS** | `versionCode=1`, `versionName=0.1.0`, `DEBUGGABLE` |
| Pre-install save backup created and verified readable | **PASS** | `verification/stage20_6a_3/save_backup/player_save_backup.tar` (`36,864 bytes`), `tar -tf` verified `campaign_state.json`, `mission_state.json`, `soil_state.json`, `world_state.json`, `settings.json`, `region_0.bin`, `region_3.bin`, `shared_prefs/*`, `files/*` |
| In-place install (`adb install -r`, no `uninstall` / `pm clear`) | **PASS** | `Performing Streamed Install: Success`; all 7 files in `app_flutter/terrain_archive/` preserved post-install and post-test |

---

## 2. Visual Verification (All 5 Miniature Side-View Markers on RMX5110)

| Vehicle | Side-View Orientation & Resemblance | Grounded on Terrain | Clean Alpha / No Halos or Clipping | Result | Screenshots |
|---|---|---|---|---|---|
| **Excavator** | **PASS** | **PASS** | **PASS** | **PASS** | `04_excavator_initial.png` |
| **Dump Truck** | **PASS** | **PASS** | **PASS** | **PASS** | `07_dump_truck_initial.png` |
| **Telehandler** | **PASS** | **PASS** | **PASS** | **PASS** | `10_telehandler_initial.png` |
| **Heavy Haul / Lowboy** | **PASS** | **PASS** | **PASS** | **PASS** | `13_heavy_haul_initial.png` |
| **Mobile Crane** | **PASS** | **PASS** | **PASS** | **PASS** | `01_excavator_initial.png` (saved Level 8 resume), `03b_mobile_crane_fwd.png` |

---

## 3. Real-Time Movement & Direction Verification

| Vehicle | Initial → Forward (`+X`) | Stop | Reverse (`-X`) & Left Flip | Boundary Clamping | Result | Screenshots |
|---|---|---|---|---|---|---|
| **Mobile Crane** | **PASS** (drove onto green zone) | **PASS** | **PASS** (drove left, flipped left) | **PASS** | **PASS** | `01_excavator_initial.png`, `03_excavator_rev.png`, `03b_mobile_crane_fwd.png` |
| **Excavator** | **PASS** (`X:0` → `X:248`) | **PASS** | **PASS** (`X:248` → `X:65`, flipped left) | **PASS** | **PASS** | `04_excavator_initial.png`, `05_excavator_fwd.png`, `06_excavator_rev.png` |
| **Dump Truck** | **PASS** | **PASS** | **PASS** (flipped left) | **PASS** | **PASS** | `07_dump_truck_initial.png`, `08_dump_truck_fwd.png`, `09_dump_truck_rev.png` |
| **Telehandler** | **PASS** | **PASS** | **PASS** (flipped left) | **PASS** | **PASS** | `10_telehandler_initial.png`, `11_telehandler_fwd.png`, `12_telehandler_rev.png` |
| **Heavy Haul / Lowboy** | **PASS** | **PASS** | **PASS** (flipped left) | **PASS** | **PASS** | `13_heavy_haul_initial.png`, `14_heavy_haul_fwd.png`, `15_heavy_haul_rev.png` |

---

## 4. Terrain, Map, Vehicle Switching & Stability Checks

| Check | Result | Notes & Evidence |
|---|---|---|
| Side-view terrain profile, soil/bedrock layers, excavation & disposal zones | **PASS** | Visible in all 5 vehicle captures; dug trench under Excavator tracks (`05_excavator_fwd.png`) visibly dips the Panel 02 terrain surface |
| Mini-map does not obstruct central working area | **PASS** | Docked cleanly in top-center bar (`Panel 02`) |
| Switching across all 5 active vehicles updates icon immediately with no stale markers | **PASS** | Mobile Crane → Excavator → Dump Truck → Telehandler → Heavy Haul |
| Cement Mixer & Backhoe Loader remain paused | **PASS** | Not introduced in campaign/gameplay |
| Panel 01 open/close, Pause/Resume, Return Home & Re-entry | **PASS** | Verified in `16_reenter_stability.png`; `logcat` showed 0 Flutter/disposed/fatal errors |
| Post-test save data integrity | **PASS** | All 7 `app_flutter/terrain_archive/` files intact (`campaign_state.json`, `mission_state.json`, `soil_state.json`, `world_state.json`, `settings.json`, `region_0.bin`, `region_3.bin`) |
| Long-duration soak test (e.g. 15–30 min continuous session) | **NOT TESTED** | Not executed in this short acceptance run |
