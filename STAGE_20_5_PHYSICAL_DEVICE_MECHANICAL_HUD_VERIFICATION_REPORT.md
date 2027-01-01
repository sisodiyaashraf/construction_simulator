# STAGE 20.5 — PHYSICAL DEVICE MECHANICAL HUD & FIVE-VEHICLE CONTROLLER VERIFICATION REPORT

**Project:** `C:\Users\sk\Desktop\ashrafprojects\construction_simulator`  
**Git Commit:** `b3c0d534f4bf37ba78f3f8f6ceb5ebb9535033f9`  
**Verification Mode:** Verification-only (no production code modified)  
**Status:** PASS (with explicit untested/environment-restricted items noted below)

---

## 1. Device & Build Information

- **Device:** Realme RMX5110 (`OVYHIZRSDEHUFQRG`, product `RMX5110IN`)
- **Android Version / API:** Android 16 / API 36
- **Landscape Display:** `2392 × 1080` (`cur=2392x1080 app=2392x1080`), `480 dpi`
- **Package:** `com.example.construction_simulator` (`versionName=0.1.0`, `versionCode=1`, `DEBUGGABLE`)
- **APK Built & Installed In-Place:** `build\app\outputs\flutter-apk\app-debug.apk` (`663.07 MB` / `695,279,631 bytes`) via `adb install -r` (no app data cleared)

---

## 2. Save-Data Backup & Preservation Verification

- **Pre-Install Backup:** `verification/stage20_5/save_backup/player_save_backup.tar` (`35,840 bytes`), containing:
  - `app_flutter/terrain_archive/campaign_state.json`
  - `app_flutter/terrain_archive/mission_state.json`
  - `app_flutter/terrain_archive/region_0.bin`
  - `app_flutter/terrain_archive/settings.json`
  - `app_flutter/terrain_archive/soil_state.json`
  - `app_flutter/terrain_archive/world_state.json`
  - `shared_prefs/` (`admob.xml`, `com.example.construction_simulator_preferences.xml`, etc.)
  - `files/` (`profileInstalled`, `phenotype_storage_info/`)
- **Post-Install & Post-Test Check:** Verified `app_flutter/terrain_archive/` retained all existing files in-place after `adb install -r` and updated cleanly during gameplay (`campaign_state.json`, `mission_state.json`, `soil_state.json`, `world_state.json`, `settings.json`, `region_0.bin`, `region_3.bin`).

---

## 3. Visual Verification (All 4 Panels)

Inspected directly on `RMX5110` (`2392 × 1080` landscape):
- **Panel 01 (`PANEL 01 • MISSION RADAR`):** Chamfered dark-gunmetal frame with corner bolts, radial progress indicator + linear bar, `MISSIONS` / `INFO` / collapse chevron, ordered objectives, and wallet display. Both expanded (`03_briefing_lvl1.png`, `04_excavator_operated.png`) and collapsed (`05_excavator_collapsed.png`) states render cleanly without overlapping `MENU`, `PAUSE`, or Panel 02.
- **Panel 02 (2D Side-View Map):** Centered in the top bar with chamfered bolted frame, mission title/percentage, vehicle marker, excavation zone, and disposal zone.
- **Panel 03 (Physical Drive Console):** Bottom-left chamfered bolted frame (`TRACK 0 px/s | X:...`, `REV`, `FWD`, `BRAKE`, `OUT ON/UP`, `STAB ON/OFF`, `L/R`) with recessed LED buttons.
- **Panel 04 (Kinetic Machinery Console):** Bottom-right chamfered bolted frame with vehicle-specific recessed LED buttons (`DIG`, `DUMP`, `LOAD`, `BED UP/DN`, `BOOM UP/DN`, `EXTEND/RETRACT`, `FK UP/DN`, `RAMP DN/UP`, `ROT L/R`, `HOOK DN/UP`, `ATTACH`, etc.).
- **MENU & PAUSE:** Accessible at top-left (`06_pause_overlay.png`), never obstructed by Panel 01 or Panel 02.

---

## 4. Five-Vehicle Real-Touch Test Results

