import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'dynamic_pill_entry.dart';
import 'dynamic_pill_registry.dart';

/// Manages the active [DynamicPillEntry], expanded state, auto-dismiss timer,
/// and live progress stream subscriptions.
class DynamicPillController extends ChangeNotifier {
  DynamicPillEntry? _entry;
  bool _isExpanded = false;
  bool _isPaused = false;
  bool _disposed = false;
  int _generation = 0;

  Timer? _dismissTimer;
  Duration? _remainingDuration;
  DateTime? _timerStartedAt;
  StreamSubscription<double>? _progressSub;

  /// Currently presented pill entry, or `null` when hidden.
  DynamicPillEntry? get currentEntry => _entry;

  /// Whether a pill is currently visible.
  bool get isVisible => _entry != null;

  /// Whether the active pill is expanded to display [DynamicPillEntry.expandedChild].
  bool get isExpanded => _isExpanded && (_entry?.expandedChild != null);

  /// Current numeric generation incremented whenever [show] or [dismiss]
  /// transitions the active entry.
  int get generation => _generation;

  /// Displays [entry], smoothly morphing from any active pill.
  void show(DynamicPillEntry entry) {
    if (_disposed) return;

    _generation++;
    _cancelTimer();
    _cancelProgressSubscription();

    _entry = entry;
    _isExpanded = entry.initiallyExpanded && entry.expandedChild != null;
    _isPaused = _isExpanded;
    _remainingDuration = entry.duration;

    if (entry.haptics) {
      _triggerHaptic(entry.tone);
    }

    if (entry.progressStream != null) {
      final token = _generation;
      _progressSub = entry.progressStream!.listen(
        (value) {
          if (_disposed || token != _generation) return;
          updateProgress(value);
        },
        onError: (_) {
          // Intentionally ignored so transient stream errors don't crash the HUD.
        },
      );
    }

    _scheduleTimerIfNeeded();
    notifyListeners();
  }

  /// Displays an informational pill.
  void info(
    String title, {
    String? id,
    String? subtitle,
    Widget? leading,
    Widget? trailing,
    String? actionLabel,
    VoidCallback? onAction,
    bool dismissOnAction = true,
    Widget? expandedChild,
    Duration? duration = DynamicPillEntry.defaultDuration,
    bool haptics = true,
  }) {
    show(
      DynamicPillEntry(
        id: id,
        tone: DynamicPillTone.info,
        title: title,
        subtitle: subtitle,
        leading: leading,
        trailing: trailing,
        actionLabel: actionLabel,
        onAction: onAction,
        dismissOnAction: dismissOnAction,
        expandedChild: expandedChild,
        duration: duration,
        haptics: haptics,
      ),
    );
  }

  /// Displays a success confirmation pill.
  void success(
    String title, {
    String? id,
    String? subtitle,
    Widget? leading,
    Widget? trailing,
    String? actionLabel,
    VoidCallback? onAction,
    bool dismissOnAction = true,
    Widget? expandedChild,
    Duration? duration = DynamicPillEntry.defaultDuration,
    bool haptics = true,
  }) {
    show(
      DynamicPillEntry(
        id: id,
        tone: DynamicPillTone.success,
        title: title,
        subtitle: subtitle,
        leading: leading,
        trailing: trailing,
        actionLabel: actionLabel,
        onAction: onAction,
        dismissOnAction: dismissOnAction,
        expandedChild: expandedChild,
        duration: duration,
        haptics: haptics,
      ),
    );
  }

  /// Displays a warning notice pill.
  void warning(
    String title, {
    String? id,
    String? subtitle,
    Widget? leading,
    Widget? trailing,
    String? actionLabel,
    VoidCallback? onAction,
    bool dismissOnAction = true,
    Widget? expandedChild,
    Duration? duration = DynamicPillEntry.defaultDuration,
    bool haptics = true,
  }) {
    show(
      DynamicPillEntry(
        id: id,
        tone: DynamicPillTone.warning,
        title: title,
        subtitle: subtitle,
        leading: leading,
        trailing: trailing,
        actionLabel: actionLabel,
        onAction: onAction,
        dismissOnAction: dismissOnAction,
        expandedChild: expandedChild,
        duration: duration,
        haptics: haptics,
      ),
    );
  }

