# PHASE 14.0 — BACKHOE LOADER COMPLETE ASSET & RUNTIME AUDIT

> **Audit Scope:** Strictly read-only audit of Backhoe Loader artwork and Flutter runtime implementation across `C:\Users\sk\Desktop\ashrafprojects\construction_simulator` and `C:\Users\sk\Desktop\construction_asset_processor` (plus upstream raw source pack in `C:\Users\sk\Downloads\construction vehicle`). Zero assets, Dart source files, tests, `pubspec.yaml`, or processor outputs were modified in this phase.
> **Benchmarks:** Excavator (Levels 1–3, frozen), Dump Truck (Level 4, frozen), and Telehandler (Level 5, frozen).

---

## Executive Decision Summary

| Audit Question | Clear Decision |
| --- | --- |
| **1. Reuse unchanged** | **ONLY 2 sprites** are reusable as approved circular side-view tyres: `backhoe_loader_backhoe_loader_wheel_tyre_and_driving_animation_system_cutout_01.png` (`378×377`, rear wheel) and `backhoe_loader_backhoe_loader_wheel_tyre_and_driving_animation_system_cutout_08.png` (`285×285`, front wheel), contingent on confirming colour/style match with the unified Phase 14.1 Backhoe Master (`cutout_08` also has a minor `-3.22, -4.45 px` inner-dish shading offset relative to tyre center). |
| **2. Needs repair** | Existing low-res (`≤512 px`) multi-object/3-4 perspective cutouts currently mapped or candidated — chassis/hood door (`engine_system_1_cutout_05`), cabin (`operator_cabin_interior_and_operator_cutout_01`), front loader arm (`front_loader_assembly_1_cutout_14`), front bucket (`front_loader_assembly_1_cutout_01`), rear boom (`rear_excavator_assembly_parts_cutout_02`), rear dipper (`rear_excavator_assembly_parts_cutout_01`), rear bucket (`rear_excavator_assembly_parts_cutout_03` / `cutout_07`), stabilizer (`stabilizer_and_outrigger_system_parts_cutout_02`), hydraulic cylinders/rods (`front_loader_assembly_1_cutout_20..22`, `rear_excavator_assembly_parts_cutout_10..12`, `stabilizer_and_outrigger_system_parts_cutout_08..12`), and lighting/beacon (`complete_lighting_and_electrical_system_1_cutout_*`) — all suffer from **3/4 perspective, clipped edges, baked neighboring artifacts, white haloes, or holes in glass**, and should be replaced/regenerated cleanly from one unified orthographic master rather than patched via runtime `clipPath` hacks. |
| **3. Must be generated** | Generate **1 unified orthographic 2D side-elevation Backhoe Loader master (facing RIGHT)** plus isolated high-res RGBA sprites for: **main chassis & engine hood**, **driver cabin** (with clean glazing), **rear counterweight / kingpost mount**, **front mudguard**, **rear mudguard**, **front loader arm**, **front loader bucket**, **front loader hydraulic lift cylinder & piston**, **front bucket tilt hydraulic cylinder & piston**, **rear excavator boom**, **rear excavator dipper arm**, **rear digging bucket**, **rear boom/dipper/bucket hydraulic cylinders & pistons**, **rear stabilizer leg + pad + cylinder/piston** (clean orthographic 2D side view), **headlights**, **rear tail lights**, **roof amber beacon**, and **exhaust stack**. |
| **4. Runtime decision** | **REFACTOR required (`BackhoeLoaderComponent` + deferred asset pipeline + controls).** While `BackhoeLoaderComponent` contains working Level 6 mission/soil accounting logic (`frontSoilVolume`, `rearSoilVolume`, `stabilizerDeployRatio` drive interlock), its rendering (`render(Canvas)`) is monolithic with a procedural `#2B313B` frame bar, brittle `clipPath` hacks hiding dirty PNG artifacts, hardcoded scale mismatches in `computeRearBucketTipWorld()` vs `render()`, resting rear bucket ground intersection, missing hydraulic articulation, missing **BRAKE** button, sticky toggle flag bug on `bh_btn_stab`, missing deferred asset loading in `construction_game.dart` / `ensureVehicleAssetsReady`, and **472 undeclared PNG files** bloating `assets/images/vehicles/backhoe_loader/`. |

---

## 1. Complete Asset Inventory

### 1.1 Inventory Totals Across Repositories

| Location | Contents | Count | Notes |
| --- | --- | ---: | --- |
| **Flutter Image Disk (`assets/images/vehicles/backhoe_loader/`)** | `components/*.png` (`466`) + `masters/*.png` (`23`) | **489 PNGs** | **489/489** match processor SHA-256 hashes identically |
| **Flutter `pubspec.yaml` Declarations** | Explicit entries lines 70–86 under `components/` | **17 PNGs** | **472 PNGs** sit on disk in Flutter untouched by `pubspec.yaml` |
| **Flutter `GameAssetRepository`** | `idBackhoe*` registered constants (`lines 158–167`, `859–987`) | **10 IDs** | 7 `pubspec.yaml` entries are declared in the bundle yet unregistered in code |
| **Flutter Metadata (`assets/metadata/vehicles/backhoe_loader/`)** | `backhoe_loader_manifest.json` | **1 JSON** | Lists the 23 processed collection sheets and 466 raw cutouts |
| **Processor Output (`output/prepared_sprites/backhoe_loader/`)** | `cutouts/` (`466`), `game_ready/` (`466`), `masters/` (`23`), `reports/backhoe_loader_manifest.json` (`1`) | **956 files** | `game_ready/` is **466/466 SHA-256 identical** to `cutouts/` (no separate Phase 14.1 curation folder yet) |
| **Raw Downloads Source (`C:\Users\sk\Downloads\construction vehicle`)** | `Backhoe Loader.png` (`1` complete vehicle, `8,034,677 B`) + `Backhoe Loader\*.png` (`23` sheets) | **24 PNGs** | Root `Backhoe Loader.png` (`2720×1530`) was **never processed** into `masters/` or `cutouts/` |

### 1.2 Processor Collection Packs (`23` Masters → `466` Cutouts)

All `466` existing cutouts (`100% RGBA`, `0` duplicate SHA-256 hashes among cutouts) come from `23` `1280×720` RGBA collage/collection sheets inside `output/prepared_sprites/backhoe_loader/masters/`:

| # | Processor Master Filename (`1280×720`, RGBA) | Cutouts | Bytes | `a=0%` | Edge White Halo% | SHA-256 (prefix) | Composition |
| -: | --- | ---: | ---: | ---: | ---: | --- | --- |
| 1 | `backhoe_loader_backhoe_loader_complete_lighting_and_electrical_system_1_master.png` | 47 | 575,432 | 77.16% | 11.70% | `05e1c630cb14...` | 47 loose lights, switches, gauges, battery, wiring |
| 2 | `backhoe_loader_backhoe_loader_complete_lighting_and_electrical_system_2_master.png` | 20 | 828,994 | 63.88% | 12.30% | `21e73afacad1...` | 1 large 3/4 backhoe + 16 mini lighting sprites + beacons |
| 3 | `backhoe_loader_backhoe_loader_engine_system_1_master.png` | 14 | 612,512 | 68.82% | 10.86% | `3086a0fea22e...` | Engine block, radiator, fan, air filter, manifold, yellow louver door (`cutout_05`) |
| 4 | `backhoe_loader_backhoe_loader_engine_system_2_master.png` | 11 | 371,740 | 84.17% | 10.63% | `c7a7a6b231f9...` | Engine sub-assemblies + smoked exhaust frames |
| 5 | `backhoe_loader_backhoe_loader_focusing_exclusively_on_vehicle_movement_..._1_master.png` | 26 | 490,732 | 81.89% | 14.61% | `a0941afef611...` | Small full vehicles + tyres + dust clouds + soil FX |
| 6 | `backhoe_loader_backhoe_loader_focusing_exclusively_on_vehicle_movement_..._2_master.png` | 19 | 540,842 | 80.61% | 13.07% | `8b7e1c96f4c8...` | Drive sequence mini vehicles + 5 wheel frames |
| 7 | `backhoe_loader_backhoe_loader_front_loader_assembly_1_master.png` | 28 | 698,180 | 71.05% | 12.03% | `420785a4852e...` | 3/4 front bucket (`01`), 3/4 loader arms (`13,14`), cylinders (`20,21`), rod (`22`), teeth/pins |
| 8 | `backhoe_loader_backhoe_loader_front_loader_assembly_2_master.png` | 8 | 716,259 | 72.96% | 12.62% | `55120a612c3b...` | 8 mini full-vehicle front-loader lift/dump poses |
| 9 | `backhoe_loader_backhoe_loader_front_loader_quick_coupler_and_interchangeable_front_attachments_1_master.png` | 17 | 730,338 | 69.39% | 13.41% | `b3076cd3f493...` | 3/4 forks, grapple, 4-in-1 buckets, quick-coupler closeups |
| 10 | `backhoe_loader_backhoe_loader_front_loader_quick_coupler_and_interchangeable_front_attachments_2_master.png` | 15 | 756,442 | 68.45% | 12.38% | `99eb42efab4a...` | 3/4 forks + pallet sequences + grapple buckets |
| 11 | `backhoe_loader_backhoe_loader_hydraulic_power_and_control_system_1_master.png` | 28 | 716,687 | 66.51% | 11.46% | `24e18a40d70b...` | Pumps, valves, tank, filters, joysticks, hoses, micro cylinders |
| 12 | `backhoe_loader_backhoe_loader_hydraulic_power_and_control_system_2_master.png` | 19 | 541,822 | 74.51% | 9.24% | `35be7cb4a7c5...` | Hydraulic flow diagrams + joysticks |
| 13 | `backhoe_loader_backhoe_loader_operator_cabin_interior_and_operator_animation_master.png` | 11 | 613,036 | 72.76% | 11.57% | `1bec203c172b...` | Operator seated poses + open/closed cab frames |
| 14 | `backhoe_loader_backhoe_loader_operator_cabin_interior_and_operator_master.png` | 18 | 692,453 | 67.89% | 12.66% | `604edaa859fd...` | 3/4 cabin shells (`01,09`), loose door (`02`), glass pane (`05`), seat (`10`) |
| 15 | `backhoe_loader_backhoe_loader_rear_excavator_assembly_master.png` | 9 | 668,108 | 73.95% | 13.77% | `b49e69b66fac...` | 9 mini full-vehicle rear-digging poses |
| 16 | `backhoe_loader_backhoe_loader_rear_excavator_assembly_parts_master.png` | 30 | 547,227 | 78.75% | 12.97% | `5daec1f3b75f...` | Dipper (`01`), Boom (`02`), 3/4 Bucket (`03`), Side Bucket (`07`), cylinders (`10–12`), pins/teeth |
| 17 | `backhoe_loader_backhoe_loader_rear_excavator_interchangeable_attachment_system_1_master.png` | 31 | 645,692 | 75.07% | 12.64% | `b20f5f99ee98...` | 3/4 quick-couplers, hydraulic breaker, auger, grapple, ditching bucket |
| 18 | `backhoe_loader_backhoe_loader_rear_excavator_interchangeable_attachment_system_2_master.png` | 21 | 650,656 | 76.69% | 12.92% | `7e11fad2c5a0...` | Mini breaker & auger work sequences |
| 19 | `backhoe_loader_backhoe_loader_stabilizer_and_outrigger_system_master.png` | 8 | 523,094 | 79.80% | 12.44% | `83a03e667dde...` | 8 mini full-vehicle stabilizer deployment poses |
| 20 | `backhoe_loader_backhoe_loader_stabilizer_and_outrigger_system_parts_master.png` | 25 | 563,723 | 73.33% | 9.75% | `5078f70a0833...` | Oblique stabilizers (`01–04`), cylinders (`10–12`), footpads (`07,09`), pins |
| 21 | `backhoe_loader_backhoe_loader_steering_and_drivetrain_system_1_master.png` | 17 | 661,570 | 67.92% | 12.32% | `1f83f6230ac3...` | Axles (`06,08`), gearbox (`11`), ring gear (`09`), tie-rod cylinder (`13`), subframe (`12`) |
| 22 | `backhoe_loader_backhoe_loader_steering_and_drivetrain_system_2_master.png` | 24 | 589,439 | 75.12% | 11.04% | `9f5a0e4a1157...` | Top-down front-wheel steer animation frames |
| 23 | `backhoe_loader_backhoe_loader_wheel_tyre_and_driving_animation_system_master.png` | 20 | 939,622 | 59.06% | 11.92% | `d08236884980...` | 7 large rear tyres (`01–07`), 8 small front tyres (`08–15`), 5 wheel pairs (`16–20`) |

**Untapped Raw Complete Illustration (`Downloads`):**
- Path: `C:\Users\sk\Downloads\construction vehicle\Backhoe Loader.png`
- Format/Mode: `PNG`, `RGBA`, `2720×1530`, `8,034,677 B`, `a=0: 70.70%`, `a=255: 28.54%`, `sw: 0.00%`, `halo: 12.84%`, `bbox: [170, 233, 2624, 1434]`, SHA-256: `74133895426565f9658e92de2cad30b0595db180aa96f4c11396efaabdc2f051`.
- Visual check: High-resolution complete Backhoe Loader facing RIGHT, coherent industrial yellow/dark-grey styling, clean transparent background. However, exhibits slight 3/4 depth (visible far-side loader arm offset, inner front bucket cheek, far-side cabin pillar, opaque light-blue painted windows, slightly elliptical hub rim shading) and mismatches the wheel lug patterns of `cutout_01` / `cutout_08`, so it should serve only as a **design style reference** — NOT as a raw crop source for Phase 14.1.

