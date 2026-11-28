import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

import 'dynamic_pill_controller.dart';
import 'dynamic_pill_entry.dart';
import 'dynamic_pill_registry.dart';
import 'dynamic_pill_theme.dart';

/// Mounts the floating morphing pill overlay above [child].
///
/// Typically placed inside `MaterialApp.builder` or `WidgetsApp.builder`:
/// ```dart
/// MaterialApp(
///   builder: (context, child) => DynamicPillScope(child: child!),
///   home: const HomePage(),
/// );
/// ```
class DynamicPillScope extends StatefulWidget {
  /// Creates a [DynamicPillScope].
  const DynamicPillScope({
    super.key,
    required this.child,
    this.controller,
    this.theme,
    this.alignment = Alignment.topCenter,
    this.margin = const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
    this.useSafeArea = true,
    this.registerAsGlobal = true,
  });

  /// Primary subtree rendered beneath the dynamic pill overlay.
  final Widget child;

  /// Optional external controller. When omitted, an internal
  /// [DynamicPillController] is created and managed automatically.
  final DynamicPillController? controller;

  /// Optional visual theme override. Falls back to any ancestor
  /// [DynamicPillThemeScope] and then [DynamicPillTheme.dark].
  final DynamicPillTheme? theme;

  /// Placement of the pill within the viewport, typically
  /// [Alignment.topCenter] or [Alignment.bottomCenter].
  final AlignmentGeometry alignment;

  /// Outer margin applied around the pill inside the safe area.
  final EdgeInsetsGeometry margin;

  /// Whether to inset the pill away from system notches, status bars, and
  /// gesture indicators.
  final bool useSafeArea;

  /// Whether this scope registers its controller with the global
  /// [DynamicPill] static facade while mounted.
  final bool registerAsGlobal;

  /// Returns the [DynamicPillController] from the nearest ancestor
  /// [DynamicPillScope].
  static DynamicPillController of(BuildContext context) {
    final controller = maybeOf(context);
    if (controller == null) {
      throw FlutterError(
        'DynamicPillScope.of(context) called with a context that does not '
        'contain a DynamicPillScope.',
      );
    }
    return controller;
  }

  /// Returns the [DynamicPillController] from the nearest ancestor
  /// [DynamicPillScope], or `null` if none exists.
  static DynamicPillController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<_DynamicPillInheritedScope>()
        ?.controller;
  }

  @override
  State<DynamicPillScope> createState() => _DynamicPillScopeState();
}

class _DynamicPillScopeState extends State<DynamicPillScope> {
  DynamicPillController? _ownedController;

  DynamicPillController get _effectiveController =>
      widget.controller ?? _ownedController!;

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) {
      _ownedController = DynamicPillController();
    }
    if (widget.registerAsGlobal) {
      DynamicPillRegistry.attach(_effectiveController);
    }
  }

  @override
  void didUpdateWidget(covariant DynamicPillScope oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.controller != widget.controller) {
      final oldEffective = oldWidget.controller ?? _ownedController;
      if (oldEffective != null && oldWidget.registerAsGlobal) {
        DynamicPillRegistry.detach(oldEffective);
      }

      if (widget.controller == null) {
        _ownedController ??= DynamicPillController();
      } else {
        _ownedController?.dispose();
        _ownedController = null;
      }

      if (widget.registerAsGlobal) {
        DynamicPillRegistry.attach(_effectiveController);
      }
    } else if (oldWidget.registerAsGlobal != widget.registerAsGlobal) {
      if (widget.registerAsGlobal) {
        DynamicPillRegistry.attach(_effectiveController);
      } else {
        DynamicPillRegistry.detach(_effectiveController);
      }
    }
  }

  @override
  void dispose() {
    if (widget.registerAsGlobal) {
      DynamicPillRegistry.detach(_effectiveController);
    }
    _ownedController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _effectiveController;
    return _DynamicPillInheritedScope(
      controller: controller,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          widget.child,
          _DynamicPillViewportLayer(
            controller: controller,
            themeOverride: widget.theme,
            alignment: widget.alignment,
            margin: widget.margin,
            useSafeArea: widget.useSafeArea,
          ),
        ],
      ),
    );
  }
}

class _DynamicPillInheritedScope extends InheritedWidget {
  const _DynamicPillInheritedScope({
    required this.controller,
    required super.child,
  });

