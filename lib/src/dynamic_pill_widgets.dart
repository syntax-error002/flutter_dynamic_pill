import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'dynamic_pill_entry.dart';
import 'dynamic_pill_theme.dart';

/// Theme-aware capsule button designed for `DynamicPillEntry.expandedChild`
/// that automatically adapts to the surrounding [DynamicPillThemeScope]
/// surface without requiring `material.dart` or `cupertino.dart`.
class DynamicPillButton extends StatefulWidget {
  /// Creates a filled high-emphasis pill button.
  const DynamicPillButton.filled({
    super.key,
    required this.label,
    required this.onPressed,
    this.tone,
    this.accentColor,
    this.foregroundColor,
    this.icon,
  }) : _isFilled = true;

  /// Creates an outlined secondary pill button.
  const DynamicPillButton.outlined({
    super.key,
    required this.label,
    required this.onPressed,
    this.tone,
    this.accentColor,
    this.foregroundColor,
    this.icon,
  }) : _isFilled = false;

  /// Button text label.
  final String label;

  /// Tap callback. When `null`, the button renders in a disabled state.
  final VoidCallback? onPressed;

  /// Optional semantic tone used to pick an accent color from the nearest
  /// [DynamicPillThemeScope].
  final DynamicPillTone? tone;

  /// Optional explicit accent color overriding [tone].
  final Color? accentColor;

  /// Optional explicit text/icon color.
  final Color? foregroundColor;

  /// Optional leading icon widget.
  final Widget? icon;

  final bool _isFilled;

  @override
  State<DynamicPillButton> createState() => _DynamicPillButtonState();
}

class _DynamicPillButtonState extends State<DynamicPillButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final theme =
        DynamicPillThemeScope.maybeOf(context) ?? DynamicPillTheme.dark;
    final accent = widget.accentColor ??
        theme.accentFor(widget.tone ?? DynamicPillTone.info);
    final isDarkSurface = theme.effectiveBrightness == Brightness.dark;
    final enabled = widget.onPressed != null;

    final Color fillColor;
    final Color borderColor;
    final Color textColor;

    if (widget._isFilled) {
      final baseFill = accent;
      fillColor = _pressed
          ? baseFill.withValues(alpha: 0.84)
          : (_hovered ? baseFill.withValues(alpha: 0.92) : baseFill);
      borderColor = const Color(0x00000000);
      textColor = widget.foregroundColor ??
          (accent.computeLuminance() > 0.45
              ? const Color(0xFF0B0D12)
              : const Color(0xFFFFFFFF));
    } else {
      final fg = widget.foregroundColor ??
          theme.foregroundColor ??
          DynamicPillTheme.dark.foregroundColor!;
      final hoverAlpha = isDarkSurface ? 0.12 : 0.08;
      final pressAlpha = isDarkSurface ? 0.18 : 0.14;
      fillColor = _pressed
          ? fg.withValues(alpha: pressAlpha)
          : (_hovered
              ? fg.withValues(alpha: hoverAlpha)
              : const Color(0x00000000));
      borderColor = theme.borderColor ??
          fg.withValues(alpha: isDarkSurface ? 0.24 : 0.20);
      textColor = fg;
    }

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: Opacity(
        opacity: enabled ? 1.0 : 0.45,
        child: MouseRegion(
          cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() {
            _hovered = false;
            _pressed = false;
          }),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
            onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
            onTapCancel: () => setState(() => _pressed = false),
            onTap: widget.onPressed,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(
                horizontal: 14.0,
                vertical: 9.0,
              ),
              decoration: BoxDecoration(
                color: fillColor,
                borderRadius: BorderRadius.circular(999.0),
                border: Border.all(color: borderColor, width: 1.0),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.icon != null) ...[
                    IconTheme(
                      data: IconThemeData(color: textColor, size: 15.0),
                      child: widget.icon!,
                    ),
                    const SizedBox(width: 6.0),
                  ],
                  Flexible(
                    // Already announced through the button's Semantics label.
                    child: ExcludeSemantics(
                        child: Text(
                      widget.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        height: 1.1,
                        color: textColor,
                        decoration: TextDecoration.none,
                      ),
                    )),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Internal vector glyph identifiers drawn without Material icon fonts.
enum PillGlyph {
  /// Neutral spark/bolt icon.
  bolt,

  /// Informational `i` icon.
  info,

  /// Success checkmark icon.
  check,

  /// Warning exclamation icon.
  warning,

  /// Error cross icon.
  close,

  /// Expand/collapse chevron icon.
  chevronDown,
}

/// Default circular tone badge rendered in the pill's leading slot.
class ToneLeadingIcon extends StatelessWidget {
  /// Creates a [ToneLeadingIcon].
  const ToneLeadingIcon({
    super.key,
    required this.tone,
    required this.accent,
    required this.progress,
  });

  /// Active entry tone.
  final DynamicPillTone tone;

  /// Resolved accent color for [tone].
  final Color accent;

  /// Optional determinate progress in `[0.0, 1.0]`.
  final double? progress;

  @override
  Widget build(BuildContext context) {
    if (tone == DynamicPillTone.loading) {
      return Container(
        width: 28.0,
        height: 28.0,
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.14),
          shape: BoxShape.circle,
          border: Border.all(
            color: accent.withValues(alpha: 0.25),
            width: 1.0,
          ),
        ),
        padding: const EdgeInsets.all(5.5),
        child: PillSpinner(
          value: progress,
          color: accent,
          trackColor: accent.withValues(alpha: 0.18),
        ),
      );
    }

    final glyph = switch (tone) {
      DynamicPillTone.neutral => PillGlyph.bolt,
      DynamicPillTone.info => PillGlyph.info,
      DynamicPillTone.success => PillGlyph.check,
      DynamicPillTone.warning => PillGlyph.warning,
      DynamicPillTone.error => PillGlyph.close,
      DynamicPillTone.loading => PillGlyph.bolt,
    };

    return Container(
      width: 28.0,
      height: 28.0,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accent.withValues(alpha: 0.28),
            accent.withValues(alpha: 0.12),
          ],
        ),
        shape: BoxShape.circle,
        border: Border.all(
          color: accent.withValues(alpha: 0.32),
          width: 1.0,
        ),
      ),
      alignment: Alignment.center,
      child: CustomPaint(
        size: const Size.square(14.0),
        painter: PillGlyphPainter(glyph: glyph, color: accent),
      ),
    );
  }
}

