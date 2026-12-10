# GAME ASSET IMPLEMENTATION ROADMAP

## PROJECT OVERVIEW

**Project:** Construction Simulator — Flutter + Flame Android Game  
**Flutter Project Path:** `C:\Users\sk\Desktop\ashrafprojects\construction_simulator`  
**Asset Audit Date:** December 10, 2026

---

## 1. ASSET DISCOVERY & AUDIT SUMMARY

### Total Asset Count & Format Breakdown:
- **Total Asset Files on Disk**: **801 files**
  - `.png` (Image Assets): **780 files** (321.68 MB)
  - `.json` (Metadata Files): **10 files** (0.34 MB)
  - `.csv` (Manifest CSV): **1 file** (0.18 MB)
  - `.md` (Documentation): **1 file** (`assets/README.md`)
  - `.gitkeep` (Directory Placeholders): **9 files** (0 MB)

### Directory File Distribution:
| Directory Path | File Count | Size (MB) | Contents / Purpose |
| :--- | :--- | :--- | :--- |
| `assets/README.md` | 1 | 0.00 | Top-level documentation |
| `assets/atlases/` | 1 | 0.00 | Atlas placeholder (`.gitkeep`) |
| `assets/audio/` | 1 | 0.00 | Audio placeholder (`.gitkeep`) |
| `assets/fonts/` | 1 | 0.00 | Font placeholder (`.gitkeep`) |
| `assets/images/environment/` | 327 | 212.31 | Panoramic site backgrounds & cutouts |
| `assets/images/excavator/` | 3 | 10.36 | Full-vehicle illustration & variations |
| `assets/images/excavator/components/` | 8 | 0.45 | Approved Stage 13.3 modular components |
| `assets/images/objects/` | 442 | 85.98 | Construction object & material cutouts |
| `assets/images/vehicles/` | 1 | 0.00 | Vehicle directory placeholder (`.gitkeep`) |
| `assets/metadata/` | 3 | 0.52 | `game_assets_manifest.json` & `.csv` |
| `assets/metadata/excavator_components/` | 9 | 0.02 | `excavator_components_manifest.json` + 8 JSONs |
| `assets/spritesheets/` | 4 | 13.03 | Pre-packed Flame component atlases |

---

## 2. MANIFEST REGISTRATION & IMPLEMENTATION STATUS

### Manifest Audit:
- **`game_assets_manifest.json`**: 769 declared asset entries (735 Unclassified, 24 environment, 10 other).
- **`excavator_components_manifest.json`**: 8 approved modular component definitions.
- **Untracked Disk Files**: 3 PNG files (`Gemini_Generated_Image_3s83433s83433s83.png`, `Gemini_Generated_Image_cm9zpfcm9zpfcm9z.png`, `Gemini_Generated_Image_1pjuvw1pjuvw1pju.png`).

### Implementation Status Categorization:

| Status Category | File Count | Description |
| :--- | :--- | :--- |
| **Actively Implemented & Loaded** | 11 | 8 modular excavator component PNGs + 1 fallback illustration + 1 panoramic background (`construction_site_panoramic_background_15.png`) + 1 component manifest JSON. |
| **Partially Implemented / Tested** | 6 | 3 tested background/excavator PNGs + 3 Flame component spritesheets in `assets/spritesheets/`. |
| **Asset Library / Unused in Game** | 764 | 442 object cutouts in `assets/images/objects/` + 322 environment cutouts in `assets/images/environment/`. |

---

## 3. CATEGORY CLASSIFICATION AUDIT

### A. Vehicles & Components (155 Assets)
- **Playable Articulated Excavator**:
  - `excavator_undercarriage.png` (1398x410) — Undercarriage track assembly
  - `excavator_chassis.png` (1164x220) — Superstructure slew chassis
  - `excavator_cabin.png` (1066x723) — Operator cabin housing
  - `excavator_boom.png` (983x512) — Main boom arm
  - `excavator_stick.png` (768x367) — Forearm stick
  - `excavator_bucket.png` (448x355) — Digging scoop bucket
  - `excavator_cylinder_barrel.png` (620x138) — Hydraulic cylinder barrel
  - `excavator_piston_rod.png` (555x73) — Hydraulic piston rod
- **Vehicle Full-Body Illustrations**:
  - `excavator_custom_manual_name.png` (2315x1262) — Complete fallback side-view illustration.
  - 146 raw Gemini-generated full-vehicle cutouts in `assets/images/objects/` and `assets/images/excavator/`.

