import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Isolated Stage 20.0 visual design & controller prototypes (non-production).
///
/// Renders representative 2392x1080 (@ 3.0 DPR = 797.33 x 360 dp RMX5110 viewport)
/// and 1280x720 prototypes without touching any production code or save data.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 20.0 — Isolated Visual & Controller Prototypes', () {
    testWidgets('Render Stage 20.0 prototypes at RMX5110 (797x360 dp @ 3.0 DPR) and 1280x720', (tester) async {
      final outDir = Directory('verification/stage20_0');
      if (!outDir.existsSync()) {
        outDir.createSync(recursive: true);
      }

      Future<void> capture(
        String filename,
        Size logicalSize,
        double dpr,
        Widget child,
      ) async {
        tester.view.physicalSize = logicalSize * dpr;
        tester.view.devicePixelRatio = dpr;
        final key = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            home: MediaQuery(
              data: MediaQueryData(size: logicalSize, devicePixelRatio: dpr),
              child: RepaintBoundary(key: key, child: child),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);

        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final bytes = await tester.runAsync(() async {
          final img = await boundary.toImage(pixelRatio: dpr);
          final data = await img.toByteData(format: ui.ImageByteFormat.png);
          img.dispose();
          return data;
        });
        File('verification/stage20_0/$filename')
            .writeAsBytesSync(bytes!.buffer.asUint8List());
      }

      const rmxLogical = Size(2392 / 3.0, 1080 / 3.0);

      // 1. Main Menu Prototype (RMX5110)
      await capture(
        'proto_01_main_menu_rmx5110.png',
        rmxLogical,
        3.0,
        const _ProtoMainMenu(),
      );

      // 2. Vehicle Garage Prototype (RMX5110 — PLAY always visible without scroll)
      await capture(
        'proto_02_garage_rmx5110.png',
        rmxLogical,
        3.0,
        const _ProtoGarage(),
      );

      // 3. Gameplay HUD + Excavator Virtual Joystick Controller (RMX5110 — MENU never overlapped)
      await capture(
        'proto_03_gameplay_excavator_rmx5110.png',
        rmxLogical,
        3.0,
        const _ProtoGameplayExcavator(),
      );

      // 4. Mobile Crane Virtual Joystick + Winch/Slew Controller (RMX5110)
      await capture(
        'proto_04_controller_crane_rmx5110.png',
        rmxLogical,
        3.0,
        const _ProtoGameplayCrane(),
      );

      // 5. Compact Pause Overlay Prototype (RMX5110 — zero edge clipping)
      await capture(
        'proto_05_pause_rmx5110.png',
        rmxLogical,
        3.0,
        const _ProtoPauseOverlay(),
      );

      // 6. Standard HD 1280x720 Gameplay HUD + Controller check
      await capture(
        'proto_06_gameplay_excavator_1280x720.png',
        const Size(1280, 720),
        1.0,
        const _ProtoGameplayExcavator(),
      );

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  });
}

class _P20 {
  static const bg = Color(0xFF0B0E12);
  static const surface = Color(0xCC141A22);
  static const glass = Color(0x99121820);
  static const hairline = Color(0xFF283240);
  static const orange = Color(0xFFF57C00);
  static const orangeSoft = Color(0x33F57C00);
  static const textPrimary = Color(0xFFF2F5F8);
  static const textMuted = Color(0xFF8C9BAE);
}

