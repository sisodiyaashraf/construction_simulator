# STAGE 18.7.3.1 — CONTROLLED PHYSICAL-DEVICE MONETIZATION VALIDATION REPORT

**Project:** `C:\Users\sk\Desktop\ashrafprojects\construction_simulator`  
**Target Physical Device:** Realme RMX5110 (`OVYHIZRSDEHUFQRG`, product `RMX5110IN`)  
**OS / API:** Android 16 (API 36)  
**Display:** Physical `1080×2392` (`480 dpi`), verified landscape `2392×1080` (`cur=2392x1080 app=2392x1080`)  
**Validation Scope:** Controlled physical-device debug validation (no unrelated code or asset changes).

---

## 1. Build & Test-Ad Configuration

- **Build command:** `flutter build apk --debug --no-pub`
- **APK size:** `657,337,428` bytes (`build\app\outputs\flutter-apk\app-debug.apk`)
- **Install result:** `adb -s OVYHIZRSDEHUFQRG install -r` → `Performing Streamed Install` → `Success`
- **Test AdMob IDs active in debug build:**
  - Android App ID (`build.gradle.kts` `debug` placeholder & `AdConfig.test()`): `ca-app-pub-3940256099942544~3347511713`
  - Rewarded Test Unit ID: `ca-app-pub-3940256099942544/5224354917`
  - Interstitial Test Unit ID: `ca-app-pub-3940256099942544/1033173712`
- **Release safety:** `android/app/build.gradle.kts` verified to throw `GradleException` if a `release` build runs without a non-test `ADMOB_ANDROID_APP_ID`.
- **Network:** Device ping to `8.8.8.8` succeeded (`46.0 ms`, `0%` packet loss).

---

## 2. Consent & Privacy Validation Results

| Scenario | Status | Observed Evidence |
|---|---|---|
| First launch & non-blocking consent/SDK init | **PASS** | Cold launch completed in `5996 ms` (`TotalTime: 5996`); `logcat` (`pid=15645`) recorded `I Ads : JS: The jsLoaded GMSG has been sent (https://googleads.g.doubleclick.net/mads/static/sdk/native/sdk-core-v40.html:1123)`. |
| Gameplay/UI usability with non-blocking init | **PASS** | Home, Garage, Settings, Campaign, and Loading remained responsive (`01_home_launch.png` – `05_resumed.png`). |
| Privacy-options button visibility (non-EEA device) | **PASS (Expected Hidden)** | `02_settings.png` rendered cleanly; `Ad Privacy Choices` did not appear because `isPrivacyOptionsRequired()` is `false` in non-EEA region. |
| EEA consent form popup (`DebugGeography.DEBUG_GEOGRAPHY_EEA`), consent denied/accepted toggle via UMP form, offline launch | **NOT TESTED** | Not exercised on physical device in this session (covered by `MockAdConsentGateway` unit/widget tests in Stage 18.7.3). |

---

## 3. Rewarded & Interstitial Ad Results on Physical Device

| Scenario | Status | Observed Evidence |
|---|---|---|
| Zero ads during Home, Garage, Settings, Campaign, Loading | **PASS** | Inspected `01_home_launch.png` – `05_resumed.png`; no banner, forced, or mid-navigation ads appeared. |
| Live Google test Rewarded Ad (`+150` bonus coins, earn callback, dismiss without reward, load/show failure, repeated taps) | **NOT TESTED** | Requires completing a mission end-to-end on the physical touchscreen to open `MissionCompletedOverlayWidget`. |
| Live Google test Interstitial Ad (1-per-3-missions, 3-min cooldown, restart persistence, dismissal/navigation recovery) | **NOT TESTED** | Requires completing 3 missions end-to-end on the physical device. |

---

## 4. Performance & Lifecycle Observations (RMX5110)

- **Cold launch (`am start -W`):** `TotalTime: 5996 ms`, `WaitTime: 6054 ms` (`LaunchState: COLD`).
- **Background & hot resume (`KEYCODE_HOME` → `am start -W`):** `LaunchState: HOT`, `TotalTime: 250 ms`, `WaitTime: 287 ms`; app resumed cleanly with zero crashes or ANRs (`05_resumed.png`).
- **Memory (`dumpsys meminfo com.example.construction_simulator`):**
  - On Campaign (`task-4947`): `TOTAL PSS: 265,424 KB`, `TOTAL RSS: 240,684 KB`, `Native Heap: 10,408 KB`, `Dalvik Heap: 1,932 KB`, `Graphics: 24,620 KB`.
  - During Loading (`task-4956`): `TOTAL PSS: 281,203 KB`, `TOTAL RSS: 252,300 KB`, `Native Heap: 16,136 KB`, `Dalvik Heap: 1,300 KB`, `Graphics: 33,132 KB`.
- **Landscape layout & safe areas:** All captured screens rendered cleanly at `2392×1080` with no clipping or overflow.

---

## 5. Captured Device Screenshots

- `verification/stage18_7_3_1/01_home_launch.png` (Home screen on RMX5110)
- `verification/stage18_7_3_1/02_settings.png` (Settings screen on RMX5110)
- `verification/stage18_7_3_1/03_campaign.png` (30-level Campaign screen on RMX5110)
- `verification/stage18_7_3_1/04_gameplay.png` (Level 1 Loading screen on RMX5110)
- `verification/stage18_7_3_1/05_resumed.png` (Post-background hot resume on RMX5110)

---

## 6. Remaining Limitations

1. Live Google test Rewarded and Interstitial ad fill/display/dismissal flows were **NOT TESTED** on RMX5110 because full mission-completion gameplay was not played through interactively on the touchscreen.
2. EEA UMP consent-form presentation and `Ad Privacy Choices` button interaction on physical hardware were **NOT TESTED** (device is outside EEA and UMP debug geography was not forced).
3. Offline/airplane-mode AdMob initialization fallback on RMX5110 was **NOT TESTED**.