/// Circular indeterminate spinner or determinate ring indicator.
class PillSpinner extends StatefulWidget {
  /// Creates a [PillSpinner].
  const PillSpinner({
    super.key,
    required this.value,
    required this.color,
    required this.trackColor,
  });

  /// Determinate progress fraction, or `null` for indeterminate spin.
  final double? value;

  /// Foreground arc color.
  final Color color;

  /// Background ring track color.
  final Color trackColor;

  @override
  State<PillSpinner> createState() => _PillSpinnerState();
}

class _PillSpinnerState extends State<PillSpinner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spinController;

  @override
  void initState() {
    super.initState();
    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    if (widget.value == null) {
      _spinController.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant PillSpinner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value == null && !_spinController.isAnimating) {
      _spinController.repeat();
    } else if (widget.value != null && _spinController.isAnimating) {
      _spinController.stop();
    }
  }

  @override
  void dispose() {
    _spinController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.value != null) {
      final safe = widget.value!.isFinite ? widget.value!.clamp(0.0, 1.0) : 0.0;
      return CustomPaint(
        painter: _SpinnerPainter(
          progress: safe,
          rotation: -math.pi / 2,
          color: widget.color,
          trackColor: widget.trackColor,
        ),
      );
    }

    return AnimatedBuilder(
      animation: _spinController,
      builder: (context, _) {
        return CustomPaint(
          painter: _SpinnerPainter(
            progress: 0.28,
            rotation: _spinController.value * 2 * math.pi,
            color: widget.color,
            trackColor: widget.trackColor,
          ),
        );
      },
    );
  }
}

class _SpinnerPainter extends CustomPainter {
  const _SpinnerPainter({
    required this.progress,
    required this.rotation,
    required this.color,
    required this.trackColor,
  });

  final double progress;
  final double rotation;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (math.min(size.width, size.height) - 2.2) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;
    canvas.drawCircle(center, radius, trackPaint);

    final arcPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      rect,
      rotation,
      progress * 2 * math.pi,
      false,
      arcPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _SpinnerPainter oldDelegate) =>
      progress != oldDelegate.progress ||
      rotation != oldDelegate.rotation ||
      color != oldDelegate.color ||
      trackColor != oldDelegate.trackColor;
}

/// Custom painter for crisp vector pill icons.
class PillGlyphPainter extends CustomPainter {
  /// Creates a [PillGlyphPainter].
  const PillGlyphPainter({
    required this.glyph,
    required this.color,
  });

