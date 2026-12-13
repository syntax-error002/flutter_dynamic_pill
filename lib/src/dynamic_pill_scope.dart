import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'dynamic_pill_controller.dart';
import 'dynamic_pill_entry.dart';
import 'dynamic_pill_registry.dart';
import 'dynamic_pill_theme.dart';
import 'dynamic_pill_widgets.dart';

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
    this.avoidKeyboard = true,
    this.queueMode = DynamicPillQueueMode.replace,
    this.maxVisibleStack = 2,
    this.registerAsGlobal = true,
  }) : assert(maxVisibleStack >= 0, 'maxVisibleStack must be non-negative.');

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

  /// Whether bottom-aligned pills automatically shift upward above the
  /// on-screen keyboard (`MediaQuery.viewInsets`).
  final bool avoidKeyboard;

  /// Default queuing behavior used by the internally managed controller.
  final DynamicPillQueueMode queueMode;

  /// Maximum number of peeking queued pills rendered behind the active pill
  /// when [DynamicPillQueueMode.stack] is active.
  final int maxVisibleStack;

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
      _ownedController = DynamicPillController(queueMode: widget.queueMode);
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
        _ownedController ??= DynamicPillController(queueMode: widget.queueMode);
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

    if (oldWidget.queueMode != widget.queueMode && _ownedController != null) {
      _ownedController!.queueMode = widget.queueMode;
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
            avoidKeyboard: widget.avoidKeyboard,
            maxVisibleStack: widget.maxVisibleStack,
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
    required this.avoidKeyboard,
    required this.maxVisibleStack,
  });

  final DynamicPillController controller;
  final DynamicPillTheme? themeOverride;
  final AlignmentGeometry alignment;
  final EdgeInsetsGeometry margin;
  final bool useSafeArea;
  final bool avoidKeyboard;
  final int maxVisibleStack;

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
  int _lastGeneration = 0;
  Offset _dragOffset = Offset.zero;
  bool _isDragging = false;
  bool _isDismissingViaSwipe = false;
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
          setState(() {
            _renderedEntry = null;
            _dragOffset = Offset.zero;
            _isDismissingViaSwipe = false;
          });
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

  bool get _reduceMotion {
    if (!mounted) return false;
    return MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  void _syncWithController({bool initial = false}) {
    final nextEntry = widget.controller.currentEntry;
    final nextVisible = nextEntry != null;
    final nextGen = widget.controller.generation;

    if (nextVisible) {
      final promotedBySwipe =
          _isDismissingViaSwipe && _wasVisible && nextGen != _lastGeneration;
      _renderedEntry = nextEntry;
      _isDismissingViaSwipe = false;
      if (promotedBySwipe) {
        // The swiped pill is gone and the next queued pill took its place:
        // play a fresh entrance instead of bouncing back from the swipe.
        _dragReturnController.stop();
        _dragOffset = Offset.zero;
        _isDragging = false;
        if (_reduceMotion) {
          _presenceController.value = 1.0;
        } else {
          _presenceController.animateWith(
            SpringSimulation(_entranceSpring, 0.0, 1.0, 0.0),
          );
        }
      } else if (!_wasVisible) {
        _dragReturnController.stop();
        _dragOffset = Offset.zero;
        if (initial || _reduceMotion) {
          _presenceController.value = 1.0;
        } else {
          final startValue = _presenceController.value.clamp(0.0, 1.0);
          final sim = SpringSimulation(_entranceSpring, startValue, 1.0, 0.0);
          _presenceController.animateWith(sim);
        }
      } else if (nextGen != _lastGeneration && _dragOffset != Offset.zero) {
        _animateDragBack();
      }
    } else if (_wasVisible) {
      _isPressed = false;
      _isHovered = false;
      _isDragging = false;
      if (_reduceMotion) {
        _presenceController.value = 0.0;
        _renderedEntry = null;
        _dragOffset = Offset.zero;
        _isDismissingViaSwipe = false;
      } else {
        _presenceController.animateTo(
          0.0,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeInCubic,
        );
      }
    }

    final generationChanged = nextGen != _lastGeneration;
    _wasVisible = nextVisible;
    _lastGeneration = nextGen;
    if (!initial) {
      setState(() {});
    }

    // A new pill resets the controller's hold. If the pointer is still over
    // the pill (hover) or holding it (drag), keep its timer paused.
    if (generationChanged &&
        nextVisible &&
        _isPointerHolding &&
        !widget.controller.isPaused) {
      widget.controller.pauseTimer();
    }
  }

  bool get _isPointerHolding => _isHovered || _isDragging;

  /// Releases the hover/drag hold unless the pointer is still holding.
  void _releasePointerHold() {
    if (!_isPointerHolding) {
      widget.controller.resumeTimer();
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
    if (_reduceMotion) {
      _dragOffset = Offset.zero;
      return;
    }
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
      _isDragging = false;
      _releasePointerHold();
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
      _isDismissingViaSwipe = true;
      widget.controller.dismiss();
    } else {
      _animateDragBack();
      _releasePointerHold();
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
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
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
      final effectiveQueueMode =
          displayEntry.queueMode ?? widget.controller.queueMode;
      final queueCount = widget.controller.queueCount;
      final showStackBackdrops =
          effectiveQueueMode == DynamicPillQueueMode.stack &&
              queueCount > 0 &&
              !isExpanded;
      final stackDepth =
          showStackBackdrops ? math.min(widget.maxVisibleStack, queueCount) : 0;

      pillLayer = RepaintBoundary(
          child: AnimatedBuilder(
        animation: _presenceController,
        builder: (context, child) {
          final t = _presenceController.value;
          final clampedOpacity = t.clamp(0.0, 1.0);
          final swipeCoast =
              _isDismissingViaSwipe ? (1.0 - clampedOpacity) : 0.0;
          final slideY = (1.0 - t) * (isBottom ? 26.0 : -26.0);
          final presenceScale = 0.88 + 0.12 * t;
          final effectiveDrag = Offset(
            _dragOffset.dx * (1.0 + swipeCoast * 0.9),
            _dragOffset.dy * (1.0 + swipeCoast * 0.9),
          );

          return IgnorePointer(
            ignoring: !isVisible,
            child: Opacity(
              opacity: clampedOpacity,
              child: Transform.translate(
                offset: Offset(effectiveDrag.dx, effectiveDrag.dy + slideY),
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
        child: Stack(
          alignment: isBottom ? Alignment.bottomCenter : Alignment.topCenter,
          clipBehavior: Clip.none,
          children: [
            for (var i = stackDepth; i >= 1; i--)
              Positioned.fill(
                child: IgnorePointer(
                  child: Transform.translate(
                    offset: Offset(0.0, (isBottom ? -7.0 : 7.0) * i),
                    child: Transform.scale(
                      scale: 1.0 - (0.045 * i),
                      alignment: isBottom
                          ? Alignment.bottomCenter
                          : Alignment.topCenter,
                      child: Opacity(
                        opacity: (0.72 - (i - 1) * 0.24).clamp(0.2, 0.8),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: theme.backgroundColor ??
                                DynamicPillTheme.dark.backgroundColor!,
                            borderRadius: BorderRadius.circular(
                              math.min(theme.compactBorderRadius, 28.0),
                            ),
                            border: Border.all(
                              color: theme.borderColor ??
                                  DynamicPillTheme.dark.borderColor!,
                              width: 1.0,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            MouseRegion(
              cursor: (displayEntry.expandedChild != null ||
                      displayEntry.onTap != null)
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
                _releasePointerHold();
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
                onPanUpdate: (details) =>
                    _handleDragUpdate(details, displayEntry),
                onPanEnd: (details) => _handleDragEnd(details, displayEntry),
                onPanCancel: () {
                  setState(() {
                    _isDragging = false;
                    _isPressed = false;
                  });
                  if (displayEntry.isDismissible) {
                    _animateDragBack();
                  }
                  _releasePointerHold();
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
                  duration: reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 160),
                  curve: Curves.easeOutCubic,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      return _DynamicPillCard(
                        entry: displayEntry,
                        isExpanded: isExpanded,
                        theme: theme,
                        controller: widget.controller,
                        queueCount:
                            effectiveQueueMode == DynamicPillQueueMode.replace
                                ? 0
                                : queueCount,
                        reduceMotion: reduceMotion,
                        availableWidth: constraints.maxWidth,
                        availableHeight: constraints.maxHeight,
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ));
    }

    final keyboardInset = (widget.avoidKeyboard && isBottom)
        ? (MediaQuery.maybeViewInsetsOf(context)?.bottom ?? 0.0)
        : 0.0;

    Widget content = AnimatedPadding(
      duration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      padding: EdgeInsets.only(bottom: keyboardInset),
      child: Padding(
        padding: widget.margin,
        child: pillLayer,
      ),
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
    required this.queueCount,
    required this.reduceMotion,
    required this.availableWidth,
    required this.availableHeight,
  });

  final DynamicPillEntry entry;
  final bool isExpanded;
  final DynamicPillTheme theme;
  final DynamicPillController controller;
  final int queueCount;
  final bool reduceMotion;
  final double availableWidth;
  final double availableHeight;

  @override
  State<_DynamicPillCard> createState() => _DynamicPillCardState();
}

class _DynamicPillCardState extends State<_DynamicPillCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _expandController;
  late final CurvedAnimation _expandCurve;
  late final CurvedAnimation _expandedContentFade;
  Widget? _lastExpandedChild;

  @override
  void initState() {
    super.initState();
    _lastExpandedChild = widget.entry.expandedChild;
    _expandController = AnimationController(
      vsync: this,
      duration:
          widget.reduceMotion ? Duration.zero : widget.theme.animationDuration,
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
    // Created once: building a CurvedAnimation per frame leaks a status
    // listener on the controller each time.
    _expandedContentFade = CurvedAnimation(
      parent: _expandController,
      curve: const Interval(0.2, 1.0, curve: Curves.easeOut),
    );
  }

  @override
  void didUpdateWidget(covariant _DynamicPillCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.entry.expandedChild != null) {
      _lastExpandedChild = widget.entry.expandedChild;
    }
    final targetDuration =
        widget.reduceMotion ? Duration.zero : widget.theme.animationDuration;
    if (_expandController.duration != targetDuration) {
      _expandController.duration = targetDuration;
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
    _expandedContentFade.dispose();
    _expandCurve.dispose();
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
    final animDuration =
        widget.reduceMotion ? Duration.zero : theme.animationDuration;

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

    final hasProgressBar = entry.progress != null;
    final showPercentBadge =
        entry.tone == DynamicPillTone.loading && entry.progress != null;
    final showCountdownBar = entry.showCountdown &&
        entry.duration != null &&
        entry.tone != DynamicPillTone.loading &&
        !hasProgressBar &&
        !widget.isExpanded;
    final hasBar = hasProgressBar || showCountdownBar;
    final hasStableSubtitle = entry.subtitle != null &&
        entry.subtitle!.isNotEmpty &&
        entry.progress == null;

    return Semantics(
      container: true,
      liveRegion: true,
      onDismiss: entry.isDismissible ? widget.controller.dismiss : null,
      // Progress pills rewrite their subtitle many times per second; keep
      // them out of the live-region label so screen readers announce the
      // pill once instead of on every tick.
      label:
          hasStableSubtitle ? '${entry.title}. ${entry.subtitle}' : entry.title,
      value: entry.progress != null
          ? '${(entry.progress!.clamp(0.0, 1.0) * 100).round()}%'
          : null,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.35,
        child: DynamicPillThemeScope(
          theme: theme,
          child: IconTheme(
            data: IconThemeData(color: fg),
            child: DefaultTextStyle(
              style: baseTitleStyle,
              child: AnimatedBuilder(
                animation: _expandCurve,
                builder: (context, _) {
                  final expandT = _expandCurve.value.clamp(0.0, 1.0);
                  final compactRadiusCap = hasProgressBar ? 28.0 : 24.0;
                  final lerpStartRadius =
                      math.min(theme.compactBorderRadius, compactRadiusCap);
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
                  // Bars look stubby on a very narrow capsule.
                  final minWidth = math.min(hasBar ? 220.0 : 140.0, maxWidth);
                  // Compact pills hug their content like a Dynamic Island
                  // instead of always stretching to compactMaxWidth. Custom
                  // builders are not measured: their content may not support
                  // intrinsic sizing.
                  final hugContent = expandT == 0.0 &&
                      !widget.isExpanded &&
                      entry.customBuilder == null;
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
                      duration: widget.reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                      builder: (context, animatedBg, child) {
                        final activeBg = animatedBg ?? bg;
                        return TweenAnimationBuilder<Color?>(
                          tween: ColorTween(end: accent),
                          duration: widget.reduceMotion
                              ? Duration.zero
                              : const Duration(milliseconds: 260),
                          curve: Curves.easeOutCubic,
                          builder: (context, animatedAccent, innerChild) {
                            final activeAccent = animatedAccent ?? accent;
                            final resolvedBorder = Color.lerp(
                                  borderColor,
                                  activeAccent.withValues(alpha: 0.34),
                                  expandT,
                                ) ??
                                borderColor;

                            final surfaceRadius = BorderRadius.circular(radius);
                            final shadows = theme.elevation > 0
                                ? [
                                    BoxShadow(
                                      color: theme.shadowColor ??
                                          DynamicPillTheme.dark.shadowColor!,
                                      blurRadius: theme.elevation * 1.85,
                                      spreadRadius: -3.0,
                                      offset: Offset(0, theme.elevation * 0.55),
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
                                : null;

                            Widget surface = Container(
                              padding: padding,
                              decoration: BoxDecoration(
                                color: activeBg,
                                borderRadius: surfaceRadius,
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
                                boxShadow:
                                    theme.backdropBlur > 0 ? null : shadows,
                              ),
                              child: innerChild,
                            );

                            if (theme.backdropBlur > 0) {
                              surface = DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: surfaceRadius,
                                  boxShadow: shadows,
                                ),
                                child: ClipRRect(
                                  borderRadius: surfaceRadius,
                                  child: BackdropFilter(
                                    filter: ImageFilter.blur(
                                      sigmaX: theme.backdropBlur,
                                      sigmaY: theme.backdropBlur,
                                    ),
                                    child: surface,
                                  ),
                                ),
                              );
                            }

                            return surface;
                          },
                          child: child,
                        );
                      },
                      child: AnimatedSize(
                        duration: animDuration,
                        curve: theme.animationCurve,
                        alignment: Alignment.topCenter,
                        child: _MaybeIntrinsicWidth(
                          enabled: hugContent,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (entry.customBuilder != null)
                                entry.customBuilder!(
                                  context,
                                  entry,
                                  widget.isExpanded,
                                )
                              else
                                Builder(
                                  builder: (context) {
                                    final rowMaxWidth = maxWidth -
                                        padding
                                            .resolve(Directionality.maybeOf(
                                                    context) ??
                                                TextDirection.ltr)
                                            .horizontal;
                                    final row = _buildCompactHeaderRow(
                                      entry: entry,
                                      accent: accent,
                                      subColor: subColor,
                                      baseTitleStyle: baseTitleStyle,
                                      baseSubtitleStyle: baseSubtitleStyle,
                                      baseActionStyle: baseActionStyle,
                                      showPercentBadge: showPercentBadge,
                                      expandT: expandT,
                                      rowMaxWidth: rowMaxWidth,
                                    );
                                    if (rowMaxWidth < 160.0) {
                                      return FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: ConstrainedBox(
                                          constraints: const BoxConstraints(
                                            maxWidth: 160.0,
                                          ),
                                          child: row,
                                        ),
                                      );
                                    }
                                    return row;
                                  },
                                ),
                              if (hasProgressBar) ...[
                                const SizedBox(height: 10.0),
                                _ZeroIntrinsicWidth(
                                    child: PillLinearProgress(
                                  value: entry.progress!,
                                  accent: accent,
                                  trackColor: borderColor,
                                )),
                              ],
                              if (showCountdownBar) ...[
                                const SizedBox(height: 8.0),
                                _ZeroIntrinsicWidth(
                                    child: PillCountdownBar(
                                  generation: widget.controller.timerEpoch,
                                  totalDuration: entry.duration!,
                                  remainingDuration:
                                      widget.controller.remainingDuration ??
                                          entry.duration!,
                                  isPaused: widget.controller.isPaused,
                                  accent: accent,
                                  trackColor: borderColor,
                                )),
                              ],
                              if (activeExpandedChild != null &&
                                  (_expandController.value > 0.0 ||
                                      widget.isExpanded))
                                ClipRect(
                                  child: Align(
                                    alignment: Alignment.topCenter,
                                    heightFactor: expandT,
                                    child: FadeTransition(
                                      opacity: _expandedContentFade,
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
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCompactHeaderRow({
    required DynamicPillEntry entry,
    required Color accent,
    required Color subColor,
    required TextStyle baseTitleStyle,
    required TextStyle baseSubtitleStyle,
    required TextStyle baseActionStyle,
    required bool showPercentBadge,
    required double expandT,
    required double rowMaxWidth,
  }) {
    final leadingKey = entry.leading != null
        ? ValueKey<Object>(
            entry.leading!.key ?? identityHashCode(entry.leading))
        : ValueKey<String>('tone_${entry.tone.name}');

    final titleKey = ValueKey<String>('${entry.id ?? ''}|${entry.title}');

    return _NaturalWidthRow(
        child: Row(
      mainAxisSize: widget.isExpanded ? MainAxisSize.max : MainAxisSize.min,
      children: [
        Flexible(
          flex: 0,
          child: AnimatedSwitcher(
            duration: widget.reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 260),
            switchInCurve: Curves.easeOutBack,
            switchOutCurve: Curves.easeIn,
            transitionBuilder: (child, anim) => ScaleTransition(
              scale: Tween<double>(begin: 0.72, end: 1.0).animate(anim),
              child: FadeTransition(opacity: anim, child: child),
            ),
            child: KeyedSubtree(
              key: leadingKey,
              child: entry.leading ??
                  ToneLeadingIcon(
                    tone: entry.tone,
                    accent: accent,
                    progress: entry.progress,
                  ),
            ),
          ),
        ),
        const SizedBox(width: 10.0),
        Flexible(
          flex: 3,
          fit: widget.isExpanded ? FlexFit.tight : FlexFit.loose,
          // Title and subtitle are already in the pill's semantics label.
          child: ExcludeSemantics(
              child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AnimatedSwitcher(
                duration: widget.reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, anim) {
                  final isEntering = child.key == titleKey;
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
                layoutBuilder: (current, previous) => ClipRect(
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
                child: Text(
                  entry.title,
                  key: titleKey,
                  maxLines: widget.isExpanded ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: baseTitleStyle,
                ),
              ),
              if (entry.subtitle != null && entry.subtitle!.isNotEmpty) ...[
                const SizedBox(height: 2.0),
                Text(
                  entry.subtitle!,
                  maxLines: widget.isExpanded ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: baseSubtitleStyle,
                ),
              ],
            ],
          )),
        ),
        if (showPercentBadge) ...[
          const SizedBox(width: 8.0),
          Flexible(
            flex: 0,
            // The percentage is exposed as the pill's semantics value.
            child: ExcludeSemantics(
              child: ProgressPercentBadge(
                progress: entry.progress!,
                accent: accent,
              ),
            ),
          ),
        ],
        if (entry.actionLabel != null && entry.onAction != null) ...[
          const SizedBox(width: 8.0),
          // Natural width (so a hugging pill never squeezes it), capped to a
          // share of the row so narrow screens ellipsize instead of
          // overflowing.
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: math.max(48.0, rowMaxWidth * 0.36),
            ),
            // Own semantics node so screen readers can focus and activate it.
            child: Semantics(
              container: true,
              child: PillActionButton(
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
          ),
        ],
        if (widget.queueCount > 0) ...[
          const SizedBox(width: 8.0),
          Flexible(
            flex: 0,
            child: Semantics(
              label: '${widget.queueCount} more queued',
              excludeSemantics: true,
              child: QueueCountBadge(
                count: widget.queueCount,
                accent: accent,
              ),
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
                painter: PillGlyphPainter(
                  glyph: PillGlyph.chevronDown,
                  color: subColor,
                ),
              ),
            ),
          ),
        ],
      ],
    ));
  }
}

/// Applies [IntrinsicWidth] only when [enabled], so the expanded card (whose
/// arbitrary content may not support intrinsic sizing) is laid out normally.
class _MaybeIntrinsicWidth extends StatelessWidget {
  const _MaybeIntrinsicWidth({required this.enabled, required this.child});

  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      enabled ? IntrinsicWidth(child: child) : child;
}

/// Reports zero intrinsic width so a stretched bar takes the width of the
/// text row above it instead of influencing it.
class _ZeroIntrinsicWidth extends SingleChildRenderObjectWidget {
  const _ZeroIntrinsicWidth({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderZeroIntrinsicWidth();
}

class _RenderZeroIntrinsicWidth extends RenderProxyBox {
  @override
  double computeMinIntrinsicWidth(double height) => 0.0;

  @override
  double computeMaxIntrinsicWidth(double height) => 0.0;
}

/// Reports the sum of its row's children as the row's natural width.
///
/// A [Row]'s own intrinsic width scales flexible children by their flex
/// factors, which over-estimates how wide the pill needs to be. Summing the
/// children gives the exact content width, while layout still lets flexible
/// children shrink on narrow screens.
class _NaturalWidthRow extends SingleChildRenderObjectWidget {
  const _NaturalWidthRow({required Row super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderNaturalWidthRow();
}

class _RenderNaturalWidthRow extends RenderProxyBox {
  @override
  double computeMaxIntrinsicWidth(double height) {
    final flex = child;
    if (flex is! RenderFlex) return super.computeMaxIntrinsicWidth(height);
    var total = 0.0;
    for (final box in flex.getChildrenAsList()) {
      total += box.getMaxIntrinsicWidth(height);
    }
    return total;
  }
}