  final DynamicPillController controller;

  @override
  bool updateShouldNotify(_DynamicPillInheritedScope oldWidget) =>
      controller != oldWidget.controller;
}

class _DynamicPillViewportLayer extends StatefulWidget {
  const _DynamicPillViewportLayer({
    required this.controller,
    required this.themeOverride,
    required this.alignment,
    required this.margin,
    required this.useSafeArea,
  });

  final DynamicPillController controller;
  final DynamicPillTheme? themeOverride;
  final AlignmentGeometry alignment;
  final EdgeInsetsGeometry margin;
  final bool useSafeArea;

  @override
  State<_DynamicPillViewportLayer> createState() =>
      _DynamicPillViewportLayerState();
}

class _DynamicPillViewportLayerState extends State<_DynamicPillViewportLayer>
    with TickerProviderStateMixin {
  static const SpringDescription _entranceSpring = SpringDescription(
    mass: 1.0,
    stiffness: 340.0,
    damping: 24.0,
  );

  late final AnimationController _presenceController;
  late final AnimationController _dragReturnController;
  Animation<Offset>? _dragReturnAnimation;

  DynamicPillEntry? _renderedEntry;
  bool _wasVisible = false;
  Offset _dragOffset = Offset.zero;
  bool _isDragging = false;
  bool _isHovered = false;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    _presenceController = AnimationController.unbounded(
      vsync: this,
      value: 0.0,
    )..addStatusListener((status) {
        final isFinished = status == AnimationStatus.dismissed ||
            status == AnimationStatus.completed;
        if (isFinished &&
            !widget.controller.isVisible &&
            _presenceController.value <= 0.001 &&
            mounted) {
          setState(() => _renderedEntry = null);
        }
      });

    _dragReturnController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    )..addListener(() {
        if (_dragReturnAnimation != null && mounted) {
          setState(() => _dragOffset = _dragReturnAnimation!.value);
        }
      });

    widget.controller.addListener(_onControllerChanged);
    _syncWithController(initial: true);
  }

  @override
  void didUpdateWidget(covariant _DynamicPillViewportLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
      _syncWithController();
    }
  }

  void _onControllerChanged() {
    if (mounted) {
      _syncWithController();
    }
  }

  void _syncWithController({bool initial = false}) {
    final nextEntry = widget.controller.currentEntry;
    final nextVisible = nextEntry != null;

    if (nextVisible) {
      _renderedEntry = nextEntry;
      if (!_wasVisible) {
        _dragOffset = Offset.zero;
        if (initial) {
          _presenceController.value = 1.0;
        } else {
          final startValue = _presenceController.value.clamp(0.0, 1.0);
          final sim = SpringSimulation(_entranceSpring, startValue, 1.0, 0.0);
          _presenceController.animateWith(sim);
        }
      }
    } else if (_wasVisible) {
      _isPressed = false;
      _isHovered = false;
      _presenceController.animateTo(
        0.0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeInCubic,
      );
    }

    _wasVisible = nextVisible;
    if (!initial) {
      setState(() {});
    }
  }

  bool get _isBottomAligned {
    final dir = Directionality.maybeOf(context) ?? TextDirection.ltr;
    final resolved = widget.alignment.resolve(dir);
    return resolved.y > 0;
  }

  void _handleDragUpdate(DragUpdateDetails details, DynamicPillEntry entry) {
    if (!entry.isDismissible) return;
    _dragReturnController.stop();
    setState(() {
      _isDragging = true;
      _isPressed = false;
      final next = _dragOffset + details.delta;
      final verticalDamped = _isBottomAligned
          ? (next.dy < 0 ? next.dy * 0.22 : next.dy)
          : (next.dy > 0 ? next.dy * 0.22 : next.dy);
      _dragOffset = Offset(next.dx * 0.85, verticalDamped);
    });
  }

  void _animateDragBack() {
    _dragReturnAnimation = Tween<Offset>(
      begin: _dragOffset,
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _dragReturnController,
        curve: Curves.easeOutBack,
      ),
    );
    _dragReturnController.forward(from: 0.0);
  }

  void _handleDragEnd(DragEndDetails details, DynamicPillEntry entry) {
    if (!entry.isDismissible) {
      if (!widget.controller.isExpanded) {
        widget.controller.resumeTimer();
      }
      return;
    }
    final velocity = details.velocity.pixelsPerSecond;
    final dismissedVertically = _isBottomAligned
        ? (_dragOffset.dy > 28 || velocity.dy > 380)
        : (_dragOffset.dy < -28 || velocity.dy < -380);
    final dismissedHorizontally =
        _dragOffset.dx.abs() > 56 || velocity.dx.abs() > 500;

    setState(() => _isDragging = false);

    if (dismissedVertically || dismissedHorizontally) {
      _dragOffset = Offset.zero;
      widget.controller.dismiss();
    } else {
      _animateDragBack();
      if (!widget.controller.isExpanded) {
        widget.controller.resumeTimer();
      }
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _presenceController.dispose();
    _dragReturnController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = DynamicPillTheme.resolve(context, widget.themeOverride);
    final isBottom = _isBottomAligned;
    final activeEntry = widget.controller.currentEntry;
    final displayEntry = activeEntry ?? _renderedEntry;
    final isVisible = activeEntry != null;
    final isExpanded = widget.controller.isExpanded;

    final interactiveScale =
        _isPressed ? 0.965 : (_isHovered && !isExpanded ? 1.015 : 1.0);

    Widget pillLayer;
    if (displayEntry == null) {
      pillLayer = const SizedBox.shrink();
    } else {
      pillLayer = AnimatedBuilder(
        animation: _presenceController,
        builder: (context, child) {
          final t = _presenceController.value;
          final clampedOpacity = t.clamp(0.0, 1.0);
          final slideY = (1.0 - t) * (isBottom ? 26.0 : -26.0);
          final presenceScale = 0.88 + 0.12 * t;

          return IgnorePointer(
            ignoring: !isVisible,
            child: Opacity(
              opacity: clampedOpacity,
              child: Transform.translate(
                offset: Offset(_dragOffset.dx, _dragOffset.dy + slideY),
                child: Transform.scale(
                  scale: presenceScale,
                  alignment:
                      isBottom ? Alignment.bottomCenter : Alignment.topCenter,
                  child: child,
                ),
              ),
            ),
          );
        },
        child: MouseRegion(
          cursor:
              (displayEntry.expandedChild != null || displayEntry.onTap != null)
                  ? SystemMouseCursors.click
                  : MouseCursor.defer,
          onEnter: (_) {
            setState(() => _isHovered = true);
            widget.controller.pauseTimer();
          },
          onExit: (_) {
            setState(() {
              _isHovered = false;
              _isPressed = false;
            });
            if (!widget.controller.isExpanded) {
              widget.controller.resumeTimer();
            }
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => setState(() => _isPressed = true),
            onTapUp: (_) => setState(() => _isPressed = false),
            onTapCancel: () => setState(() => _isPressed = false),
            onPanStart: (_) {
              if (displayEntry.isDismissible) {
                widget.controller.pauseTimer();
              }
            },
            onPanUpdate: (details) => _handleDragUpdate(details, displayEntry),
            onPanEnd: (details) => _handleDragEnd(details, displayEntry),
            onPanCancel: () {
              setState(() {
                _isDragging = false;
                _isPressed = false;
              });
              if (displayEntry.isDismissible) {
                _animateDragBack();
              }
              if (!widget.controller.isExpanded) {
                widget.controller.resumeTimer();
              }
            },
            onTap: () {
              if (displayEntry.onTap != null) {
                displayEntry.onTap!();
              } else if (displayEntry.expandedChild != null) {
                widget.controller.toggleExpanded();
              }
            },
            child: AnimatedScale(
              scale: _isDragging ? 0.985 : interactiveScale,
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOutCubic,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return _DynamicPillCard(
                    entry: displayEntry,
                    isExpanded: isExpanded,
                    theme: theme,
                    controller: widget.controller,
                    availableWidth: constraints.maxWidth,
                    availableHeight: constraints.maxHeight,
                  );
                },
              ),
            ),
          ),
        ),
      );
    }

    Widget content = Padding(
      padding: widget.margin,
      child: pillLayer,
    );

    if (widget.useSafeArea) {
      content = SafeArea(child: content);
    }

    return Positioned.fill(
      child: Align(
        alignment: widget.alignment,
        child: content,
      ),
    );
  }
}