| Vehicle | Level Tested | Verified Touch Operations | Result | Evidence |
|---|---|---|---|---|
| **Excavator** | Level 6 (saved active session) | `FWD` (`X:1283` → `X:1447`), `BOOM DN`, `STICK OUT`, `BUCKET CRL`, `DIG` (bucket `0%` → `10%`), Panel 01 collapse, `PAUSE` | **PASS** | `03_briefing_lvl1.png`, `04_excavator_operated.png`, `05_excavator_collapsed.png`, `06_pause_overlay.png` |
| **Dump Truck** | Level 4 | `FWD` drive, `BRAKE` stop, `BED UP` bed elevation | **PASS** | `07_dump_truck_hud.png`, `08_dump_truck_active.png` |
| **Telehandler** | Level 5 | `FWD` drive, `BOOM UP`, `EXTEND`, `FK UP` tilt, `OUT ON` outriggers | **PASS** | `09_telehandler_hud.png`, `10_telehandler_operated.png` |
| **Heavy Haul / Lowboy** | Level 7 | `FWD` tractor drive (scene shifted), `RAMP DN` ramp lowering | **PASS** | `11_heavy_haul_hud.png`, `12_heavy_haul_operated.png` |
| **Mobile Crane** | Level 8 | `FWD` carrier drive, `STAB OFF` → `STAB ON`, `BM UP`, `EXT`, `HOOK DN` | **PASS** | `13_mobile_crane_hud.png`, `14_mobile_crane_operated.png` |

No stuck movement or stuck machinery inputs were observed after releasing any `input swipe` hold or toggling `PAUSE`.

---

## 5. Touch Usability, Performance & Memory Observations

- **Touch Usability:**
  - Two-thumb separation between Panel 03 (bottom-left) and Panel 04 (bottom-right) leaves the central vehicle and worksite clear on `2392 × 1080` landscape.
  - Labels (`REV`, `FWD`, `BRAKE`, `DIG`, `DUMP`, `BED UP`, `BOOM UP`, `EXT`, `HOOK DN`, etc.) are legible and crisp.
  - Panel 01's collapsed state (`05_excavator_collapsed.png`) keeps the upper-left quadrant compact during active operation.
- **Memory (`dumpsys meminfo com.example.construction_simulator`):**
  - Initial Home screen: `TOTAL PSS: 273,704 KB` (`Native Heap: 31,876 KB`, `Dalvik Heap: 4,640 KB`, `Graphics: 43,960 KB`).
  - Active Mobile Crane gameplay (after cycling through Excavator, Dump Truck, Telehandler, Heavy Haul, and Mobile Crane): `TOTAL PSS: 1,084,631 KB` (`Native Heap: 12,520 KB`, `Dalvik Heap: 1,156 KB`, `Graphics: 814,112 KB`). Note: this was a `debug` APK with all 5 heavy vehicle asset sets loaded across the session.
- **Graphics (`dumpsys gfxinfo com.example.construction_simulator`):**
  - Reported `90th/95th/99th gpu percentile: 6ms` (Flutter renders on its own Vulkan/Skia surface; Android View `Total frames rendered: 2`, `Janky frames: 1 (50.00%)` reflects only the host Android View wrapper).

---

## 6. Evidence & Untested Areas

- **Device Screenshots (`verification/stage20_5/screenshots/`):**
  - `01_home.png`, `02_campaign.png`, `03_briefing_lvl1.png`, `04_excavator_operated.png`, `05_excavator_collapsed.png`, `06_pause_overlay.png`, `07_dump_truck_hud.png`, `08_dump_truck_active.png`, `08b_missions_picker.png`, `08c_missions_picker_5_8.png`, `09_telehandler_hud.png`, `10_telehandler_operated.png`, `11_heavy_haul_hud.png`, `12_heavy_haul_operated.png`, `13_mobile_crane_hud.png`, `14_mobile_crane_operated.png`.
- **Screen Recording (Blocked by Device Shell Permissions):**
  - `adb shell screenrecord` failed with `Unable to open '/sdcard/stage20_5_demo.mp4': Permission denied` and `Unable to open '/data/local/tmp/stage20_5_demo.mp4': Permission denied` on Android 16 / RMX5110. No MP4 recording could be captured via ADB shell.
- **Explicitly Untested on Physical Hardware:**
  - Simultaneous multi-finger physical touch (e.g., holding Panel 03 `FWD` and Panel 04 `DIG` at the exact same millisecond) and physical pointer-cancel gestures (ADB `input swipe` injects single-pointer sequential touch events; multi-touch & pointer-cancel remain verified in automated widget tests `stage20_4_reference_gameplay_hud_test.dart`).
  - Returning to menu mid-hold on physical hardware.