  /// Glyph to draw.
  final PillGlyph glyph;

  /// Foreground stroke/fill color.
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (glyph) {
      case PillGlyph.check:
        final path = Path()
          ..moveTo(w * 0.22, h * 0.52)
          ..lineTo(w * 0.42, h * 0.72)
          ..lineTo(w * 0.78, h * 0.30);
        canvas.drawPath(path, stroke);
      case PillGlyph.close:
        canvas.drawLine(
          Offset(w * 0.27, h * 0.27),
          Offset(w * 0.73, h * 0.73),
          stroke,
        );
        canvas.drawLine(
          Offset(w * 0.73, h * 0.27),
          Offset(w * 0.27, h * 0.73),
          stroke,
        );
      case PillGlyph.chevronDown:
        final path = Path()
          ..moveTo(w * 0.24, h * 0.38)
          ..lineTo(w * 0.50, h * 0.64)
          ..lineTo(w * 0.76, h * 0.38);
        canvas.drawPath(path, stroke);
      case PillGlyph.info:
        final dot = Paint()
          ..color = color
          ..style = PaintingStyle.fill;
        canvas.drawCircle(Offset(w * 0.50, h * 0.27), w * 0.08, dot);
        canvas.drawLine(
          Offset(w * 0.50, h * 0.45),
          Offset(w * 0.50, h * 0.76),
          stroke,
        );
      case PillGlyph.warning:
        final dot = Paint()
          ..color = color
          ..style = PaintingStyle.fill;
        canvas.drawLine(
          Offset(w * 0.50, h * 0.24),
          Offset(w * 0.50, h * 0.56),
          stroke,
        );
        canvas.drawCircle(Offset(w * 0.50, h * 0.74), w * 0.08, dot);
      case PillGlyph.bolt:
        final fill = Paint()
          ..color = color
          ..style = PaintingStyle.fill;
        final path = Path()
          ..moveTo(w * 0.56, h * 0.14)
          ..lineTo(w * 0.24, h * 0.54)
          ..lineTo(w * 0.48, h * 0.54)
          ..lineTo(w * 0.42, h * 0.86)
          ..lineTo(w * 0.76, h * 0.44)
          ..lineTo(w * 0.52, h * 0.44)
          ..close();
        canvas.drawPath(path, fill);
    }
  }

  @override
  bool shouldRepaint(covariant PillGlyphPainter oldDelegate) =>
      glyph != oldDelegate.glyph || color != oldDelegate.color;
}

/// Tabular-numeral percentage badge shown alongside determinate progress.
class ProgressPercentBadge extends StatelessWidget {
  /// Creates a [ProgressPercentBadge].
  const ProgressPercentBadge({
    super.key,
    required this.progress,
    required this.accent,
  });

  /// Normalized progress in `[0.0, 1.0]`.
  final double progress;