  /// Displays an error alert pill.
  void error(
    String title, {
    String? id,
    String? subtitle,
    Widget? leading,
    Widget? trailing,
    String? actionLabel,
    VoidCallback? onAction,
    bool dismissOnAction = true,
    Widget? expandedChild,
    Duration? duration = const Duration(seconds: 4),
    bool haptics = true,
  }) {
    show(
      DynamicPillEntry(
        id: id,
        tone: DynamicPillTone.error,
        title: title,
        subtitle: subtitle,
        leading: leading,
        trailing: trailing,
        actionLabel: actionLabel,
        onAction: onAction,
        dismissOnAction: dismissOnAction,
        expandedChild: expandedChild,
        duration: duration,
        haptics: haptics,
      ),
    );
  }

  /// Displays a persistent loading pill with optional [progress] or
  /// [progressStream].
  void loading(
    String title, {
    String? id,
    String? subtitle,
    double? progress,
    Stream<double>? progressStream,
    Widget? leading,
    Widget? trailing,
    Widget? expandedChild,
    bool dismissible = false,
    bool haptics = true,
  }) {
    show(
      DynamicPillEntry(
        id: id,
        tone: DynamicPillTone.loading,
        title: title,
        subtitle: subtitle,
        progress: progress,
        progressStream: progressStream,
        leading: leading,
        trailing: trailing,
        expandedChild: expandedChild,
        duration: null,
        dismissible: dismissible,
        haptics: haptics,
      ),
    );
  }

  /// Runs an asynchronous [task] while displaying a loading pill, then morphs
  /// in-place to a success or error pill when [task] settles.
  ///
  /// If another pill replaces this loading pill before [task] finishes, the
  /// completion result will not overwrite the newer pill.
  Future<T> run<T>(
    String loadingTitle,
    Future<T> Function() task, {
    String? loadingSubtitle,
    String? successTitle,
    String Function(T result)? onSuccess,
    String? errorTitle,
    String Function(Object error)? onError,
    Duration resultDuration = DynamicPillEntry.defaultDuration,
    bool haptics = true,
  }) async {
    loading(
      loadingTitle,
      subtitle: loadingSubtitle,
      haptics: haptics,
    );
    final token = _generation;

    try {
      final result = await task();
      if (!_disposed && token == _generation) {
        success(
          onSuccess?.call(result) ?? successTitle ?? 'Done',
          duration: resultDuration,
          haptics: haptics,
        );
      }
      return result;
    } catch (err) {
      if (!_disposed && token == _generation) {
        error(
          onError?.call(err) ?? errorTitle ?? 'Something went wrong',
          duration: resultDuration,
          haptics: haptics,
        );
      }
      rethrow;
    }
  }

  /// Updates the progress (and optionally [title] or [subtitle]) on the active
  /// pill without triggering an entrance animation.
  void updateProgress(
    double? progress, {
    String? title,
    String? subtitle,
  }) {
    if (_disposed || _entry == null) return;
    if (progress != null && !progress.isFinite) return;
    final clamped = progress?.clamp(0.0, 1.0);
    _entry = _entry!.copyWith(
      progress: clamped,
      clearProgress: progress == null,
      title: title,
      subtitle: subtitle,
    );
    notifyListeners();
  }

  /// Replaces fields of the active pill in-place without resetting the timer
  /// unless [resetTimer] is `true`.
  void updateEntry(
    DynamicPillEntry Function(DynamicPillEntry current) transform, {
    bool resetTimer = false,
  }) {
    if (_disposed || _entry == null) return;
    _entry = transform(_entry!);
    if (resetTimer) {
      _remainingDuration = _entry!.duration;
      _cancelTimer();
      _scheduleTimerIfNeeded();
    }
    notifyListeners();
  }

  /// Expands the active pill when [DynamicPillEntry.expandedChild] is present.
  void expand() {
    if (_disposed || _entry?.expandedChild == null || _isExpanded) return;
    _isExpanded = true;
    pauseTimer();
    notifyListeners();
  }

  /// Collapses an expanded pill back to its compact capsule form.
  void collapse() {
    if (_disposed || !_isExpanded) return;
    _isExpanded = false;
    resumeTimer();
    notifyListeners();
  }

  /// Toggles between compact and expanded states when
  /// [DynamicPillEntry.expandedChild] is present.
  void toggleExpanded() {
    if (_isExpanded) {
      collapse();
    } else {
      expand();
    }
  }