### 1.3 Currently Registered Flutter Assets (`10` IDs in `GameAssetRepository`) & Remaining `pubspec.yaml` Declarations (`+7`)

All paths reside under `assets/images/vehicles/backhoe_loader/components/` (identical bytes in `output/prepared_sprites/backhoe_loader/cutouts/` and `game_ready/`):

| Asset ID (`pubspec` status) | Filename | Dims | Bytes | Mode | `a=0%` | Halo% | Clip | SHA-256 |
| --- | --- | --- | ---: | --- | ---: | ---: | --- | --- |
| `backhoe_chassis` | `..._engine_system_1_cutout_05.png` | 512×384 | 216,686 | RGBA | 17.85% | 8.90% | None | `fbf88fe76be311e16ea75c1eec952d75f08ac363a12d012c8ab3c3a01b9d7f79` |
| `backhoe_cab` | `..._operator_cabin_interior_and_operator_cutout_01.png` | 510×512 | 335,946 | RGBA | 24.33% | 16.10% | None | `fc60d1da7b743ba3e64338375c5d5f1dc2b0969fbb13392055e1e3c8d0fc6d8f` |
| `backhoe_front_arm` | `..._front_loader_assembly_1_cutout_14.png` | 512×326 | 147,807 | RGBA | 63.23% | 19.30% | **L, R** | `07bd83ba5211930168bf47a47dcc145f392c09ce015e2aa1f588089fa11b6588` |
| `backhoe_front_bucket` | `..._front_loader_assembly_1_cutout_01.png` | 512×365 | 227,001 | RGBA | 38.86% | 18.07% | None | `0ed88bb229a2d9a5ff0a069990a0d5f1b27c5f20c162b86d0641766abebc2ced` |
| `backhoe_rear_boom` | `..._rear_excavator_assembly_parts_cutout_02.png` | 512×353 | 144,497 | RGBA | 67.32% | 18.82% | **R** | `8550d45e7ae635e4b60e57eab26a2e1d941a9a35a623c1d83d1e92bd45b28859` |
| `backhoe_rear_dipper` | `..._rear_excavator_assembly_parts_cutout_01.png` | 298×512 | 151,757 | RGBA | 59.78% | 21.10% | **L, R** | `f0d3331af6c8a15949d3dd526f19a123d6372b4a25e1c9d67df50e9c6568e3c2` |
| `backhoe_rear_bucket` | `..._rear_excavator_assembly_parts_cutout_03.png` | 440×411 | 174,713 | RGBA | 46.80% | 0.00% | **L, T** | `4d71ef6174da00420996fbb2cac667e4edf30c2d15da2941996b5e82f7271ae7` |
| `backhoe_front_wheel` | `..._wheel_tyre_and_driving_animation_system_cutout_08.png` | 285×285 | 115,379 | RGBA | 30.26% | 0.00% | None | `8102ebfc690a6d8e64331b13f0e16930e51a3ad23a2d2562725123801de825d6` |
| `backhoe_rear_wheel` | `..._wheel_tyre_and_driving_animation_system_cutout_01.png` | 378×377 | 204,182 | RGBA | 28.57% | 0.00% | None | `00887693645852d2cfa54141f683575057d7220fe96e0313987028ebfb749962` |
| `backhoe_stabilizer` | `..._stabilizer_and_outrigger_system_parts_cutout_02.png` | 283×512 | 111,133 | RGBA | 67.75% | 16.31% | None | `11cf670a3f3ab0d05f4cff4555050f3ccde1b1f6d62c65463d527ad19aa363b4` |
| *(pubspec only — unused)* | `..._front_loader_quick_coupler..._1_cutout_01.png` | 461×377 | 233,956 | RGBA | 38.28% | 0.00% | None | `fc0e028b94cd658c7a5639ec7855cbc25ddd16ad3b54b973b2c208681aabe675` |
| *(pubspec only — unused)* | `..._operator_cabin_interior_and_operator_animation_cutout_01.png` | 356×420 | 166,949 | RGBA | 54.16% | 0.00% | None | `f20d2a507aee83986027dfeff26891e5dfd3ebbcca74a53a97cef2a919db4a1d` |
| *(pubspec only — unused)* | `..._rear_excavator_assembly_cutout_01.png` | 479×426 | 242,946 | RGBA | 52.86% | 0.00% | None | `1319f66fcb2fe62be68f0d2a1e4472bf71529f1216b0055f1ec9144cc82b464c` |
| *(pubspec only — unused)* | `..._rear_excavator_interchangeable_attachment_system_1_cutout_01.png` | 420×317 | 184,061 | RGBA | 48.37% | 0.00% | None | `c02aea0f05b409b39030713473f50663cb8a5f3d25bc5903727377f76a9b2b31` |
| *(pubspec only — unused)* | `..._stabilizer_and_outrigger_system_cutout_01.png` | 512×331 | 174,128 | RGBA | 57.91% | 15.06% | **R** | `c3c77dc01943a7b825d372f83b9a88fb7b26bd9460e03b9a3a45323c09914044` |
| *(pubspec only — unused)* | `..._steering_and_drivetrain_system_1_cutout_06.png` | 512×168 | 69,724 | RGBA | 59.16% | 11.50% | None | `9deecb6aa7f22df17550fd29e0a4c9f7048caf6588eb379b4a785f407fee96a3` |
| *(pubspec only — unused)* | `..._wheel_tyre_and_driving_animation_system_cutout_02.png` | 372×376 | 198,321 | RGBA | 28.64% | 0.00% | None | `0584885cb97df8a2d765b84eabfbe75ce7a56c17399b4ba094ab6154aa26726e` |

*(No solid white background remains (`sw = 0.00%–0.02%`) across any of the 17 pubspec PNGs; however, semi-transparent white fringe haloes (`halo = 8.9%–21.1%`) affect 11 of 17.)*

---

## 2. Visual Quality Audit & Asset Classification

Every relevant component category was inspected visually using actual PNG renders (native cutouts + contact sheets built in session scratch) rather than filenames:

| Component Role | Inspected Best Candidate / Current Sprite | Visual & Geometric Findings | Classification |
| --- | --- | --- | --- |
| **Complete Orthographic Master** | None in `prepared_sprites/`; `Downloads/Backhoe Loader.png` (`2720×1530`) is style ref | Processor has only 23 multi-item collage sheets; `Downloads/Backhoe Loader.png` has slight 3/4 depth cues, painted opaque blue glass, and mismatched rim spokes vs wheel cutouts | **MISSING** *(must generate pure 2D side master facing RIGHT)* |
| **Main Chassis & Frame** | `engine_system_1_cutout_05.png` (`512×384`) | Not a chassis — only an isolated yellow engine hood panel (`17.85%` a=0) in slight 3/4 view; currently floats on a **procedural `#2B313B` `drawRRect` bar** | **NEEDS REPAIR / MISSING** *(generate full lower tractor frame + engine hood + steps/tanks)* |
| **Driver Cabin & Windows** | `operator_cabin_interior_and_operator_cutout_01.png` (`510×512`) | **Strong 3/4 perspective** showing front windshield + far right pillar + mirror + baked roof beacon; opaque light-blue painted windows; `16.10%` halo | **NEEDS REPAIR / REGENERATE** |
| **Front Wheel** | `wheel_tyre_and_driving_animation_system_cutout_08.png` (`285×285`) | True circular side view (`wh_diff=0`, `r_min=131.75`, `r_max=136.25`, `r_spread=4.5 px`), `0.0%` halo, `clip=False`, `5.18×` native resolution over `55.04 px` render size. Minor `-3.22, -4.45 px` inner-dish shading asymmetry (~0.75 px visual rim decenter at game scale) | **APPROVED** *(reusable unchanged if matched by Phase 14.1 master palette & hub center)* |
| **Rear Wheel** | `wheel_tyre_and_driving_animation_system_cutout_01.png` (`378×377`) | True circular deep-lugged tractor tyre (`r_min=173.85`, `r_max=182.35` across lugs, `r_mean=179.67`), near-zero rim offset `(-2.35, -1.33 px)`, `0.0%` halo, `clip=False`, `5.0×` native resolution over `75.68 px` render size | **APPROVED** *(reusable unchanged)* |
| **Front Wheel Variants (`09–15`) & Rear Variants (`02–07`)** | Same tyre sheet (`cutout_02..07`, `09..15`, `16–20`) | `02–07` show worse circular/hub drift (`wh_diff` up to `10 px`, `rim_offset_x` up to `+7.32 px`); `09–15` are rotational/aspect duplicates of `08`; `16–20` fuse both tyres with ground dust | **DUPLICATE / OBSOLETE** |
| **Front Loader Arm** | `front_loader_assembly_1_cutout_14.png` (`512×326`) & `cutout_13.png` | **3/4 perspective** double-arm + central torque tube; **clipped at Left & Right borders** with floating dark sliver on right edge + neighbor lug bottom-left; `19.30%` halo | **NEEDS REPAIR / REGENERATE** |
| **Front Loader Bucket** | `front_loader_assembly_1_cutout_01.png` (`512×365`) | **Heavy 3/4 perspective** showing open interior bowl and 6 perspective bottom teeth; `18.07%` halo | **NEEDS REPAIR / REGENERATE** |
| **Rear Excavator Boom** | `rear_excavator_assembly_parts_cutout_02.png` (`512×353`) | **Dirty / clipped right border** containing chopped neighbor arm piece (`x > 452`); `18.82%` halo; faces right (`scale(-1,1)` + `clipPath` hack needed in runtime) | **NEEDS REPAIR** *(or regenerate cleanly facing LEFT)* |
| **Rear Excavator Dipper** | `rear_excavator_assembly_parts_cutout_01.png` (`298×512`) | **Dirty / clipped Left & Right borders** with floating yellow ear top-left and bucket teeth bottom-right; `21.10%` halo; relies on 3-rect `clipPath` hack | **NEEDS REPAIR / REGENERATE** |
| **Rear Digging Bucket** | `rear_excavator_assembly_parts_cutout_03.png` (`440×411`) & `cutout_07.png` (`329×329`) | `03`: **Heavy 3/4 perspective** + chopped yellow piece top-left (`clip L, T`, runtime `srcPos(68,0)` crop hack). `07`: Side profile, **but clipped fragment at `x=0`**, inverted pose, plain flat grey finish | **NEEDS REPAIR / REGENERATE** |
| **Hydraulics (Cylinders & Pistons)** | `front_loader_assembly_1_cutout_20` (`507×112`), `21` (`473×113`), `22` (`512×68`); `rear_..._parts_10..12`; `stab_..._parts_08..12` | `front_loader_20/21` have **both clevis eyes baked into one barrel** (`halo=0%`, clean artwork, but cannot separate telescoping rod without editing/cropping); `front_loader_22` (`512×68`) has **21.97% white halo** and threaded left stud; `rear_10..12` contain **floating neighboring shards & `18.4%` halo** | **NEEDS REPAIR / MISSING** *(generate clean matched barrel+piston pairs for front loader, rear boom, dipper, bucket & stabilizers)* |
| **Rear Stabilizer / Outrigger** | `stabilizer_and_outrigger_system_parts_cutout_02.png` (`283×512`) | **Oblique 3/4 angle** with rigid vertical leg + cylinder baked together; `16.31%` halo; renders straight down into asphalt in runtime | **NEEDS REPAIR / REGENERATE** |
| **Mudguards (Front & Rear)** | *(None isolated)* | **0** standalone mudguard/fender cutouts exist across all 466 sprites | **MISSING** |
| **Counterweight / Kingpost Mount** | *(None isolated)* | **0** standalone front counterweight or rear kingpost carriage/tower sprites exist | **MISSING** |
| **Lights, Beacon, Exhaust, Mirrors** | `complete_lighting_..._1_cutout_01..32`, `engine_system_2_cutout_08` (`202×416`) | Lamp cutouts `03–07, 11–14, 30–31` have **transparency punch-holes inside glass lenses**; glowing variants (`09,15,19,20,22,25`) have baked orange/pink fog; `cutout_24` beacon (`182×222`) and `cutout_18` tail light (`143×192`) are **3/4 perspective**; `engine_system_2_cutout_08` exhaust has **baked grey smoke puff**; cabin mirror is fused onto 3/4 cab `cutout_01` | **NEEDS REPAIR / MISSING** |
| **Unused Collection / Misc Cutouts** | `~450` engine internals, switch icons, dust clouds, mini whole-vehicle frames, attachments | Mini whole vehicles, gears, alternator, battery, 3/4 couplers, switches, dust clouds | **OBSOLETE** *(do not transfer to Flutter)* |

---

## 3. Assembled Vehicle Quality Audit

Direct inspection of `verification/phase4_3/screenshots/06_backhoe_rest.png`, `07_backhoe_articulated.png`, and `verification/phase4_4/screenshots/07_backhoe_rest.png`, `08_backhoe_working.png` confirms all three subassemblies fail production quality standards:

### A. Main Vehicle Assembly
- **Chassis & Body:** No structural tractor chassis exists; the vehicle relies on a procedural dark slate `drawRRect(-122*s, -56*s, 240*s, 26*s)` steel rectangle behind the wheels, with a short yellow louver panel (`engine_system_1_cutout_05`) sitting above the front hood zone.
- **Mudguards & Wheel Arches:** Completely missing on both front (`55.0 px`) and rear (`75.7 px`) axles, leaving wide exposed empty gaps beneath the cabin floor and engine cowling.
- **Cabin Integration:** `operator_cabin_..._cutout_01` twists visibly in 3/4 projection relative to the flat 2D wheels and painted chassis bar, leaving an unsealed seam at the rear cab base and painted opaque sky-blue windows with no depth transparency.
- **Counterweight & Details:** No front bumper/counterweight, no rear kingpost frame housing, no exhaust stack, no working headlights/taillights, and no roof beacon (except a tiny 3/4 orange bump pre-baked onto the skewed cab roof).

