# STAGE 20.6A.2 — ORIGINAL-ARTWORK-MATCHED MINIATURE VEHICLE MAP ICON REALISM POLISH REPORT

**Project:** `C:\Users\sk\Desktop\ashrafprojects\construction_simulator`  
**Status:** COMPLETE — PASS (widget/unit verified; physical-device testing not performed in this stage)

---

## 1. Original Vehicle References Inspected

Refined all five miniature side-view map icons using the approved original game vehicles as direct references:
- **Excavator:** `assets/images/excavator/excavator_custom_manual_name.png` and RMX5110 `03_briefing_lvl1.png` (crawler tracks with bottom rollers, rear counterweight & top intake/exhaust, tall curved glass cab, gooseneck boom with chrome hydraulic rods, stick, toothed slate bucket).
- **Dump Truck:** `verification/phase12_4/screenshots/01_rest_full_truck.png` and RMX5110 `08_dump_truck_active.png` (rear tandem + front steer tyres with mudguards, silver fuel tank, spare tyre + vertical silver exhaust stack, diagonal-ribbed yellow dump bed with cab canopy, amber roof beacon, forward cab).
- **Telehandler:** `verification/phase13_2/screenshots/th_rest.png` and RMX5110 `09_telehandler_hud.png` (two large chunky tyres with yellow-ringed rims and mudguards, sloped orange rear hood, central glassed cab with amber beacon, telescopic boom, fork carriage & L-shaped forks).
- **Heavy Haul / Lowboy:** RMX5110 `11_heavy_haul_hud.png` and `assets/images/vehicles/heavy_haul_lowboy/master/heavy_haul_lowboy_master_reference.png` (tri-axle lowboy flatbed, angled orange gooseneck, heavy-haul tractor with chrome exhaust stack, tandem drive & front steer axles).
- **Mobile Crane:** RMX5110 `13_mobile_crane_hud.png` (5-axle carrier with silver fuel tank, low front carrier cab, rear counterweight stack, slewing upper cab, luffing hydraulic cylinder, telescopic boom, tip sheave & suspended hook block).

---

## 2. Refined Asset Inventory & SHA-256 Checksums

All runtime PNGs are `128×128` RGBA (downsampled via `LANCZOS` + restrained `UnsharpMask(radius=0.8, percent=65)` from `512×512` sources in `verification/stage20_6a/source_512_v2/`):

| Vehicle | Runtime Path | SHA-256 |
|---|---|---|
| Excavator | `assets/images/ui/map_icons/map_icon_excavator.png` | `dd6101f68b692d16f4606286b463a4ee0bf94606b96a1cdaf6261b4e37c42566` |
| Dump Truck | `assets/images/ui/map_icons/map_icon_dump_truck.png` | `4bc1543e427299178e2fca72d56627196bbf9b5bf8bee05c207b795b3101b836` |
| Telehandler | `assets/images/ui/map_icons/map_icon_telehandler.png` | `17358ddbafcdceaf3b4cf7077f5d645cdc932adcb9e53ab78e2e5e30651a0767` |
| Heavy Haul / Lowboy | `assets/images/ui/map_icons/map_icon_heavy_haul.png` | `732d3da1fcd9c2b6e9b2be48e5fcdcb9399c4323f974d117f9edb6a629dec876` |
| Mobile Crane | `assets/images/ui/map_icons/map_icon_mobile_crane.png` | `f427bee39ea8a252c4438b785878741e61cdfffeafa9f0925896399aeb1db3ac` |

---

## 3. Visual Acceptance & Comparison Previews

- **Comparison Sheet (`verification/stage20_6a/stage20_6a_2_comparison.png`):** Compares Stage 20.6A.1 flat side-view icons against Stage 20.6A.2 refined miniature icons at `128×128` and at actual `26×26` runtime size on dark charcoal and mid-tone swatches.
- **In-Map Previews (`verification/stage20_6a/`):**
  - `map_excavator_rmx5110.png`
  - `map_dump_truck_rmx5110.png`
  - `map_telehandler_rmx5110.png`
  - `map_heavy_haul_rmx5110.png`
  - `map_mobile_crane_rmx5110.png`

---

## 4. Verification & Changed Files

- **`flutter analyze --no-pub`:** `0` errors (`2` pre-existing unused-variable warnings in `test/stage15_2_digging_deformation_test.dart:460` and `test/stage15_3_soil_collection_test.dart:703`).
- **`flutter test --no-pub --concurrency=1` across all 106 `test/*_test.dart` files (2 batches):**
  - Batch 1 (53 files): `221/221` passed.
  - Batch 2 (53 files): `295/295` passed.
  - **Total:** `516/516` passed, `0` failed, `0` skipped.
- **Changed Files:** `assets/images/ui/map_icons/map_icon_*.png`, `verification/stage20_6a/source_512_v2/*`, `verification/stage20_6a/stage20_6a_2_comparison.png`, updated Stage 20.6A & Stage 18.2.1/18.3/18.4 golden previews. No production Dart files, tracking logic, physics, controls, or save data were modified.