  /// Pauses the auto-dismiss countdown (for example, on hover or press).
  void pauseTimer() {
    if (_disposed || _isPaused) return;
    _isPaused = true;
    if (_dismissTimer != null &&
        _timerStartedAt != null &&
        _remainingDuration != null) {
      final elapsed = DateTime.now().difference(_timerStartedAt!);
      final left = _remainingDuration! - elapsed;
      _remainingDuration = left > Duration.zero ? left : Duration.zero;
    }
    _cancelTimer();
  }

  /// Resumes a paused auto-dismiss countdown.
  void resumeTimer() {
    if (_disposed || !_isPaused) return;
    _isPaused = false;
    _scheduleTimerIfNeeded();
  }

  /// Dismisses the currently visible pill, if any.
  void dismiss() {
    if (_disposed || _entry == null) return;
    final dismissed = _entry;
    _generation++;
    _cancelTimer();
    _cancelProgressSubscription();
    _entry = null;
    _isExpanded = false;
    _isPaused = false;
    _remainingDuration = null;
    notifyListeners();
    dismissed?.onDismissed?.call();
  }

  void _scheduleTimerIfNeeded() {
    final duration = _remainingDuration;
    if (duration == null || _isPaused || _entry == null) return;
    if (duration <= Duration.zero) {
      dismiss();
      return;
    }
    _timerStartedAt = DateTime.now();
    _dismissTimer = Timer(duration, dismiss);
  }

  void _cancelTimer() {
    _dismissTimer?.cancel();
    _dismissTimer = null;
    _timerStartedAt = null;
  }

  void _cancelProgressSubscription() {
    _progressSub?.cancel();
    _progressSub = null;
  }

  void _triggerHaptic(DynamicPillTone tone) {
    if (kIsWeb) return;
    try {
      switch (tone) {
        case DynamicPillTone.success:
        case DynamicPillTone.warning:
          HapticFeedback.lightImpact();
        case DynamicPillTone.error:
          HapticFeedback.mediumImpact();
        case DynamicPillTone.neutral:
        case DynamicPillTone.info:
        case DynamicPillTone.loading:
          HapticFeedback.selectionClick();
      }
    } catch (_) {
      // Ignore platforms without haptic channels (for example, widget tests or desktop).
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelTimer();
    _cancelProgressSubscription();
    super.dispose();
  }
}

/// Global convenience facade bound to the active [DynamicPillScope].
///
/// Wrap your app once in [DynamicPillScope] (typically in
/// `MaterialApp.builder`), then call `DynamicPill.success(...)`,
/// `DynamicPill.loading(...)`, or `DynamicPill.run(...)` from anywhere without
/// needing a [BuildContext].
abstract final class DynamicPill {
  /// Currently attached global [DynamicPillController], if a
  /// `DynamicPillScope` is mounted.
  static DynamicPillController? get maybeController =>
      DynamicPillRegistry.activeController;

  /// Clears any global controller binding. Useful in automated tests.
  @visibleForTesting
  static void reset() {
    DynamicPillRegistry.reset();
  }

  static DynamicPillController _resolve([DynamicPillController? override]) {
    final target = override ?? DynamicPillRegistry.activeController;
    if (target == null) {
      throw StateError(
        'No DynamicPillScope is currently mounted. Wrap your app in '
        'DynamicPillScope (e.g., inside MaterialApp.builder) or pass an '
        'explicit DynamicPillController.',
      );
    }
    return target;
  }

  /// Displays [entry] on the active pill scope (or [controller]).
  static void show(
    DynamicPillEntry entry, {
    DynamicPillController? controller,
  }) =>
      _resolve(controller).show(entry);

  /// Displays an informational pill.
  static void info(
    String title, {
    String? id,
    String? subtitle,
    Widget? leading,
    Widget? trailing,
    String? actionLabel,
    VoidCallback? onAction,
    bool dismissOnAction = true,
    Widget? expandedChild,
    Duration? duration = DynamicPillEntry.defaultDuration,
    bool haptics = true,
    DynamicPillController? controller,
  }) =>
      _resolve(controller).info(
        title,
        id: id,
        subtitle: subtitle,
        leading: leading,
        trailing: trailing,
        actionLabel: actionLabel,
        onAction: onAction,
        dismissOnAction: dismissOnAction,
        expandedChild: expandedChild,
        duration: duration,
        haptics: haptics,
      );