### B. Front Loader Assembly
- **Geometry & Perspective:** Both `front_arm` (`cutout_14`) and `front_bucket` (`cutout_01`) are drawn in noticeable 3/4 perspective (double arms + inside bucket bowl), clashing with lateral 2D gameplay.
- **Resting Clearance Defect:** Visible in `08_backhoe_working.png` — the lower rear elbow of `front_loader_assembly_1_cutout_14` hangs dangerously close to ground level (`y ≈ 0`) between the front and rear tyres.
- **Missing Hydraulics:** Zero lift cylinders and zero bucket tilt/dump cylinders are rendered; the loader floats around its tower pin (`+28*s, -76*s`) with empty attachment ears.

### C. Rear Excavator Assembly
- **Artifact Contamination & Clip Hacks:** Both `rear_boom` and `rear_dipper` contain severed yellow/grey fragment corners from neighboring grid items on their source sheets, concealed only by hardcoded `canvas.clipPath` paths in `backhoe_loader_component.dart` and `srcPos(68, 0)` cropping in `construction_world.dart`.
- **Neutral Resting Clearance Defect:** Visible in `07_backhoe_rest.png` and `06_backhoe_rest.png` — at rest (`rearBoomAngleRad = 0.0`, `rearDipperAngleRad = 0.50`, `rearBucketAngleRad = 0.0`), the rear digging bucket **hangs below asphalt `y = 0`**, intersecting the road bed! Even during articulated rear work (`08_backhoe_working.png` with boom `+25.7°`), the bucket scrapes ground next to safety cones.
- **Stabilizer Ground Penetration:** `stabilizer_and_outrigger_system_parts_cutout_02` already sits just above ground while retracted and plunges straight into asphalt (`+20.6 px` linear vertical drop) when deployed (`08_backhoe_working.png`), instead of pivoting cleanly from its chassis bracket so the footpad meets `y = 0`.
- **Missing Hydraulics:** Zero boom lift, dipper crowd, or bucket curl hydraulic cylinders/pistons exist on the rear linkage.

---

## 4. Missing Artwork List

To reach Dump Truck / Telehandler modular orthographic parity, the processor (Phase 14.1) must produce the following missing / replacement RGBA sprites from a single unified orthographic 2D side-elevation Backhoe Loader master (facing RIGHT):

1. `backhoe_loader_master_reference.png` (clean orthographic 2D side elevation facing RIGHT, safe margins, RGBA transparent background)
2. `backhoe_loader_main_chassis.png` (complete tractor frame, front hood/cowling, cab steps, fuel/hydraulic tank, rear kingpost frame)
3. `backhoe_loader_counterweight.png` (front counterweight/bumper block + optional rear mounting collar/block matching master)
4. `backhoe_loader_driver_cabin.png` (clean 2D side shell, slim translucent side glazing/frames, roof, door, grab rail — zero 3/4 depth)
5. `backhoe_loader_front_mudguard.png` & `backhoe_loader_rear_mudguard.png` (clean transparent wheel arches matching circular tyres)
6. `backhoe_loader_front_loader_arm.png` (clean side profile loader boom, unclipped, zero extra perspective arm)
7. `backhoe_loader_front_loader_bucket.png` (clean 2D orthographic side profile loader bucket + cutting edge/teeth)
8. `backhoe_loader_front_lift_cylinder.png` & `backhoe_loader_front_lift_piston.png` (matched barrel & extensible rod)
9. `backhoe_loader_front_tilt_cylinder.png` & `backhoe_loader_front_tilt_piston.png` (optional dedicated bucket curl cylinder/rod if visibly modeled on master)
10. `backhoe_loader_rear_boom.png` (clean side profile boom oriented for rear assembly, unclipped, exact pivot ears)
11. `backhoe_loader_rear_dipper.png` (clean side profile stick/dipper arm, unclipped, zero neighboring shards)
12. `backhoe_loader_rear_bucket.png` (clean 2D orthographic side-view trenching bucket)
13. `backhoe_loader_rear_boom_cylinder.png` & `backhoe_loader_rear_boom_piston.png`
14. `backhoe_loader_rear_dipper_cylinder.png` & `backhoe_loader_rear_dipper_piston.png`
15. `backhoe_loader_rear_bucket_cylinder.png` & `backhoe_loader_rear_bucket_piston.png`
16. `backhoe_loader_stabilizer_leg.png` & `backhoe_loader_stabilizer_piston.png` *(or `backhoe_loader_stabilizer_cylinder.png` + `leg/pad`)* in strict 2D side profile
17. Details: `backhoe_loader_headlights.png`, `backhoe_loader_rear_lights.png`, `backhoe_loader_roof_beacon.png`, `backhoe_loader_exhaust_pipe.png` (and optional `backhoe_loader_side_mirror.png`).
18. Wheels preserved unchanged (if colour/hub-compatible with master): `backhoe_loader_rear_wheel` (`cutout_01.png`, `378×377`) & `backhoe_loader_front_wheel` (`cutout_08.png`, `285×285`), relocated cleanly to `wheels/`.

---

## 5. Existing Flutter Runtime Problems

Verified across `backhoe_loader_component.dart`, `game_asset_repository.dart`, `construction_world.dart`, `construction_game.dart`, and `operator_controls_overlay.dart`:

1. **Monolithic Canvas Rendering (`backhoe_loader_component.dart:314–564`):** Uses a single `render(Canvas)` draw routine with procedural shapes (`drawRRect` chassis beam at `:355–361`, `drawRect` brown/grey soil blocks at `:426, :531`, amber rectangle fallback at `:539–540`) instead of independent modular `PositionComponent` / `SpriteComponent` children as used in `TelehandlerComponent` / `TelehandlerParts`.
2. **Hardcoded Clip Hacks for Dirty PNGs (`backhoe_loader_component.dart:447–513` & `construction_world.dart:1424–1428`):**
   - `boomClip` (`Path`) masks bottom-right neighbor pixels (`x > 452/512, y > 180/353`) on `backhoe_rear_boom`.
   - `dipClip` (`3-rect Path`) masks top-left ear and bottom-right bucket teeth on `backhoe_rear_dipper`.
   - `_resolveBackhoeLoaderSprites()` slices `srcPos(68, 0), srcSize(372, 411)` from `backhoe_rear_bucket` to crop away an extraneous yellow lug.
