import 'package:flutter/material.dart';
import '../../../core/config/game_config.dart';
import '../../../systems/input/excavator_operator_input.dart';
import '../../construction_game.dart';

/// Responsive landscape touchscreen operator interface kept fixed on screen.
///
/// Left side: press-and-hold Forward / Reverse locomotion pads.
/// Right side: press-and-hold Cabin, Boom, Stick, and Bucket controls.
/// Top-right: Reset Pose, Camera Follow toggle, and Operator / Dev Debug mode switch.
class OperatorControlsOverlayWidget extends StatelessWidget {
  const OperatorControlsOverlayWidget({
    required this.game,
    super.key,
  });

  final ConstructionGame game;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: ValueListenableBuilder<GameConfig>(
            valueListenable: game.configNotifier,
            builder: (context, config, _) {
              return Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildTopModeBar(config),
                  _buildBottomControlPads(),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildTopModeBar(GameConfig config) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        _ActionPillButton(
          key: const ValueKey('op_btn_reset_pose'),
          icon: Icons.restart_alt,
          label: 'RESET',
          isActive: false,
          onTap: game.resetRigPose,
        ),
        const SizedBox(width: 8),
        _ActionPillButton(
          key: const ValueKey('op_btn_cam_follow'),
          icon: config.cameraFollowEnabled
              ? Icons.videocam
              : Icons.videocam_off,
          label: config.cameraFollowEnabled ? 'CAM FOLLOW' : 'CAM FIXED',
          isActive: config.cameraFollowEnabled,
          onTap: () => game.updateConfig(
            config.copyWith(
              cameraFollowEnabled: !config.cameraFollowEnabled,
            ),
          ),
        ),
        const SizedBox(width: 8),
        _ActionPillButton(
          key: const ValueKey('op_btn_mode_toggle'),
          icon: config.developerDebugMode
              ? Icons.bug_report
              : Icons.construction,
          label: config.developerDebugMode ? 'DEV DEBUG' : 'OPERATOR',
          isActive: config.developerDebugMode,
          onTap: game.toggleDeveloperMode,
        ),
      ],
    );
  }

  Widget _buildBottomControlPads() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // LEFT: Locomotion (Reverse / Forward) + live ground speed
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            ValueListenableBuilder<ExcavatorTelemetry>(
              valueListenable: game.telemetryNotifier,
              builder: (context, telemetry, _) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 4),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.black.withAlpha(165),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Text(
                    'DRIVE ${telemetry.velocityX.toStringAsFixed(0)} px/s | X:${telemetry.worldX.toStringAsFixed(0)}',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'monospace',
                    ),
                  ),
                );
              },
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _HoldControlButton(
                  key: const ValueKey('op_btn_reverse'),
                  icon: Icons.arrow_back,
                  label: 'REV',
                  width: 72,
                  height: 60,
                  onHoldChanged: (pressed) => game.setOperatorControl(
                    OperatorControlAction.moveReverse,
                    pressed,
                  ),
                ),
                const SizedBox(width: 8),
                _HoldControlButton(
                  key: const ValueKey('op_btn_forward'),
                  icon: Icons.arrow_forward,
                  label: 'FWD',
                  width: 72,
                  height: 60,
                  onHoldChanged: (pressed) => game.setOperatorControl(
                    OperatorControlAction.moveForward,
                    pressed,
                  ),
                ),
              ],
            ),
          ],
        ),

        // RIGHT: Dedicated DIG & DUMP hold actions + compact 2x2 paired joint hold controls
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.black.withAlpha(155),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: Colors.deepOrangeAccent.withAlpha(140),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _HoldControlButton(
                    key: const ValueKey('op_btn_dig'),
                    icon: Icons.hardware,
                    label: 'DIG',
                    width: 60,
                    height: 58,
                    activeColor: Colors.deepOrangeAccent,
                    accentColor: Colors.deepOrangeAccent,
                    onHoldChanged: (pressed) => game.setOperatorControl(
                      OperatorControlAction.dig,
                      pressed,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _HoldControlButton(
                    key: const ValueKey('op_btn_dump'),
                    icon: Icons.arrow_downward,
                    label: 'DUMP',
                    width: 60,
                    height: 58,
                    activeColor: Colors.lightGreenAccent,
                    accentColor: Colors.lightGreenAccent,
                    onHoldChanged: (pressed) => game.setOperatorControl(
                      OperatorControlAction.dump,
                      pressed,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.black.withAlpha(155),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.white24),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildPairGroup(
                        title: 'CABIN',
                        leftKey: const ValueKey('op_btn_cabin_left'),
                        leftIcon: Icons.rotate_left,
                        leftLabel: 'L',
                        onLeft: (p) => game.setOperatorControl(
                          OperatorControlAction.cabinLeft,
                          p,
                        ),
                        rightKey: const ValueKey('op_btn_cabin_right'),
                        rightIcon: Icons.rotate_right,
                        rightLabel: 'R',
                        onRight: (p) => game.setOperatorControl(
                          OperatorControlAction.cabinRight,
                          p,
                        ),
                      ),
                      const SizedBox(width: 8),
                      _buildPairGroup(
                        title: 'BOOM',
                        leftKey: const ValueKey('op_btn_boom_up'),
                        leftIcon: Icons.arrow_upward,
                        leftLabel: 'UP',
                        onLeft: (p) => game.setOperatorControl(
                          OperatorControlAction.boomRaise,
                          p,
                        ),
                        rightKey: const ValueKey('op_btn_boom_down'),
                        rightIcon: Icons.arrow_downward,
                        rightLabel: 'DN',
                        onRight: (p) => game.setOperatorControl(
                          OperatorControlAction.boomLower,
                          p,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildPairGroup(
                        title: 'STICK',
                        leftKey: const ValueKey('op_btn_stick_extend'),
                        leftIcon: Icons.unfold_more,
                        leftLabel: 'OUT',
                        onLeft: (p) => game.setOperatorControl(
                          OperatorControlAction.stickExtend,
                          p,
                        ),
                        rightKey: const ValueKey('op_btn_stick_retract'),
                        rightIcon: Icons.unfold_less,
                        rightLabel: 'IN',
                        onRight: (p) => game.setOperatorControl(
                          OperatorControlAction.stickRetract,
                          p,
                        ),
                      ),
                      const SizedBox(width: 8),
                      _buildPairGroup(
                        title: 'BUCKET',
                        leftKey: const ValueKey('op_btn_bucket_open'),
                        leftIcon: Icons.open_in_full,
                        leftLabel: 'OPN',
                        onLeft: (p) => game.setOperatorControl(
                          OperatorControlAction.bucketOpen,
                          p,
                        ),
                        rightKey: const ValueKey('op_btn_bucket_curl'),
                        rightIcon: Icons.close_fullscreen,
                        rightLabel: 'CRL',
                        onRight: (p) => game.setOperatorControl(
                          OperatorControlAction.bucketCurl,
                          p,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPairGroup({
    required String title,
    required Key leftKey,
    required IconData leftIcon,
    required String leftLabel,
    required ValueChanged<bool> onLeft,
    required Key rightKey,
    required IconData rightIcon,
    required String rightLabel,
    required ValueChanged<bool> onRight,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Colors.amberAccent,
            fontSize: 9,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
          ),
        ),
        const SizedBox(height: 2),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _HoldControlButton(
              key: leftKey,
              icon: leftIcon,
              label: leftLabel,
              width: 58,
              height: 46,
              onHoldChanged: onLeft,
            ),
            const SizedBox(width: 4),
            _HoldControlButton(
              key: rightKey,
              icon: rightIcon,
              label: rightLabel,
              width: 58,
              height: 46,
              onHoldChanged: onRight,
            ),
          ],
        ),
      ],
    );
  }
}

/// Touchscreen hold pad that guarantees release cleanup on pointer up, cancel, or unmount.
class _HoldControlButton extends StatefulWidget {
  const _HoldControlButton({
    required this.icon,
    required this.label,
    required this.onHoldChanged,
    this.width = 64,
    this.height = 52,
    this.activeColor = Colors.amber,
    this.accentColor = Colors.amberAccent,
    super.key,
  });

  final IconData icon;
  final String label;
  final ValueChanged<bool> onHoldChanged;
  final double width;
  final double height;
  final Color activeColor;
  final Color accentColor;

  @override
  State<_HoldControlButton> createState() => _HoldControlButtonState();
}

class _HoldControlButtonState extends State<_HoldControlButton> {
  final Set<int> _activePointers = <int>{};

  bool get _isHeld => _activePointers.isNotEmpty;

  void _handleDown(PointerDownEvent event) {
    final wasHeld = _isHeld;
    setState(() {
      _activePointers.add(event.pointer);
    });
    if (!wasHeld) {
      widget.onHoldChanged(true);
    }
  }

  void _handleRelease(int pointerId) {
    if (!_activePointers.contains(pointerId)) return;
    setState(() {
      _activePointers.remove(pointerId);
    });
    if (!_isHeld) {
      widget.onHoldChanged(false);
    }
  }

  @override
  void dispose() {
    if (_activePointers.isNotEmpty) {
      _activePointers.clear();
      widget.onHoldChanged(false);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final held = _isHeld;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: _handleDown,
      onPointerUp: (e) => _handleRelease(e.pointer),
      onPointerCancel: (e) => _handleRelease(e.pointer),
      child: Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: held
              ? widget.activeColor.withAlpha(220)
              : const Color(0xFF1F2937).withAlpha(215),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: held ? widget.accentColor : Colors.white38,
            width: held ? 2.0 : 1.2,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              widget.icon,
              size: 18,
              color: held ? Colors.black : widget.accentColor,
            ),
            Text(
              widget.label,
              style: TextStyle(
                color: held ? Colors.black : Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.bold,
                fontFamily: 'monospace',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionPillButton extends StatelessWidget {
  const _ActionPillButton({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isActive
              ? Colors.amber.withAlpha(210)
              : Colors.black.withAlpha(175),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isActive ? Colors.amberAccent : Colors.white38,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isActive ? Colors.black : Colors.amberAccent,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: isActive ? Colors.black : Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.bold,
                fontFamily: 'monospace',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
