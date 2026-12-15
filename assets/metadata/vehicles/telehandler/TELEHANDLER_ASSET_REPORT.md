# Telehandler Vehicle Asset Processing Report

**Date / Time**: 2026-12-11 21:03:51
**Engine**: Construction Asset Processor v3.6.0
**Source Directory**: `C:\Users\sk\Downloads\construction vehicle\Telehandler assets`

---

## 📊 Executive Summary Telemetry

- **Master Assets Processed**: `20`
- **Collection Cutouts Extracted**: `719`
- **Gemini Sparkle & Watermarks Removed**: `17`
- **Total Original Input Size**: `63.23 MB`
- **Total Output Size (Masters + Cutouts)**: `46.42 MB`
- **Processing Time**: `116.66 seconds`

---

## ⚙️ Applied 4-Phase Pipeline Operations

1. **Gemini Star Logo & Watermark Removal**: Scanned all four corners and inner bounds using `WatermarkDetectionEngine`. Applied reverse alpha blending $B = \frac{I - \alpha W}{1 - \alpha}$ with perimeter Telea ring cleanup to eliminate Gemini sparkle logos without altering machine geometry.
2. **Studio Backdrop Background Removal**: Converted solid white and light studio backdrops into true 32-bit RGBA PNG transparency. Darkened white fringe halos around yellow vehicle bodies, hydraulic lines, booms, and tires.
3. **Collection Splitting**: Multi-object grids and animation sequence sheets were split using `CollectionSplitterEngine` into isolated individual sub-assets.
4. **Image Size Reduction & PNG Optimization**: Outer transparent padding margins were trimmed using `AssetOptimizer`. High-resolution cutouts were downscaled to game-ready bounds (max 512px dimension) using Lanczos resampling, and PNG files were compressed losslessly.

---

## 📦 Master Asset Inventory & Cutouts

| # | Master Source Asset | Comp Type | Orig Size | Clean Master | WM Removed | Cutouts Extracted |
|---|---|---|---|---|---|---|
| 1 | `Hydraulic Breaker Attachment, Impact Piston, Chisel Movement & Rock-Breaking Animation.png` | `Overlapping Object Collection` | 2720x1530 | 1280x720 | `2` | `53` |
| 2 | `Telehandler Buckets, Mechanical Components, Materials, Wear States, and Tilt,Digging,Dumping Animations.png` | `Overlapping Object Collection` | 2720x1530 | 1280x720 | `0` | `40` |
| 3 | `Telehandler Buckets, Mechanical Components, Materials, Wear States, and Tilt,Digging,Dumping Animations_2.png` | `Overlapping Object Collection` | 2720x1530 | 1280x720 | `3` | `37` |
| 4 | `TELEHANDLER LIFTING HOOK AND HYDRAULIC WINCH SYSTEM_1.png` | `Overlapping Object Collection` | 2720x1530 | 1280x720 | `0` | `36` |
| 5 | `TELEHANDLER LIFTING HOOK AND HYDRAULIC WINCH SYSTEM_2.png` | `Multiple Object Collection` | 2720x1530 | 1280x720 | `0` | `31` |
| 6 | `TELEHANDLER —  OUTRIGGERS  ANIMATION..png` | `Multiple Object Collection` | 1344x756 | 1280x720 | `0` | `19` |
| 7 | `TELEHANDLER — , GROUND CONTACT ANIMATION..png` | `Multiple Object Collection` | 1344x756 | 1280x720 | `0` | `27` |
| 8 | `TELEHANDLER — DEMOLITION GRAPPLE, HYDRAULIC CLAW, JAW OPENING,CLOSING AND MATERIAL GRABBING ANIMATION..png` | `Overlapping Object Collection` | 2720x1530 | 1280x720 | `0` | `50` |
| 9 | `TELEHANDLER — DRIVING AND SUSPENSION ANIMATION_1.png` | `Multiple Object Collection` | 1344x756 | 1280x720 | `1` | `12` |
| 10 | `TELEHANDLER — DRIVING AND SUSPENSION ANIMATION_2.png` | `Overlapping Object Collection` | 1344x756 | 1280x720 | `1` | `7` |
| 11 | `TELEHANDLER — ENGINE, EXHAUST, COOLING FAN, AIR INTAKE AND ENGINE STARTIDLE ANIMATION..png` | `Overlapping Object Collection` | 1344x756 | 1280x720 | `0` | `49` |
| 12 | `TELEHANDLER — FORK CARRIAGE, FORK TINES, TILTING AND LOAD-LIFTING ANIMATION..png` | `Multiple Object Collection` | 1344x756 | 1280x720 | `0` | `47` |
| 13 | `TELEHANDLER — HYDRAULIC EARTH AUGER, DRILL ROTATION, GROUND PENETRATION AND SOIL EXTRACTION ANIMATION_1.png` | `Multiple Object Collection` | 2720x1530 | 1280x720 | `2` | `38` |
| 14 | `TELEHANDLER — HYDRAULIC EARTH AUGER, DRILL ROTATION, GROUND PENETRATION AND SOIL EXTRACTION ANIMATION_2.png` | `Overlapping Object Collection` | 2720x1530 | 1280x720 | `4` | `39` |
| 15 | `TELEHANDLER — HYDRAULIC HOSE MOVEMENT, BOOM HEAD, QUICK COUPLER AND ATTACHMENT LOCKING MECHANISM..png` | `Overlapping Object Collection` | 2720x1530 | 1280x720 | `0` | `62` |
| 16 | `TELEHANDLER — HYDRAULIC STABILIZERS ANIMATION..png` | `Overlapping Object Collection` | 1344x756 | 1280x720 | `0` | `30` |
| 17 | `TELEHANDLER — STABILITY ANIMATION..png` | `Overlapping Object Collection` | 1344x756 | 1280x720 | `2` | `25` |
| 18 | `TELEHANDLER — STEERING SYSTEM, AXLES, DIFFERENTIAL, TRANSMISSION AND WHEEL STEERING ANIMATION..png` | `Overlapping Object Collection` | 2720x1530 | 1280x720 | `0` | `57` |
| 19 | `TELEHANDLER — TELESCOPIC BOOM EXTENSION, RETRACTION AND LIFTING ANIMATION.png` | `Multiple Object Collection` | 1344x756 | 1280x720 | `0` | `35` |
| 20 | `TELEHANDLER — WHEEL MOVEMENT.png` | `Multiple Object Collection` | 1344x756 | 1280x720 | `2` | `25` |

---

## 📁 Output Directory Locations

- **Clean Master RGBA Assets**: `output/prepared_sprites/telehandler/masters/`
- **Split Sub-Asset Cutouts**: `output/prepared_sprites/telehandler/cutouts/`
- **Game-Ready Output Directory**: `output/prepared_sprites/telehandler/game_ready/`
- **JSON Telemetry Manifest**: `output/prepared_sprites/telehandler/reports/telehandler_manifest.json`