3. **Physics vs. Render Kinematic Divergence (`backhoe_loader_component.dart:113–136` vs `:433–526`):**
   - **Boom Base Y mismatch:** `computeRearBucketTipWorld()` uses `position.y - rWheelRadius - 10.0 * s` (`position.y - 46.44`), whereas `render()` translates `(-108 * scale, -46 * scale)` (`position.y - 39.56`) — a **6.88 px** offset.
   - **Boom Arm Length & Rest Angle mismatch:** Physics treats boom as horizontal (`120.0 * s` along `cos(-_rearBoomAngleRad), -sin(-_rearBoomAngleRad)`), which actually moves the dipper joint **downward** in screen +Y when `_rearBoomAngleRad > 0` (`-120*s*sin(-x) = +120*s*sin(x)`), whereas `render()` puts dipper joint at `(-109*s, -68*s)` (**58.48 px higher** than pivot at rest) and rotates `+ _rearBoomAngleRad`, swinging the joint **upward**.
   - **Dipper & Bucket Tip divergence:** Physics sets `dipperWorldAngle = -(_rearBoomAngleRad + _rearDipperAngleRad)` and bucket offset using stale `/ 0.55` scaling (`-11.0 * (s / 0.55), 16.5 * (s / 0.55)`), whereas `render()` uses cumulative angle `_rearBoomAngleRad - (_rearDipperAngleRad - 0.65)` (divergent boom sign + `0.65 rad / 37.2°` constant offset).
4. **Missing BRAKE Control (`operator_controls_overlay.dart:739–792`):** Even though `BackhoeLoaderOperatorInput.brake` (`:16`) and deceleration logic (`backhoe_loader_component.dart:257–263`) are implemented, `_buildBackhoeLoaderControlPads()` exposes only `REV`, `FWD`, and `STAB` on the left pad — there is **no UI brake button** (`Telehandler` and `Dump Truck` both have dedicated `BRAKE` buttons).
5. **Stabilizer Toggle Flag Stuck-ON Bug (`operator_controls_overlay.dart:776–789`):**
   - `bh_btn_stab` uses `_HoldControlButton`, but its `onHoldChanged` checks `if (pressed) { bh.input.deployStabilizers = !bh.isStabilizerDeployed; bh.input.retractStabilizers = !bh.input.deployStabilizers; }` and **does nothing on release (`!pressed`)**. As a result, `deployStabilizers` or `retractStabilizers` stays permanently `true` after tapping until toggled again or `releaseAll()`. Moreover, toggling mid-motion can cause abrupt reversals. Separate hold or explicit `STAB DN` / `STAB UP` (or clean latch reset once target `0.0`/`1.0` completes) is cleaner and prevents stuck input flags.
6. **Hardcoded Ground Y Override (`backhoe_loader_component.dart:273`):** `update()` writes `position.y = groundY;` (defaulting to constant `472.0`), fighting `ConstructionWorld.update()` (`1634–1637`) whenever terrain elevation varies, and applies zero terrain grade tilt.
7. **No Deferred Asset Loading (`construction_game.dart:318–343`, `game_asset_repository.dart`, `construction_world.dart:1259–1284`):**
   - `GameAssetRepository` defines `dumpTruckAssetIds` and `telehandlerAssetIds`, but has **no `backhoeLoaderAssetIds`**.
   - `ConstructionGame.onLoad()` excludes only Dump Truck and Telehandler when deferring secondary vehicles — so all 10 Backhoe sprites are eagerly decoded into Flame's GPU cache even on Levels 1–5.
   - `ConstructionWorld.ensureVehicleAssetsReady(type)` handles only `dumpTruck` and `telehandler`, and `BackhoeLoaderComponent` lacks `activeSprites` / `applyResolvedSprites(...)`.
8. **Bundle Disk Bloat (`assets/images/vehicles/backhoe_loader/`):** **472 unused PNG files** remain on disk inside `components/` and `masters/` beyond the 17 entries in `pubspec.yaml` (`489` total files on disk).

---

## 6. Required Geometry and Pivot Information

*Do not invent final world coordinates — exact pixel anchors must be extracted directly from the approved Phase 14.1 Master and measured against `VehicleScaleConfig.backhoeLoader` (`renderScale = 0.86`, `componentWidth = 480.0`, `componentHeight = 220.0`, `frontWheelRadiusPx = 27.52`, `rearWheelRadiusPx = 37.84`, `axleOffsetsX = [-53.32, 82.56]`).*

Required structural & hydraulic joints to capture in Phase 14.1 `backhoe_loader_pivots.json` and `backhoe_loader_component_relationships.json`:

| Hierarchy Link | Anchor / Pivot Description | Mechanical / Geometric Constraint |
| --- | --- | --- |
| `FrontWheel` → `Chassis` | Front axle pin `[+82.56, -27.52]` | Tyre bottom tangent strictly at `y = 0.0`; symmetric circular center rotation (`ω = v / 27.52`) |
| `RearWheel` → `Chassis` | Rear axle pin `[-53.32, -37.84]` | Tyre bottom tangent strictly at `y = 0.0`; symmetric circular center rotation (`ω = v / 37.84`) |
| `FrontMudguard` / `RearMudguard` → `Chassis` | Fixed concentric arch clearance above front/rear tyres | Must leave clear radial gap around circular tyre lugs without intersecting moving wheel |
| `Cabin`, `Counterweight`, `Lights`, `Beacon`, `Exhaust` → `Chassis` | Fixed rigid children anchored to chassis deck/nose/roof | Seamless sill contact; roof beacon sits cleanly at cab roof apex |
| `StabilizerLeg` → `Chassis` | Rear outrigger bracket pin behind rear axle (~`-105*scale` zone) | Raised state clears ground cleanly (`y ≤ -12 px`); deployed state places stabilizer pad flat at `y = 0.0` (never piercing road) |
| `StabilizerPiston` / `StabilizerCylinder` → `Chassis` & `StabilizerLeg` | Chassis upper clevis ↔ stabilizer leg lower clevis | 2-pin look-at hydraulic linkage synchronizing cylinder barrel aim and piston stroke with deployment ratio |
| `FrontArm` → `Chassis` | Front loader tower shoulder pin (forward of cabin) | Lower elbow must maintain safe ground clearance (`≥ 18 px`) at `frontArmAngle = 0`; raises smoothly to dump height (`0..+0.70 rad`) |
| `FrontLiftCylinder` + `Piston` → `Chassis` & `FrontArm` | Lower loader frame lug ↔ mid-arm underside lug | Look-at barrel & sliding rod tracking exact arm lift angle without floating or cylinder over-travel |
| `FrontBucket` → `FrontArm` | Arm nose bucket pin (`armTip`) + tilt/crowd linkage | Neutral bucket bottom horizontal above asphalt (`y ≤ -2 px` at ground travel pose); curls (`-0.40 rad`) & dumps (`+0.50 rad`) cleanly; tip collider matches exact cutting edge |
| `RearBoom` → `Chassis` | Rear kingpost swing post bracket (aft of stabilizer bracket) | Rest pose sits **safely above asphalt (`y < -15 px`)** or transport stow angle so bucket never digs road while driving |
| `RearBoomCylinder` + `Piston` → `Kingpost` & `RearBoom` | Kingpost clevis ↔ boom spine clevis | Synchronized hydraulic extension during rear boom lift/lower (`-0.50..+0.60 rad`) |
| `RearDipper` → `RearBoom` | Outer boom head pin (`boomTip`) | Articulation (`0.20..1.20 rad`); exact trigonometric match between Flame child node transform and `computeRearBucketTipWorld()` |
| `RearDipperCylinder` + `Piston` → `RearBoom` & `RearDipper` | Boom upper lug ↔ dipper top horn | Look-at hydraulic articulation across dipper swing |
| `RearBucket` → `RearDipper` | Dipper lower nose pin (`dipperTip`) | Curl (`-0.60 rad`) to dig / dump (`+0.70 rad`); tip collision box centered strictly on rendered tooth tip |
| `RearBucketCylinder` + `Piston` → `RearDipper` & `RearBucket` (or link) | Upper dipper bracket ↔ bucket H-link / horn | Look-at hydraulic extension matching bucket curl/dump |