class _DynamicPillCard extends StatefulWidget {
  const _DynamicPillCard({
    required this.entry,
    required this.isExpanded,
    required this.theme,
    required this.controller,
    required this.availableWidth,
    required this.availableHeight,
  });

  final DynamicPillEntry entry;
  final bool isExpanded;
  final DynamicPillTheme theme;
  final DynamicPillController controller;
  final double availableWidth;
  final double availableHeight;

  @override
  State<_DynamicPillCard> createState() => _DynamicPillCardState();
}

class _DynamicPillCardState extends State<_DynamicPillCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _expandController;
  late final Animation<double> _expandCurve;
  Widget? _lastExpandedChild;

  @override
  void initState() {
    super.initState();
    _lastExpandedChild = widget.entry.expandedChild;
    _expandController = AnimationController(
      vsync: this,
      duration: widget.theme.animationDuration,
      value: widget.isExpanded ? 1.0 : 0.0,
    )..addStatusListener((status) {
        if (status == AnimationStatus.dismissed &&
            widget.entry.expandedChild == null &&
            mounted) {
          setState(() => _lastExpandedChild = null);
        }
      });
    _expandCurve = CurvedAnimation(
      parent: _expandController,
      curve: widget.theme.animationCurve,
      reverseCurve: Curves.easeInOutCubic,
    );
  }

  @override
  void didUpdateWidget(covariant _DynamicPillCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.entry.expandedChild != null) {
      _lastExpandedChild = widget.entry.expandedChild;
    }
    if (oldWidget.theme.animationDuration != widget.theme.animationDuration) {
      _expandController.duration = widget.theme.animationDuration;
    }
    if (oldWidget.isExpanded != widget.isExpanded) {
      if (widget.isExpanded) {
        _expandController.forward();
      } else {
        _expandController.reverse();
      }
    }
  }

  @override
  void dispose() {
    _expandController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final theme = widget.theme;
    final bg = theme.backgroundColor ?? DynamicPillTheme.dark.backgroundColor!;
    final fg = theme.foregroundColor ?? DynamicPillTheme.dark.foregroundColor!;
    final subColor =
        theme.subtitleColor ?? DynamicPillTheme.dark.subtitleColor!;
    final borderColor = theme.borderColor ?? DynamicPillTheme.dark.borderColor!;
    final accent = theme.accentFor(entry.tone);

    final baseTitleStyle = (theme.titleStyle ??
            const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              height: 1.25,
              letterSpacing: -0.15,
              decoration: TextDecoration.none,
            ))
        .copyWith(color: fg, decoration: TextDecoration.none);

    final baseSubtitleStyle = (theme.subtitleStyle ??
            const TextStyle(
              fontSize: 12.0,
              fontWeight: FontWeight.w400,
              height: 1.25,
              decoration: TextDecoration.none,
            ))
        .copyWith(color: subColor, decoration: TextDecoration.none);

    final baseActionStyle = (theme.actionStyle ??
            const TextStyle(
              fontSize: 12.0,
              fontWeight: FontWeight.w600,
              height: 1.1,
              decoration: TextDecoration.none,
            ))
        .copyWith(color: accent, decoration: TextDecoration.none);

    final hasProgressBar =
        entry.tone == DynamicPillTone.loading && entry.progress != null;

    return Semantics(
      container: true,
      liveRegion: true,
      label: entry.subtitle != null
          ? '${entry.title}. ${entry.subtitle}'
          : entry.title,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.35,
        child: IconTheme(
          data: IconThemeData(color: fg),
          child: DefaultTextStyle(
            style: baseTitleStyle,
            child: AnimatedBuilder(
              animation: _expandCurve,
              builder: (context, _) {
                final expandT = _expandCurve.value.clamp(0.0, 1.0);
                final lerpStartRadius =
                    math.min(theme.compactBorderRadius, 32.0);
                final radius = expandT == 0.0
                    ? theme.compactBorderRadius
                    : (lerpDouble(
                          lerpStartRadius,
                          theme.expandedBorderRadius,
                          expandT,
                        ) ??
                        theme.expandedBorderRadius);
                final rawMaxWidth = lerpDouble(
                      theme.compactMaxWidth,
                      theme.expandedMaxWidth,
                      expandT,
                    ) ??
                    theme.compactMaxWidth;
                final maxWidth = widget.availableWidth.isFinite
                    ? math.min(rawMaxWidth, widget.availableWidth)
                    : rawMaxWidth;
                final minWidth = math.min(140.0, maxWidth);
                final padding = EdgeInsetsGeometry.lerp(
                      theme.compactPadding,
                      theme.expandedPadding,
                      expandT,
                    ) ??
                    theme.compactPadding;
                final activeExpandedChild =
                    entry.expandedChild ?? _lastExpandedChild;
                final expandedMaxHeight = widget.availableHeight.isFinite
                    ? math.max(72.0, widget.availableHeight * 0.55)
                    : 420.0;

                return ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: minWidth,
                    maxWidth: maxWidth,
                  ),
                  child: TweenAnimationBuilder<Color?>(
                    tween: ColorTween(end: bg),
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    builder: (context, animatedBg, child) {
                      final activeBg = animatedBg ?? bg;
                      return TweenAnimationBuilder<Color?>(
                        tween: ColorTween(end: accent),
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic,
                        builder: (context, animatedAccent, innerChild) {
                          final activeAccent = animatedAccent ?? accent;
                          final resolvedBorder = Color.lerp(
                                borderColor,
                                activeAccent.withValues(alpha: 0.34),
                                expandT,
                              ) ??
                              borderColor;

                          return Container(
                            padding: padding,
                            decoration: BoxDecoration(
                              color: activeBg,
                              borderRadius: BorderRadius.circular(radius),
                              gradient: RadialGradient(
                                center: const Alignment(-0.85, -0.9),
                                radius: 1.65,
                                colors: [
                                  Color.alphaBlend(
                                    activeAccent.withValues(alpha: 0.15),
                                    activeBg,
                                  ),
                                  activeBg,
                                ],
                              ),
                              border: Border.all(
                                color: resolvedBorder,
                                width: 1.0,
                              ),
                              boxShadow: theme.elevation > 0
                                  ? [
                                      BoxShadow(
                                        color: theme.shadowColor ??
                                            DynamicPillTheme.dark.shadowColor!,
                                        blurRadius: theme.elevation * 1.85,
                                        spreadRadius: -3.0,
                                        offset:
                                            Offset(0, theme.elevation * 0.55),
                                      ),
                                      BoxShadow(
                                        color: activeAccent.withValues(
                                          alpha: 0.11,
                                        ),
                                        blurRadius: theme.elevation * 0.9,
                                        spreadRadius: -4.0,
                                        offset: const Offset(0, 2.0),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: innerChild,
                          );
                        },
                        child: child,
                      );
                    },
                    child: AnimatedSize(
                      duration: theme.animationDuration,
                      curve: theme.animationCurve,
                      alignment: Alignment.topCenter,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisSize: widget.isExpanded
                                ? MainAxisSize.max
                                : MainAxisSize.min,
                            children: [
                              Flexible(
                                flex: 0,
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 260),
                                  switchInCurve: Curves.easeOutBack,
                                  switchOutCurve: Curves.easeIn,
                                  transitionBuilder: (child, anim) =>
                                      ScaleTransition(
                                    scale: Tween<double>(begin: 0.72, end: 1.0)
                                        .animate(anim),
                                    child: FadeTransition(
                                      opacity: anim,
                                      child: child,
                                    ),
                                  ),
                                  child: KeyedSubtree(
                                    key: ValueKey(
                                      '${entry.tone}_${entry.leading != null}',
                                    ),
                                    child: entry.leading ??
                                        _ToneLeadingIcon(
                                          tone: entry.tone,
                                          accent: accent,
                                          progress: entry.progress,
                                        ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10.0),
                              Flexible(
                                flex: 1,
                                fit: widget.isExpanded
                                    ? FlexFit.tight
                                    : FlexFit.loose,
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 240),
                                  switchInCurve: Curves.easeOutCubic,
                                  switchOutCurve: Curves.easeInCubic,
                                  transitionBuilder: (child, anim) {
                                    final isEntering =
                                        child.key == ValueKey(_textKey(entry));
                                    final offset = isEntering
                                        ? const Offset(0, 0.22)
                                        : const Offset(0, -0.22);
                                    return FadeTransition(
                                      opacity: anim,
                                      child: SlideTransition(
                                        position: Tween<Offset>(
                                          begin: offset,
                                          end: Offset.zero,
                                        ).animate(anim),
                                        child: child,
                                      ),
                                    );
                                  },
                                  layoutBuilder: (current, previous) =>
                                      ClipRect(
                                    child: Stack(
                                      alignment: Alignment.centerLeft,
                                      children: [
                                        for (final old in previous)
                                          Positioned(
                                            left: 0,
                                            top: 0,
                                            right: 0,
                                            child: old,
                                          ),
                                        if (current != null) current,
                                      ],
                                    ),
                                  ),
                                  child: Column(
                                    key: ValueKey(_textKey(entry)),
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        entry.title,
                                        maxLines: widget.isExpanded ? 2 : 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: baseTitleStyle,
                                      ),
                                      if (entry.subtitle != null &&
                                          entry.subtitle!.isNotEmpty) ...[
                                        const SizedBox(height: 2.0),
                                        Text(
                                          entry.subtitle!,
                                          maxLines: widget.isExpanded ? 2 : 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: baseSubtitleStyle,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                              if (hasProgressBar) ...[
                                const SizedBox(width: 8.0),
                                Flexible(
                                  flex: 0,
                                  child: _ProgressPercentBadge(
                                    progress: entry.progress!,
                                    accent: accent,
                                  ),
                                ),
                              ],
                              if (entry.actionLabel != null &&
                                  entry.onAction != null) ...[
                                const SizedBox(width: 8.0),
                                Flexible(
                                  flex: 1,
                                  fit: FlexFit.loose,
                                  child: _PillActionButton(
                                    label: entry.actionLabel!,
                                    accent: accent,
                                    textStyle: baseActionStyle,
                                    onPressed: () {
                                      entry.onAction!();
                                      if (entry.dismissOnAction) {
                                        widget.controller.dismiss();
                                      }
                                    },
                                  ),
                                ),
                              ],
                              if (entry.trailing != null) ...[
                                const SizedBox(width: 8.0),
                                Flexible(flex: 0, child: entry.trailing!),
                              ] else if (entry.expandedChild != null) ...[
                                const SizedBox(width: 8.0),
                                Container(
                                  width: 22.0,
                                  height: 22.0,
                                  decoration: BoxDecoration(
                                    color: subColor.withValues(alpha: 0.12),
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: Transform.rotate(
                                    angle: expandT * math.pi,
                                    child: CustomPaint(
                                      size: const Size.square(12.0),
                                      painter: _PillGlyphPainter(
                                        glyph: _PillGlyph.chevronDown,
                                        color: subColor,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          if (hasProgressBar) ...[
                            const SizedBox(height: 10.0),
                            _PillLinearProgress(
                              value: entry.progress!,
                              accent: accent,
                              trackColor: borderColor,
                            ),
                          ],
                          if (activeExpandedChild != null &&
                              (_expandController.value > 0.0 ||
                                  widget.isExpanded))
                            ClipRect(
                              child: Align(
                                alignment: Alignment.topCenter,
                                heightFactor: expandT,
                                child: FadeTransition(
                                  opacity: CurvedAnimation(
                                    parent: _expandController,
                                    curve: const Interval(
                                      0.2,
                                      1.0,
                                      curve: Curves.easeOut,
                                    ),
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      const SizedBox(height: 12.0),
                                      Container(
                                        height: 1.0,
                                        color: borderColor,
                                      ),
                                      const SizedBox(height: 12.0),
                                      ConstrainedBox(
                                        constraints: BoxConstraints(
                                          maxHeight: expandedMaxHeight,
                                        ),
                                        child: SingleChildScrollView(
                                          child: activeExpandedChild,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  String _textKey(DynamicPillEntry entry) =>
      '${entry.title}|${entry.subtitle ?? ''}';
}

enum _PillGlyph { bolt, info, check, warning, close, chevronDown }

class _ToneLeadingIcon extends StatelessWidget {
  const _ToneLeadingIcon({
    required this.tone,
    required this.accent,
    required this.progress,
  });

  final DynamicPillTone tone;
  final Color accent;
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
        child: _PillSpinner(
          value: progress,
          color: accent,
          trackColor: accent.withValues(alpha: 0.18),
        ),
      );
    }

    final glyph = switch (tone) {
      DynamicPillTone.neutral => _PillGlyph.bolt,
      DynamicPillTone.info => _PillGlyph.info,
      DynamicPillTone.success => _PillGlyph.check,
      DynamicPillTone.warning => _PillGlyph.warning,
      DynamicPillTone.error => _PillGlyph.close,
      DynamicPillTone.loading => _PillGlyph.bolt,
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
        painter: _PillGlyphPainter(glyph: glyph, color: accent),
      ),
    );
  }
}

class _PillSpinner extends StatefulWidget {
  const _PillSpinner({
    required this.value,
    required this.color,
    required this.trackColor,
  });

  final double? value;
  final Color color;
  final Color trackColor;

  @override
  State<_PillSpinner> createState() => _PillSpinnerState();
}

class _PillSpinnerState extends State<_PillSpinner>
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
  void didUpdateWidget(covariant _PillSpinner oldWidget) {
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

class _PillGlyphPainter extends CustomPainter {
  const _PillGlyphPainter({
    required this.glyph,
    required this.color,
  });

  final _PillGlyph glyph;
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
      case _PillGlyph.check:
        final path = Path()
          ..moveTo(w * 0.22, h * 0.52)
          ..lineTo(w * 0.42, h * 0.72)
          ..lineTo(w * 0.78, h * 0.30);
        canvas.drawPath(path, stroke);
      case _PillGlyph.close:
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
      case _PillGlyph.chevronDown:
        final path = Path()
          ..moveTo(w * 0.24, h * 0.38)
          ..lineTo(w * 0.50, h * 0.64)
          ..lineTo(w * 0.76, h * 0.38);
        canvas.drawPath(path, stroke);
      case _PillGlyph.info:
        final dot = Paint()
          ..color = color
          ..style = PaintingStyle.fill;
        canvas.drawCircle(Offset(w * 0.50, h * 0.27), w * 0.08, dot);
        canvas.drawLine(
          Offset(w * 0.50, h * 0.45),
          Offset(w * 0.50, h * 0.76),
          stroke,
        );
      case _PillGlyph.warning:
        final dot = Paint()
          ..color = color
          ..style = PaintingStyle.fill;
        canvas.drawLine(
          Offset(w * 0.50, h * 0.24),
          Offset(w * 0.50, h * 0.56),
          stroke,
        );
        canvas.drawCircle(Offset(w * 0.50, h * 0.74), w * 0.08, dot);
      case _PillGlyph.bolt:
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
  bool shouldRepaint(covariant _PillGlyphPainter oldDelegate) =>
      glyph != oldDelegate.glyph || color != oldDelegate.color;
}

class _ProgressPercentBadge extends StatelessWidget {
  const _ProgressPercentBadge({
    required this.progress,
    required this.accent,
  });

  final double progress;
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

class _PillActionButton extends StatefulWidget {
  const _PillActionButton({
    required this.label,
    required this.accent,
    required this.textStyle,
    required this.onPressed,
  });

  final String label;
  final Color accent;
  final TextStyle textStyle;
  final VoidCallback onPressed;

  @override
  State<_PillActionButton> createState() => _PillActionButtonState();
}

class _PillActionButtonState extends State<_PillActionButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final bgAlpha = _pressed ? 0.28 : (_hovered ? 0.22 : 0.16);
    return MouseRegion(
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
          padding: const EdgeInsets.symmetric(horizontal: 11.0, vertical: 5.5),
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
            child: Text(
              widget.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: widget.textStyle,
            ),
          ),
        ),
      ),
    );
  }
}

class _PillLinearProgress extends StatelessWidget {
  const _PillLinearProgress({
    required this.value,
    required this.accent,
    required this.trackColor,
  });

  final double value;
  final Color accent;
  final Color trackColor;

  @override
  Widget build(BuildContext context) {
    final clamped = value.isFinite ? value.clamp(0.0, 1.0) : 0.0;
    return ClipRRect(
      borderRadius: BorderRadius.circular(999.0),
      child: Container(
        height: 5.0,
        color: trackColor,
        alignment: Alignment.centerLeft,
        child: AnimatedFractionallySizedBox(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          widthFactor: clamped,
          heightFactor: 1.0,
          child: DecoratedBox(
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