  /// Displays a success pill.
  static void success(
    String title, {
    String? id,
    String? subtitle,
    Widget? leading,
    Widget? trailing,
    String? actionLabel,
    VoidCallback? onAction,
    bool dismissOnAction = true,
    Widget? expandedChild,
    Duration? duration = DynamicPillEntry.defaultDuration,
    bool haptics = true,
    DynamicPillController? controller,
  }) =>
      _resolve(controller).success(
        title,
        id: id,
        subtitle: subtitle,
        leading: leading,
        trailing: trailing,
        actionLabel: actionLabel,
        onAction: onAction,
        dismissOnAction: dismissOnAction,
        expandedChild: expandedChild,
        duration: duration,
        haptics: haptics,
      );

  /// Displays a warning pill.
  static void warning(
    String title, {
    String? id,
    String? subtitle,
    Widget? leading,
    Widget? trailing,
    String? actionLabel,
    VoidCallback? onAction,
    bool dismissOnAction = true,
    Widget? expandedChild,
    Duration? duration = DynamicPillEntry.defaultDuration,
    bool haptics = true,
    DynamicPillController? controller,
  }) =>
      _resolve(controller).warning(
        title,
        id: id,
        subtitle: subtitle,
        leading: leading,
        trailing: trailing,
        actionLabel: actionLabel,
        onAction: onAction,
        dismissOnAction: dismissOnAction,
        expandedChild: expandedChild,
        duration: duration,
        haptics: haptics,
      );

  /// Displays an error pill.
  static void error(
    String title, {
    String? id,
    String? subtitle,
    Widget? leading,
    Widget? trailing,
    String? actionLabel,
    VoidCallback? onAction,
    bool dismissOnAction = true,
    Widget? expandedChild,
    Duration? duration = const Duration(seconds: 4),
    bool haptics = true,
    DynamicPillController? controller,
  }) =>
      _resolve(controller).error(
        title,
        id: id,
        subtitle: subtitle,
        leading: leading,
        trailing: trailing,
        actionLabel: actionLabel,
        onAction: onAction,
        dismissOnAction: dismissOnAction,
        expandedChild: expandedChild,
        duration: duration,
        haptics: haptics,
      );

  /// Displays a persistent loading pill.
  static void loading(
    String title, {
    String? id,
    String? subtitle,
    double? progress,
    Stream<double>? progressStream,
    Widget? leading,
    Widget? trailing,
    Widget? expandedChild,
    bool dismissible = false,
    bool haptics = true,
    DynamicPillController? controller,
  }) =>
      _resolve(controller).loading(
        title,
        id: id,
        subtitle: subtitle,
        progress: progress,
        progressStream: progressStream,
        leading: leading,
        trailing: trailing,
        expandedChild: expandedChild,
        dismissible: dismissible,
        haptics: haptics,
      );

  /// Executes [task] with a loading pill that automatically morphs to success
  /// or error when [task] completes.
  static Future<T> run<T>(
    String loadingTitle,
    Future<T> Function() task, {
    String? loadingSubtitle,
    String? successTitle,
    String Function(T result)? onSuccess,
    String? errorTitle,
    String Function(Object error)? onError,
    Duration resultDuration = DynamicPillEntry.defaultDuration,
    bool haptics = true,
    DynamicPillController? controller,
  }) =>
      _resolve(controller).run(
        loadingTitle,
        task,
        loadingSubtitle: loadingSubtitle,
        successTitle: successTitle,
        onSuccess: onSuccess,
        errorTitle: errorTitle,
        onError: onError,
        resultDuration: resultDuration,
        haptics: haptics,
      );

  /// Updates the progress on the currently visible pill.
  static void updateProgress(
    double? progress, {
    String? title,
    String? subtitle,
    DynamicPillController? controller,
  }) =>
      _resolve(controller).updateProgress(
        progress,
        title: title,
        subtitle: subtitle,
      );

  /// Expands the active pill when `expandedChild` is present.
  static void expand({DynamicPillController? controller}) =>
      _resolve(controller).expand();

  /// Collapses the active pill back to compact mode.
  static void collapse({DynamicPillController? controller}) =>
      _resolve(controller).collapse();

  /// Toggles the expanded state of the active pill.
  static void toggleExpanded({DynamicPillController? controller}) =>
      _resolve(controller).toggleExpanded();

  /// Dismisses the currently visible pill.
  static void dismiss({DynamicPillController? controller}) =>
      _resolve(controller).dismiss();
}