---

## 7. Required Animation & Control Systems

### 7.1 Required Independent Animations
1. **Driving & Braking:** Smooth acceleration/deceleration, forward/reverse clamping within world bounds, working hydraulic brake (`REV` / `FWD` / `BRAKE`), proportional asymmetric rotation of rear (`r = 37.84 px`) and front (`r = 27.52 px`) circular tyres without sliding.
2. **Stabilizers & Drive Interlock:** Independent deploy/retract animation pivoting stabilizer leg + pad from transport clear height down to `y = 0` ground contact with hydraulic piston extension; driving stays locked while stabilizers are deployed (`> 50%`), stopping residual velocity safely.
3. **Front Loader Operations:** Independent arm raise/lower with live lift hydraulic cylinder/piston tracking, independent bucket curl/dump with tilt linkage, rendered scooped soil inside the front bucket frame (replacing plain brown rectangle if styled/clipped cleanly), real terrain scooping & disposal-pad dumping.
4. **Rear Excavator Operations:** Independent boom up/down, dipper extend/retract, and bucket dig/dump with all three rear hydraulic cylinder/piston pairs tracking pin-to-pin every frame; real trench excavation requiring stabilizer deployment and discharge dumping.

### 7.2 Required Control Fixes (`operator_controls_overlay.dart`)
- **Add dedicated `BRAKE` button** (`bh_btn_brake`) to the left drive pad (`REV` | `FWD` | `BRAKE`), wired strictly as hold-on-press / clear-on-release (`bh.input.brake = pressed`).
- **Replace buggy latching `bh_btn_stab`** (which currently leaves `deployStabilizers` / `retractStabilizers` stuck `true` forever on release) with clean press-and-hold **`STAB DN`** / **`STAB UP`** controls (or a non-stuck toggle trigger that resets active flags once target deploy `1.0` / `0.0` is reached), guaranteeing zero lingering input state on pointer release/cancel/unmount.
- Preserve all existing front/rear hold pads (`F-UP`, `F-DN`, `F-CRL`, `F-DUMP`, `R-UP`, `R-DN`, `R-EXT`, `R-RET`, `R-DIG`, `R-DMP`) and keep pad footprint compact so it never covers the Backhoe at rest or while digging.

---

## 8. Level 6 Isolation Verification

Audit results for Campaign Level 6 (`mission06BackhoeLoaderSite`, `missionId: 'backhoe_site_06'`, index `5` in `MissionRegistry.eightLevelCampaignMissions()`):

| Isolation Criterion | Current Status | Gap / Action for Future Phase |
| --- | --- | --- |
| **Dedicated Mission Slot** | **PASS** — Level 6 is dedicated to Backhoe Loader (`mission06BackhoeLoaderSite`); Levels 1–3 use Excavator, Level 4 Dump Truck, Level 5 Telehandler, Levels 7–8 Heavy Haul / Crane (`construction_world.dart:1169–1184`). | Keep `mission06BackhoeLoaderSite` objectives (`m6_obj_1_stabilizers` → `m6_obj_2_rear_excavate` → `m6_obj_3_front_scoop` → `m6_obj_4_dump_disposal`) intact and unaffected. |
| **Exclusive Visibility During Level 6** | **PASS (visibility only)** — `VehicleManager.selectVehicle(VehicleType.backhoeLoader)` sets `isVisible = false` on Excavator, Dump Truck, Telehandler, Heavy Haul, and Mobile Crane (`vehicle_manager.dart:103–110`). Operator Mode pill locks out cycling on Level 6 (`construction_world.dart:1233–1256`). | Maintain exclusive single-vehicle visibility; do not allow Excavator/Dump Truck/Telehandler to bleed into Level 6 in Operator Mode. |
| **Simultaneous Mounting Overhead** | **PARTIAL GAP** — `ConstructionWorld.onLoad()` instantiates and `add()`s **all 6 vehicle components** upfront (`:1084–1135`) before hiding inactive ones. | Keep `backhoeLoader` API-compatible cleanly while ensuring inactive vehicles render zero trees (`renderTree` guard) and release all inputs when switched. |
| **On-Demand Asset Preloading** | **FAIL (missing exclusion)** — `ConstructionGame.onLoad()` (`:324–342`) only defers `dumpTruckAssetIds` and `telehandlerAssetIds`. Backhoe assets are always eagerly decoded at boot! Also `ConstructionWorld.ensureVehicleAssetsReady()` (`:1259–1284`) omits `VehicleType.backhoeLoader`. | Add `GameAssetRepository.backhoeLoaderAssetIds`, exclude on boot unless Level 6 / Backhoe is active, and implement `ensureVehicleAssetsReady(VehicleType.backhoeLoader)` + `applyResolvedSprites(...)` matching Telehandler Level 5. |
| **Levels 1–5 Frozen** | **PASS (untouched)** — Zero modifications performed on Excavator (Levels 1–3), Dump Truck (Level 4), or Telehandler (Level 5). | Protect Telehandler (`PHASE 13.2`), Dump Truck (`PHASE 12`), and Excavator files strictly during Phase 14.2. |

---

## 9. Asset Processor Work Required (`Phase 14.1`)

Before any Flutter changes begin, execute **Phase 14.1 — Backhoe Loader Master Artwork & Modular Sprite Generation** exclusively inside `C:\Users\sk\Desktop\construction_asset_processor`:

1. **Preserve Originals:** Never delete, overwrite, or modify the existing 466 cutouts, 23 sheet masters, or Downloads files; preserve approved rear wheel (`378×377`) and front wheel (`285×285`) byte-identically (after verifying visual rim-hub compatibility).
2. **Generate Complete Orthographic Master:** Create one complete 2D side-elevation Backhoe Loader facing RIGHT (`backhoe_loader_master_reference.png`) under `output/prepared_sprites/backhoe_loader_phase14/masters/` (or clean Phase 14 directory avoiding collisions with legacy `cutouts/`) with safe margins, pure transparent RGBA background, flat lateral tyres, slim side-view cabin glazing, front loader assembly (rightward), rear backhoe boom/dipper/bucket (leftward, stowed/clear above asphalt), visible stabilizer arm, and hydraulic cylinders — pass visual inspection first!
3. **Generate Clean Isolated Modular Sprites from Master:** Extract/generate isolated RGBA sprites (zero haloes, zero baked shadows, zero clipped edges, exact master palette & proportions) organized into `body/`, `cabin/`, `wheels/`, `mudguards/`, `front_loader/`, `rear_excavator/`, `hydraulics/`, `stabilizers/`, `details/`.
4. **Emit Traceable Metadata & QA Previews:** Produce `backhoe_loader_asset_manifest.json`, `backhoe_loader_pivots.json`, `backhoe_loader_component_relationships.json`, `backhoe_loader_asset_audit_report.md`, plus master/modular contact sheets and a pixel-accurate assembled composite check verifying every joint and cylinder pin alignment.
5. **Gate:** Stop for user visual approval before transferring sprites to Flutter.

---

## 10. Recommended Implementation Sequence & Future Files

### Recommended Sequence
1. **Phase 14.1 (Asset Processor Only):** Master reference generation & review → modular component isolation → pivot/relationship JSON generation → assembled preview verification & approval.
2. **Phase 14.2A (Asset Transfer & Repository):** Remove legacy bloated `assets/images/vehicles/backhoe_loader/components/` PNGs only after clean replacement transfer (keeping approved wheels byte-identical with SHA-256 checks), copy approved Phase 14.1 sprites into categorized `assets/images/vehicles/backhoe_loader/{body,cabin,wheels,mudguards,front_loader,rear_excavator,hydraulics,stabilizers,details}/`, update `pubspec.yaml`, register new IDs + `backhoeLoaderAssetIds` set in `GameAssetRepository`.
3. **Phase 14.2B (Modular Flame Architecture):** Create `backhoe_loader_geometry.dart` & `backhoe_loader_parts.dart` matching `telehandler_geometry.dart` / `telehandler_parts.dart` pattern; refactor `backhoe_loader_component.dart` to hierarchical child sprites (`Chassis → Cabin / Mudguards / Counterweight / Details / Wheels`, `FrontArm → FrontBucket + FrontHydraulics`, `RearBoom → RearDipper → RearBucket + RearHydraulics`, `Stabilizer + Cylinder/Piston`); unify world-tip collision math (`computeFrontBucketTipWorld`, `computeRearBucketTipWorld`) directly with actual child transforms; ensure `position.y` cooperates cleanly with terrain support height and ground clearance at rest.
4. **Phase 14.2C (Deferred Preloading & Controls):** Wire `backhoeLoaderAssetIds` exclusion in `ConstructionGame.onLoad()` and on-demand `ensureVehicleAssetsReady(VehicleType.backhoeLoader)` + `applyResolvedSprites(...)` in `ConstructionWorld`; add `bh_btn_brake` and fix `bh_btn_stab` sticky flags in `operator_controls_overlay.dart`.
5. **Phase 14.2D (Regression Tests & Physical Device QA):** Update outdated legacy filename assertions cleanly, add modular hierarchy/hydraulic/articulation/deferred-preload/control-release tests, run full `flutter analyze` and `flutter test -r expanded`, and validate gameplay/screenshots on physical **RMX5110 (Android 16 / API 36)**.

### Exact Files Requiring Modification in Future Phases

#### Phase 14.1 (`C:\Users\sk\Desktop\construction_asset_processor` — New Output Package)
- `output/prepared_sprites/backhoe_loader/` (new organized Phase 14.1 subdirectories: `masters/`, `body/`, `cabin/`, `wheels/`, `mudguards/`, `front_loader/`, `rear_excavator/`, `hydraulics/`, `stabilizers/`, `details/`, `metadata/`, `previews/`)
- Metadata deliverables: `backhoe_loader_master_reference.png`, `backhoe_loader_asset_manifest.json`, `backhoe_loader_pivots.json`, `backhoe_loader_component_relationships.json`, `backhoe_loader_asset_audit_report.md`, contact sheets, and assembled preview.

#### Phase 14.2 (`C:\Users\sk\Desktop\ashrafprojects\construction_simulator`)
- **Assets & Manifest:**
  - `assets/images/vehicles/backhoe_loader/...` *(replace monolithic raw cutout dump with approved Phase 14.1 categorized sprites)*
  - `assets/metadata/vehicles/backhoe_loader/backhoe_loader_manifest.json`
  - `pubspec.yaml` *(lines 70–86 + any new subdirectories)*
- **Source Code:**
  - `lib/data/repositories/game_asset_repository.dart` *(new IDs, `backhoeLoaderAssetIds` set, SHA-256/dimension metadata, retire old `idBackhoe*` mappings)*
  - `lib/game/components/vehicles/backhoe_loader/backhoe_loader_geometry.dart` *(new — documented dimensions, rest angles, pivots & hydraulic anchors)*
  - `lib/game/components/vehicles/backhoe_loader/backhoe_loader_parts.dart` *(new — independent `PositionComponent`/`SpriteComponent` tree & 2-pin hydraulic look-at updaters)*
  - `lib/game/components/vehicles/backhoe_loader/backhoe_loader_component.dart` *(refactor monolithic `render()`, add `activeSprites` + `applyResolvedSprites()`, fix `computeRearBucketTipWorld()` alignment & resting clearance)*
  - `lib/game/components/vehicles/backhoe_loader/backhoe_loader_operator_input.dart` *(verify input flags/clean release)*
  - `lib/game/components/vehicles/vehicle_scale_config.dart` *(verify/calibrate `VehicleScaleConfig.backhoeLoader` if unified master wheelbase/dimensions require tuning)*
  - `lib/game/world/construction_world.dart` *(`_resolveBackhoeLoaderSprites()`, `ensureVehicleAssetsReady(VehicleType.backhoeLoader)`, terrain `groundY` sync)*
  - `lib/game/construction_game.dart` *(exclude `GameAssetRepository.backhoeLoaderAssetIds` unless Level 6/Backhoe is active)*
  - `lib/game/components/ui/operator_controls_overlay.dart` *(add `bh_btn_brake`, fix `bh_btn_stab` sticky flags)*
- **Tests:**
  - `test/phase4_3_vehicle_asset_mapping_test.dart`
  - `test/level6_backhoe_loader_test.dart`
  - `test/phase4_4_vehicle_scale_calibration_test.dart`
  - `test/phase4_end_to_end_audit_test.dart`
  - *(Plus dedicated modular Backhoe Loader test suite for hierarchy, hydraulics, deferred asset loading, and Level 6 mission verification; Levels 1–5 tests remain untouched and green.)*
