import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../features/home/industrial_theme.dart';

/// Multi-touch-safe virtual joystick returning normalized X/Y axes in [-1.0, 1.0].
///
/// Tracks a single active pointer ID, applies deadzone and sensitivity scaling,
/// and guarantees neutral release (`Offset.zero`) on pointer up, cancel, or dispose.
class IndustrialVirtualJoystick extends StatefulWidget {
  const IndustrialVirtualJoystick({
    required this.label,
    required this.onAxisChanged,
    this.size = 112.0,
    this.deadZone = 0.18,
    this.sensitivity = 1.0,
    this.horizontalOnly = false,
    this.xAxisHint,
    this.yAxisHint,
    super.key,
  });

  final String label;
  final ValueChanged<Offset> onAxisChanged;
  final double size;
  final double deadZone;
  final double sensitivity;
  final bool horizontalOnly;
  final String? xAxisHint;
  final String? yAxisHint;

  @override
  State<IndustrialVirtualJoystick> createState() =>
      _IndustrialVirtualJoystickState();
}

class _IndustrialVirtualJoystickState extends State<IndustrialVirtualJoystick> {
  int? _activePointerId;
  Offset _knobOffset = Offset.zero;
  Offset _lastNormalized = Offset.zero;

  double get _maxRadius => (widget.size * 0.34).clamp(16.0, 48.0);

  void _updateFromLocalPosition(Offset localPosition) {
    final center = Offset(widget.size * 0.5, widget.size * 0.5);
    var delta = localPosition - center;
    if (widget.horizontalOnly) {
      delta = Offset(delta.dx, 0.0);
    }

    final maxR = _maxRadius;
    final dist = delta.distance;
    if (dist > maxR && dist > 0.0) {
      delta = delta * (maxR / dist);
    }

    final rawX = (delta.dx / maxR).clamp(-1.0, 1.0);
    final rawY = widget.horizontalOnly ? 0.0 : (delta.dy / maxR).clamp(-1.0, 1.0);

    final sens = widget.sensitivity.clamp(0.5, 1.5);
    final normX = _applyDeadZone(rawX * sens);
    final normY = _applyDeadZone(rawY * sens);
    final nextNormalized = Offset(normX, normY);

    if (mounted && _knobOffset != delta) {
      setState(() => _knobOffset = delta);
    }
    if (nextNormalized != _lastNormalized) {
      _lastNormalized = nextNormalized;
      widget.onAxisChanged(nextNormalized);
    }
  }

  double _applyDeadZone(double value) {
    final clamped = value.clamp(-1.0, 1.0);
    final absVal = clamped.abs();
    if (absVal < widget.deadZone) return 0.0;
    final scaled = (absVal - widget.deadZone) / (1.0 - widget.deadZone);
    return clamped.sign * scaled.clamp(0.0, 1.0);
  }

  void _resetToNeutral() {
    _activePointerId = null;
    if (mounted && _knobOffset != Offset.zero) {
      setState(() => _knobOffset = Offset.zero);
    }
    if (_lastNormalized != Offset.zero) {
      _lastNormalized = Offset.zero;
      widget.onAxisChanged(Offset.zero);
    }
  }

  @override
  void dispose() {
    if (_lastNormalized != Offset.zero) {
      _lastNormalized = Offset.zero;
      widget.onAxisChanged(Offset.zero);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isActive = _activePointerId != null || _lastNormalized != Offset.zero;
    final reducedMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final knobSize = widget.size * 0.36;
    final hintText = widget.yAxisHint == null
        ? (widget.xAxisHint == null
              ? widget.label
              : '${widget.label} (${widget.xAxisHint})')
        : '${widget.label} (${widget.yAxisHint} • ${widget.xAxisHint ?? ''})';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (event) {
            if (_activePointerId != null) return;
            _activePointerId = event.pointer;
            _updateFromLocalPosition(event.localPosition);
          },
          onPointerMove: (event) {
            if (event.pointer != _activePointerId) return;
            _updateFromLocalPosition(event.localPosition);
          },
          onPointerUp: (event) {
            if (event.pointer != _activePointerId) return;
            _resetToNeutral();
          },
          onPointerCancel: (event) {
            if (event.pointer != _activePointerId) return;
            _resetToNeutral();
          },
          child: SizedBox(
            width: widget.size,
            height: widget.size,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Base ring
                AnimatedContainer(
                  duration: reducedMotion
                      ? Duration.zero
                      : IndustrialTokens.fastTransition,
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: IndustrialPalette.surfaceTranslucent,
                    border: Border.all(
                      color: isActive
                          ? IndustrialPalette.constructionOrange
                          : IndustrialPalette.hairlineBorder,
                      width: isActive ? 1.6 : 1.2,
                    ),
                  ),
                ),
                // Inner guide track
                if (widget.horizontalOnly)
                  Container(
                    width: widget.size * 0.72,
                    height: 2.0,
                    color: IndustrialPalette.constructionOrange.withAlpha(
                      isActive ? 140 : 65,
                    ),
                  )
                else
                  Container(
                    width: widget.size * 0.72,
                    height: widget.size * 0.72,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: IndustrialPalette.constructionOrange.withAlpha(
                          isActive ? 120 : 55,
                        ),
                      ),
                    ),
                  ),
                // Thumb knob
                Transform.translate(
                  offset: _knobOffset,
                  child: Container(
                    width: knobSize,
                    height: knobSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isActive
                          ? IndustrialPalette.constructionOrange
                          : IndustrialPalette.surfaceSecondary,
                      border: Border.all(
                        color: isActive
                            ? Colors.white70
                            : IndustrialPalette.constructionOrange.withAlpha(180),
                        width: 1.4,
                      ),
                    ),
                    child: Icon(
                      widget.horizontalOnly
                          ? Icons.swap_horiz_rounded
                          : Icons.control_camera_rounded,
                      size: math.max(14.0, knobSize * 0.48),
                      color: isActive
                          ? Colors.black
                          : IndustrialPalette.constructionOrange,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 3),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: IndustrialTokens.panelDecoration(),
          child: Text(
            hintText,
            style: TextStyle(
              color: isActive
                  ? IndustrialPalette.constructionOrange
                  : IndustrialPalette.textPrimary,
              fontSize: 8.0,
              fontWeight: FontWeight.w800,
              fontFamily: 'monospace',
            ),
          ),
        ),
      ],
    );
  }
}