  /// Badge accent color.
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final safe = progress.isFinite ? progress.clamp(0.0, 1.0) : 0.0;
    final pct = (safe * 100).round();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7.0, vertical: 3.0),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999.0),
      ),
      child: Text(
        '$pct%',
        maxLines: 1,
        softWrap: false,
        style: TextStyle(
          fontSize: 11.0,
          fontWeight: FontWeight.w700,
          color: accent,
          decoration: TextDecoration.none,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

/// Compact queued count chip rendered when additional entries are stacked.
class QueueCountBadge extends StatelessWidget {
  /// Creates a [QueueCountBadge].
  const QueueCountBadge({
    super.key,
    required this.count,
    required this.accent,
  });

  /// Number of queued items behind the active pill.
  final int count;

  /// Badge accent color.
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2.5),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999.0),
        border: Border.all(
          color: accent.withValues(alpha: 0.28),
          width: 1.0,
        ),
      ),
      child: Text(
        '+$count',
        maxLines: 1,
        softWrap: false,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: accent,
          decoration: TextDecoration.none,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

/// Inline action pill button rendered inside the compact header row.
class PillActionButton extends StatefulWidget {
  /// Creates a [PillActionButton].
  const PillActionButton({
    super.key,
    required this.label,
    required this.accent,
    required this.textStyle,
    required this.onPressed,
  });

  /// Button text.
  final String label;

  /// Accent color.
  final Color accent;

  /// Resolved label typography.
  final TextStyle textStyle;

  /// Tap callback.
  final VoidCallback onPressed;

  @override
  State<PillActionButton> createState() => _PillActionButtonState();
}

class _PillActionButtonState extends State<PillActionButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final bgAlpha = _pressed ? 0.28 : (_hovered ? 0.22 : 0.16);
    return Semantics(
      button: true,
      label: widget.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() {
          _hovered = false;
          _pressed = false;
        }),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: widget.onPressed,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            padding:
                const EdgeInsets.symmetric(horizontal: 11.0, vertical: 5.5),
            decoration: BoxDecoration(
              color: widget.accent.withValues(alpha: bgAlpha),
              borderRadius: BorderRadius.circular(999.0),
              border: Border.all(
                color: widget.accent.withValues(alpha: 0.30),
                width: 1.0,
              ),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 110.0),
              child: ExcludeSemantics(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: widget.textStyle,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Linear progress bar rendered beneath the compact row when `progress` is set.
class PillLinearProgress extends StatelessWidget {
  /// Creates a [PillLinearProgress].
  const PillLinearProgress({
    super.key,
    required this.value,
    required this.accent,
    required this.trackColor,
    this.height = 5.0,
  });

  /// Progress fraction in `[0.0, 1.0]`.
  final double value;

  /// Active bar accent color.
  final Color accent;

  /// Background track color.
  final Color trackColor;

  /// Track height in logical pixels.
  final double height;

  @override
  Widget build(BuildContext context) {
    final clamped = value.isFinite ? value.clamp(0.0, 1.0) : 0.0;
    return ClipRRect(
      borderRadius: BorderRadius.circular(999.0),
      child: Container(
        height: height,
        color: trackColor,
        alignment: Alignment.centerLeft,
        child: AnimatedFractionallySizedBox(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          widthFactor: clamped,
          heightFactor: 1.0,
          child: clamped <= 0.001
              ? const SizedBox.shrink()
              : DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999.0),
                    gradient: LinearGradient(
                      colors: [
                        accent.withValues(alpha: 0.85),
                        accent,
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: accent.withValues(alpha: 0.45),
                        blurRadius: 6.0,
                      ),
                    ],
                  ),
                  child: const SizedBox.expand(),
                ),
        ),
      ),
    );
  }
}

/// Smooth auto-dismiss countdown progress bar synchronized with pause/resume.
class PillCountdownBar extends StatefulWidget {
  /// Creates a [PillCountdownBar].
  const PillCountdownBar({
    super.key,
    required this.generation,
    required this.totalDuration,
    required this.remainingDuration,
    required this.isPaused,
    required this.accent,
    required this.trackColor,
  });

  /// Restart token: whenever it changes, the bar refills from
  /// [remainingDuration] (for example, a new pill or a timer reset).
  final int generation;

  /// Full entry duration.
  final Duration totalDuration;

  /// Remaining duration at last sync.
  final Duration remainingDuration;

  /// Whether the controller timer is currently paused.
  final bool isPaused;

  /// Bar fill color.
  final Color accent;

  /// Bar background track color.
  final Color trackColor;

  @override
  State<PillCountdownBar> createState() => _PillCountdownBarState();
}

class _PillCountdownBarState extends State<PillCountdownBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this);
    _sync(reset: true);
  }

  @override
  void didUpdateWidget(covariant PillCountdownBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final generationChanged = oldWidget.generation != widget.generation;
    final pauseChanged = oldWidget.isPaused != widget.isPaused;
    final durationChanged = oldWidget.totalDuration != widget.totalDuration;
    if (generationChanged || pauseChanged || durationChanged) {
      _sync(reset: generationChanged || durationChanged);
    }
  }

  void _sync({required bool reset}) {
    final totalMs = widget.totalDuration.inMilliseconds;
    if (totalMs <= 0) {
      _controller.value = 0.0;
      return;
    }

    final remainingMs =
        widget.remainingDuration.inMilliseconds.clamp(0, totalMs);
    if (reset) {
      _controller.value = remainingMs / totalMs;
    }

    if (widget.isPaused || remainingMs <= 0) {
      _controller.stop();
    } else {
      _controller.duration = Duration(milliseconds: totalMs);
      _controller.reverse(from: remainingMs / totalMs);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final fraction = _controller.value.clamp(0.0, 1.0);
        return ClipRRect(
          borderRadius: BorderRadius.circular(999.0),
          child: Container(
            height: 2.5,
            color: widget.trackColor,
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: fraction,
              heightFactor: 1.0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: widget.accent.withValues(alpha: 0.78),
                  borderRadius: BorderRadius.circular(999.0),
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        );
      },
    );
  }
}
