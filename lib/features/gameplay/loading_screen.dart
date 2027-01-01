import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../game/components/vehicles/vehicle_registry.dart';
import '../../game/construction_game.dart';
import '../home/industrial_theme.dart';

/// Loading screen driven by real world & asset readiness (no fake percentages).
class LoadingScreen extends StatefulWidget {
  const LoadingScreen({
    required this.game,
    required this.onReady,
    this.targetMissionId,
    this.onBack,
    super.key,
  });

  final ConstructionGame game;
  final String? targetMissionId;
  final VoidCallback onReady;
  final VoidCallback? onBack;

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

enum _LoadingPhase {
  initializing,
  loadingAssets,
  ready,
  recoverableError,
  criticalError,
}

class _LoadingScreenState extends State<LoadingScreen> {
  _LoadingPhase _phase = _LoadingPhase.initializing;
  String _statusLabel = 'Initializing construction site...';
  String? _errorMessage;
  bool _completed = false;
  bool _inFlight = false;

  @override
  void initState() {
    super.initState();
    unawaited(_prepareAndEnter());
  }

  Future<void> _prepareAndEnter() async {
    if (_inFlight || _completed) return;
    _inFlight = true;
    if (mounted && _errorMessage != null) {
      setState(() {
        _errorMessage = null;
        _phase = _LoadingPhase.initializing;
        _statusLabel = 'Retrying asset preparation...';
      });
    }
    try {
      if (widget.game.world.isReady) {
        await widget.game.world.readyFuture;
        if (!mounted) return;
      }

      final missionId = widget.targetMissionId;
      if (missionId != null &&
          widget.game.campaignManager.selectedMissionId != missionId) {
        setState(() {
          _phase = _LoadingPhase.initializing;
          _statusLabel = 'Preparing mission & vehicle...';
        });
        widget.game.campaignManager.selectMission(
          missionId,
          openBriefingPanel: true,
        );
      }

      if (mounted) {
        setState(() {
          _phase = _LoadingPhase.loadingAssets;
          _statusLabel = 'Loading vehicle & site assets...';
        });
      }
      if (widget.game.world.isMounted) {
        final activeType = widget.game.world.vehicleManager.activeVehicleType;
        await widget.game.world.ensureVehicleAssetsReady(activeType);
      }
      await widget.game.environmentV21PreloadFuture;
    } catch (error) {
      _inFlight = false;
      if (mounted) {
        final isCritical = error is Error && error is! StateError;
        setState(() {
          _phase = isCritical
              ? _LoadingPhase.criticalError
              : _LoadingPhase.recoverableError;
          _errorMessage = 'Failed to load required site assets: $error';
        });
      }
      return;
    }

    _inFlight = false;
    if (!mounted || _completed) return;
    _phase = _LoadingPhase.ready;
    _completed = true;
    widget.onReady();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: IndustrialPalette.bgPrimary,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxHeight < 420;
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Padding(
                      padding: EdgeInsets.all(compact ? 12 : 24),
                      child: ValueListenableBuilder(
                valueListenable: widget.game.campaignUiNotifier,
                builder: (context, ui, _) {
                  final mission =
                      (widget.targetMissionId != null
                          ? ui.config.registry.findById(widget.targetMissionId!)
                          : null) ??
                      ui.config.registry.findById(ui.selectedMissionId);
                  final vehicleName = mission == null
                      ? 'Excavator'
                      : VehicleRegistry.definitionForType(
                          mission.resolvedAssignedVehicle,
                        ).displayName;

                  return Container(
                    padding: const EdgeInsets.all(20),
                    decoration: IndustrialTokens.panelDecoration(
                      color: IndustrialPalette.surfaceSecondary,
                      borderColor: IndustrialPalette.constructionOrange,
                      borderWidth: 1.4,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'CONSTRUCTION SIMULATOR',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: IndustrialPalette.constructionOrange,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.4,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (mission != null) ...[
                          Text(
                            mission.title,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: IndustrialPalette.textPrimary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Assigned Machine: $vehicleName',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: IndustrialPalette.textSecondary,
                              fontSize: 11.5,
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                        if (_errorMessage != null) ...[
                          Text(
                            _errorMessage!,
                            key: const ValueKey('loading_error_text'),
                            textAlign: TextAlign.center,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: IndustrialPalette.statusDanger,
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (widget.onBack != null) ...[
                                OutlinedButton(
                                  key: const ValueKey('loading_btn_back'),
                                  onPressed: widget.onBack,
                                  child: const Text('BACK'),
                                ),
                                if (_phase == _LoadingPhase.recoverableError)
                                  const SizedBox(width: 10),
                              ],
                              if (_phase == _LoadingPhase.recoverableError)
                                FilledButton(
                                  key: const ValueKey('loading_btn_retry'),
                                  style: FilledButton.styleFrom(
                                    backgroundColor:
                                        IndustrialPalette.constructionOrange,
                                    foregroundColor: Colors.black,
                                  ),
                                  onPressed: _prepareAndEnter,
                                  child: const Text('RETRY'),
                                ),
                            ],
                          ),
                        ] else ...[
                          const Center(
                            child: _MiniExcavatorLoader(
                              key: ValueKey('loading_excavator_anim'),
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'LOADING GAME...',
                            key: ValueKey('loading_heading_text'),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: IndustrialPalette.constructionOrange,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.1,
                              fontFamily: 'monospace',
                            ),
                          ),
                          const SizedBox(height: 8),
                          ValueListenableBuilder<double?>(
                            valueListenable:
                                widget.game.loadingProgressNotifier,
                            builder: (context, progress, _) {
                              return ClipRRect(
                                borderRadius: BorderRadius.circular(2),
                                child: LinearProgressIndicator(
                                  value: progress,
                                  minHeight: 6,
                                  backgroundColor: IndustrialPalette.bgPrimary,
                                  valueColor:
                                      const AlwaysStoppedAnimation<Color>(
                                        IndustrialPalette.constructionOrange,
                                      ),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _statusLabel,
                            key: const ValueKey('loading_status_text'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: IndustrialPalette.textSecondary,
                              fontSize: 10.5,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  },
),
      ),
    );
  }
}

/// Compact animated mini-excavator icon shown while site assets load.
class _MiniExcavatorLoader extends StatefulWidget {
  const _MiniExcavatorLoader({super.key});

  @override
  State<_MiniExcavatorLoader> createState() => _MiniExcavatorLoaderState();
}

class _MiniExcavatorLoaderState extends State<_MiniExcavatorLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 64,
      height: 40,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return CustomPaint(
            painter: _MiniExcavatorPainter(phase: _controller.value),
          );
        },
      ),
    );
  }
}

class _MiniExcavatorPainter extends CustomPainter {
  const _MiniExcavatorPainter({required this.phase});

  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final swing = math.sin(phase * 2 * math.pi);
    final bodyPaint = Paint()..color = IndustrialPalette.constructionOrange;
    final darkPaint = Paint()..color = const Color(0xFF1F2733);
    final glassPaint = Paint()..color = const Color(0xFF8FD3F4);
    final armPaint = Paint()
      ..color = IndustrialPalette.constructionOrange
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // Track undercarriage
    final trackRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(8, size.height - 11, 28, 7),
      const Radius.circular(3.5),
    );
    canvas.drawRRect(trackRect, darkPaint);
    canvas.drawRRect(
      trackRect.deflate(1.4),
      Paint()
        ..color = const Color(0xFF475569)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    // Upper house & cab
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(10, size.height - 21, 18, 10),
        const Radius.circular(2),
      ),
      bodyPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(20, size.height - 28, 10, 9),
        const Radius.circular(2),
      ),
      bodyPaint,
    );
    canvas.drawRect(Rect.fromLTWH(22, size.height - 26, 6, 5), glassPaint);