class _ProtoMainMenu extends StatelessWidget {
  const _ProtoMainMenu();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _P20.bg,
      body: Stack(
        children: [
          // Full-bleed industrial hangar backdrop
          Positioned.fill(
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0.25, 0.0),
                  radius: 1.1,
                  colors: [Color(0xFF1A2430), Color(0xFF0B0E12)],
                ),
              ),
            ),
          ),
          // Center-right vehicle silhouette stage
          Positioned(
            right: 40,
            top: 56,
            bottom: 48,
            left: 250,
            child: Center(
              child: Image.asset(
                'assets/images/excavator/excavator_custom_manual_name.png',
                fit: BoxFit.contain,
              ),
            ),
          ),
          // Slim top bar
          Positioned(
            top: 12,
            left: 20,
            right: 20,
            child: Row(
              children: [
                const Text(
                  'CONSTRUCTION SIMULATOR',
                  style: TextStyle(
                    color: _P20.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.4,
                  ),
                ),
                const Spacer(),
                _TelemetryChip(label: 'MISSIONS', value: '0 / 30'),
                const SizedBox(width: 8),
                _TelemetryChip(
                  label: 'WALLET',
                  value: '500 CR',
                  accent: _P20.orange,
                ),
                const SizedBox(width: 8),
                _IconPill(icon: Icons.tune),
              ],
            ),
          ),
          // Clean left action rail (no card clutter)
          Positioned(
            left: 20,
            bottom: 22,
            width: 268,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                _FlatAction(
                  label: 'CAMPAIGN',
                  sub: '30 MISSIONS READY',
                  primary: true,
                  icon: Icons.play_arrow_rounded,
                ),
                const SizedBox(height: 8),
                _FlatAction(
                  label: 'FLEET GARAGE',
                  sub: '5 ACTIVE MACHINES',
                  icon: Icons.precision_manufacturing_outlined,
                ),
                const SizedBox(height: 8),
                _FlatAction(
                  label: 'SETTINGS',
                  sub: 'CONTROLS • AUDIO • HUD',
                  icon: Icons.settings_outlined,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProtoGarage extends StatelessWidget {
  const _ProtoGarage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _P20.bg,
      body: Column(
        children: [
          // Slim header
          Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: _P20.hairline)),
            ),
            child: Row(
              children: [
                const Icon(Icons.arrow_back, color: _P20.textPrimary, size: 18),
                const SizedBox(width: 10),
                const Text(
                  'FLEET GARAGE',
                  style: TextStyle(
                    color: _P20.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                  ),
                ),
                const Spacer(),
                _TelemetryChip(label: 'ACTIVE FLEET', value: '5 UNITS'),
              ],
            ),
          ),
          Expanded(
            child: Row(
              children: [
                // Left fleet rail
                Container(
                  width: 210,
                  decoration: const BoxDecoration(
                    color: _P20.surface,
                    border: Border(right: BorderSide(color: _P20.hairline)),
                  ),
                  child: ListView(
                    padding: const EdgeInsets.all(8),
                    children: const [
                      _FleetRow('Hydraulic Excavator', 'EXCAVATION', true),
                      _FleetRow('Articulated Dump Truck', 'HAULING', false),
                      _FleetRow('Telescopic Handler', 'LIFTING', false),
                      _FleetRow('Heavy Haul & Lowboy', 'TRANSPORT', false),
                      _FleetRow('Mobile Crane', 'HEAVY LIFT', false),
                    ],
                  ),
                ),
                // Center-right full showcase + pinned bottom bar with PLAY always visible
                Expanded(
                  child: Column(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Image.asset(
                            'assets/images/excavator/excavator_custom_manual_name.png',
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        decoration: const BoxDecoration(
                          color: _P20.surface,
                          border: Border(top: BorderSide(color: _P20.hairline)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: const [
                                  _TelemetryChip(label: 'ENGINE', value: '1/5'),
                                  _TelemetryChip(label: 'HYD', value: '1/5'),
                                  _TelemetryChip(label: 'JOBS', value: '9'),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: _P20.orange,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'DEPLOY MISSION',
                                style: TextStyle(
                                  color: Colors.black,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProtoGameplayExcavator extends StatelessWidget {
  const _ProtoGameplayExcavator();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF8DB6D8),
      body: Stack(
        children: [
          // Simulated sky + ground horizon
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 110,
            child: Container(color: const Color(0xFF5D4632)),
          ),
          // Unobstructed center vehicle
          Center(
            child: SizedBox(
              height: 150,
              child: Image.asset(
                'assets/images/excavator/excavator_custom_manual_name.png',
                fit: BoxFit.contain,
              ),
            ),
          ),
          // Top non-overlapping bar: MENU pinned left, Objective center, Toggles right
          Positioned(
            top: 8,
            left: 12,
            right: 12,
            child: Row(
              children: [
                _GlassButton(icon: Icons.menu, label: 'MENU'),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: _P20.glass,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: _P20.hairline),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.flag, size: 12, color: _P20.orange),
                        SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'M01 FOUNDATION • EXCAVATE PIT (42%)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: _P20.textPrimary,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _GlassButton(icon: Icons.videocam, label: 'CAM'),
                const SizedBox(width: 6),
                _GlassButton(icon: Icons.build, label: 'EQUIP'),
              ],
            ),
          ),
          // Left Zone: Large Virtual Drive Joystick + Telemetry
          const Positioned(
            left: 16,
            bottom: 14,
            child: _VirtualJoystick(
              label: 'DRIVE',
              xLabel: 'REV / FWD',
              size: 112,
              horizontalOnly: true,
            ),
          ),
          // Right Zone: 2-Axis Boom/Stick Virtual Joystick + Compact Action Strip
          Positioned(
            right: 16,
            bottom: 14,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _MiniPadRow(left: 'SLEW L', right: 'SLEW R'),
                    const SizedBox(height: 6),
                    _MiniPadRow(left: 'BKT OPN', right: 'BKT CRL'),
                    const SizedBox(height: 6),
                    _MiniPadRow(
                      left: 'DIG',
                      right: 'DUMP',
                      accent: _P20.orange,
                    ),
                  ],
                ),
                const SizedBox(width: 10),
                const _VirtualJoystick(
                  label: 'BOOM / STICK',
                  xLabel: 'EXT / RET',
                  yLabel: 'UP / DN',
                  size: 112,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProtoGameplayCrane extends StatelessWidget {
  const _ProtoGameplayCrane();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF141B23),
      body: Stack(
        children: [
          Positioned(
            top: 8,
            left: 12,
            right: 12,
            child: Row(
              children: [
                _GlassButton(icon: Icons.menu, label: 'MENU'),
                const SizedBox(width: 8),
                const Expanded(
                  child: _TelemetryChip(
                    label: 'MOBILE CRANE',
                    value: 'LIFT & PLACE STEEL BEAM',
                    accent: _P20.orange,
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            left: 16,
            bottom: 14,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                const _VirtualJoystick(
                  label: 'CARRIER',
                  xLabel: 'REV / FWD',
                  size: 108,
                  horizontalOnly: true,
                ),
                const SizedBox(width: 8),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    _MiniPad(label: 'BRAKE'),
                    SizedBox(height: 6),
                    _MiniPad(label: 'STAB ON', accent: _P20.orange),
                  ],
                ),
              ],
            ),
          ),
          Positioned(
            right: 16,
            bottom: 14,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _MiniPadRow(left: 'ROT L', right: 'ROT R'),
                    const SizedBox(height: 6),
                    _MiniPadRow(left: 'HOOK UP', right: 'HOOK DN'),
                    const SizedBox(height: 6),
                    const _MiniPad(label: 'ATTACH / RELEASE', accent: _P20.orange),
                  ],
                ),
                const SizedBox(width: 10),
                const _VirtualJoystick(
                  label: 'BOOM / EXT',
                  xLabel: 'EXT / RET',
                  yLabel: 'UP / DN',
                  size: 108,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProtoPauseOverlay extends StatelessWidget {
  const _ProtoPauseOverlay();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xAA070A0E),
      body: Center(
        child: Container(
          width: 340,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          decoration: BoxDecoration(
            color: _P20.surface,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: _P20.orange, width: 1.2),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'PAUSED',
                    style: TextStyle(
                      color: _P20.orange,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.2,
                    ),
                  ),
                  Text(
                    'M06 • 0%',
                    style: TextStyle(
                      color: _P20.textMuted,
                      fontSize: 10,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: _P20.orange,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text(
                  'RESUME',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.black,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              const Row(
                children: [
                  Expanded(child: _MiniPad(label: 'RESTART')),
                  SizedBox(width: 6),
                  Expanded(child: _MiniPad(label: 'SETTINGS')),
                ],
              ),
              const SizedBox(height: 6),
              const Row(
                children: [
                  Expanded(child: _MiniPad(label: 'CAMPAIGN')),
                  SizedBox(width: 6),
                  Expanded(child: _MiniPad(label: 'HOME')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TelemetryChip extends StatelessWidget {
  const _TelemetryChip({
    required this.label,
    required this.value,
    this.accent = _P20.textPrimary,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: _P20.glass,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: _P20.hairline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$label ',
            style: const TextStyle(
              color: _P20.textMuted,
              fontSize: 9,
              fontFamily: 'monospace',
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: accent,
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }
}

class _IconPill extends StatelessWidget {
  const _IconPill({required this.icon});
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: _P20.glass,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: _P20.hairline),
      ),
      child: Icon(icon, size: 15, color: _P20.textPrimary),
    );
  }
}

class _FlatAction extends StatelessWidget {
  const _FlatAction({
    required this.label,
    required this.sub,
    required this.icon,
    this.primary = false,
  });

  final String label;
  final String sub;
  final IconData icon;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: primary ? _P20.orange : _P20.glass,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: primary ? _P20.orange : _P20.hairline),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            size: 16,
            color: primary ? Colors.black : _P20.orange,
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: primary ? Colors.black : _P20.textPrimary,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                sub,
                style: TextStyle(
                  color: primary ? Colors.black87 : _P20.textMuted,
                  fontSize: 8.5,
                  fontFamily: 'monospace',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FleetRow extends StatelessWidget {
  const _FleetRow(this.name, this.role, this.selected);
  final String name;
  final String role;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: selected ? _P20.orangeSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: selected ? _P20.orange : _P20.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: selected ? _P20.orange : _P20.textPrimary,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            role,
            style: const TextStyle(
              color: _P20.textMuted,
              fontSize: 8,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassButton extends StatelessWidget {
  const _GlassButton({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: _P20.glass,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: _P20.hairline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: _P20.orange),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              color: _P20.textPrimary,
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }
}

class _VirtualJoystick extends StatelessWidget {
  const _VirtualJoystick({
    required this.label,
    required this.xLabel,
    this.yLabel,
    required this.size,
    this.horizontalOnly = false,
  });

  final String label;
  final String xLabel;
  final String? yLabel;
  final double size;
  final bool horizontalOnly;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _P20.glass,
            border: Border.all(color: _P20.hairline, width: 1.5),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: size * 0.72,
                height: horizontalOnly ? 2 : size * 0.72,
                decoration: BoxDecoration(
                  shape: horizontalOnly ? BoxShape.rectangle : BoxShape.circle,
                  border: Border.all(color: _P20.orange.withAlpha(70)),
                ),
              ),
              Container(
                width: size * 0.36,
                height: size * 0.36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _P20.orange.withAlpha(210),
                  border: Border.all(color: Colors.white54, width: 1.2),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(
          yLabel == null ? '$label ($xLabel)' : '$label ($yLabel • $xLabel)',
          style: const TextStyle(
            color: _P20.textPrimary,
            fontSize: 8,
            fontWeight: FontWeight.w700,
            fontFamily: 'monospace',
          ),
        ),
      ],
    );
  }
}

class _MiniPadRow extends StatelessWidget {
  const _MiniPadRow({
    required this.left,
    required this.right,
    this.accent = _P20.textPrimary,
  });

  final String left;
  final String right;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _MiniPad(label: left, accent: accent),
        const SizedBox(width: 4),
        _MiniPad(label: right, accent: accent),
      ],
    );
  }
}

class _MiniPad extends StatelessWidget {
  const _MiniPad({required this.label, this.accent = _P20.textPrimary});
  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: BoxDecoration(
        color: _P20.glass,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: accent == _P20.orange ? _P20.orange : _P20.hairline,
        ),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: accent,
          fontSize: 8.5,
          fontWeight: FontWeight.w800,
          fontFamily: 'monospace',
        ),
      ),
    );
  }
}