### B. Construction Objects (442 Assets)
- **Safety & Traffic**: Cones, warning signs, concrete road barriers, fencing cutouts.
- **Materials**: Brick stacks, rebar bundles, timber beams, wooden pallets, concrete blocks, steel pipes.
- **Obstacles & Debris**: Rubble piles, broken concrete slabs, stone heaps, gravel piles.
- **Containers & Equipment**: Material containers, work lights, generators, storage crates.

### C. Environments & Backgrounds (327 Assets)
- **Active Panoramic Background**: `construction_site_panoramic_background_15.png` (2752x1536)
- **Raw Environment Slices**: 24 panoramic site variants + 300 background building, urban, hill, sky, and excavation pit cutouts.

---

## 4. PRIORITIZED IMPLEMENTATION ROADMAP

```
+-------------------------------------------------------------------------------+
|                      GAME ASSET IMPLEMENTATION ROADMAP                        |
+-------------------------------------------------------------------------------+
| STAGE 16.6 (COMPLETED): Optimized Asset Bundle & 60 FPS Core Gameplay        |
+-------------------------------------------------------------------------------+
                                      |
                                      v
+-------------------------------------------------------------------------------+
| STAGE 17.1: Dump Truck & Soil Hauling Fleet Expansion                         |
| - Component slicing & metadata JSON for Dump Truck (chassis, cab, tilting bed)|
| - Transport soil from excavation disposal pad to site dumping target          |
+-------------------------------------------------------------------------------+
                                      |
                                      v
+-------------------------------------------------------------------------------+
| STAGE 17.2: Wheel Loader & Heavy Material Handling                            |
| - Articulated Wheel Loader rig (loader chassis, lift arms, wide bucket)       |
| - Mass gravel/rubble scoop & loading into Dump Truck bed                      |
+-------------------------------------------------------------------------------+
                                      |
                                      v
+-------------------------------------------------------------------------------+
| STAGE 17.3: Multi-Site Environment Expansion                                  |
| - Register Urban Site, Quarry, and Highway Roadwork background variants       |
| - Dynamic environment switching based on campaign chapter                     |
+-------------------------------------------------------------------------------+
                                      |
                                      v
+-------------------------------------------------------------------------------+
| STAGE 17.4: Multi-Vehicle Campaign Chapter & Fleet Operations                 |
| - Cooperative multi-vehicle missions (Excavator -> Dump Truck -> Wheel Loader)|
| - Fleet selection UI and vehicle switching during gameplay                    |
+-------------------------------------------------------------------------------+
```

---

## 5. STAGE-BY-STAGE DEVELOPMENT PLAN

### STAGE 17.1 — Dump Truck & Soil Hauling Fleet Expansion
- **Objective**: Introduce playable Dump Truck vehicle for transporting excavated soil between site zones.
- **Asset Requirements**:
  - Select complete side-view dump truck cutout from asset library (`assets/images/objects/`).
  - Slice modular component PNGs: `dumptruck_chassis.png`, `dumptruck_cab.png`, `dumptruck_bed.png`, `dumptruck_wheels.png`.
  - Create metadata JSON `dumptruck_components_manifest.json` with pivot coordinates.
- **Gameplay Systems**:
  - `DumpTruckComponent` with wheel rotation, drive locomotion, and tilting bed dumping mechanism.
  - Integration with `SoilDepositStore` to receive dumped soil from excavator bucket and discharge at haul targets.

### STAGE 17.2 — Wheel Loader Operations
- **Objective**: Introduce playable Wheel Loader for grading and high-capacity material scooping.
- **Asset Requirements**:
  - Slice modular component PNGs: `loader_chassis.png`, `loader_cab.png`, `loader_lift_arm.png`, `loader_bucket.png`, `loader_wheels.png`.
  - Create metadata JSON `loader_components_manifest.json`.
- **Gameplay Systems**:
  - Articulated lift arm & tilt bucket controls (`loaderRaise`, `loaderLower`, `loaderDump`).
  - High-capacity soil/rubble collection.

### STAGE 17.3 — Multi-Site Environment Expansion
- **Objective**: Expand environment profiles using registered panoramic backgrounds.
- **Asset Requirements**:
  - Register `construction_site_panoramic_background_02.png`, `construction_site_panoramic_background_08.png`, `construction_site_panoramic_background_12.png`.
- **Gameplay Systems**:
  - New terrain surface skins (Quarry Rock, City Asphalt, Suburb Dirt).
  - Environment selection tied to campaign chapters.

---

## 6. ASSET SAFETY & BUNDLE PRESERVATION

- **Disk Safety**: 100% of source files (801 files / 322.19 MB) remain preserved on disk.
- **Bundle Optimization**: `pubspec.yaml` explicitly includes only runtime required assets, maintaining the optimized **90.9 MB Release APK size**.
- **Python Processor Independence**: The Python asset processor project remains completely independent and unmodified.