    // Articulated boom -> stick -> bucket
    final boomBase = Offset(29, size.height - 19);
    final boomAngle = -0.68 + 0.16 * swing;
    final boomTip = boomBase +
        Offset(math.cos(boomAngle) * 16, math.sin(boomAngle) * 16);
    canvas.drawLine(boomBase, boomTip, armPaint);

    final stickAngle = 0.85 + 0.35 * swing;
    final stickTip = boomTip +
        Offset(math.cos(stickAngle) * 12, math.sin(stickAngle) * 12);
    canvas.drawLine(boomTip, stickTip, armPaint..strokeWidth = 2.6);

    // Bucket
    final bucketAngle = stickAngle + 0.7 + 0.25 * swing;
    final bucketPath = Path()
      ..moveTo(stickTip.dx, stickTip.dy)
      ..lineTo(
        stickTip.dx + math.cos(bucketAngle) * 6,
        stickTip.dy + math.sin(bucketAngle) * 6,
      )
      ..lineTo(
        stickTip.dx + math.cos(bucketAngle + 0.9) * 5,
        stickTip.dy + math.sin(bucketAngle + 0.9) * 5,
      )
      ..close();
    canvas.drawPath(bucketPath, darkPaint);
  }

  @override
  bool shouldRepaint(covariant _MiniExcavatorPainter oldDelegate) =>
      oldDelegate.phase != phase;
}
