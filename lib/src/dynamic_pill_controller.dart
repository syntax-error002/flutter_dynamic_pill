import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'dynamic_pill_entry.dart';
import 'dynamic_pill_registry.dart';

/// Manages the active [DynamicPillEntry], optional FIFO queue, expanded state,
/// auto-dismiss timer, countdown presets, and live progress stream
/// subscriptions.
class DynamicPillController extends ChangeNotifier {
  /// Creates a [DynamicPillController] with an optional default [queueMode].
  DynamicPillController({
    DynamicPillQueueMode queueMode = DynamicPillQueueMode.replace,
  }) : _queueMode = queueMode;

  DynamicPillQueueMode _queueMode;
  final List<DynamicPillEntry> _queue = <DynamicPillEntry>[];

  DynamicPillEntry? _entry;
  bool _isExpanded = false;
  bool _isPaused = false;
  bool _disposed = false;
  int _generation = 0;

  Timer? _dismissTimer;
  Timer? _countdownTicker;
  Duration? _remainingDuration;
  DateTime? _timerStartedAt;
  StreamSubscription<double>? _progressSub;

  /// Default queuing strategy used when an incoming entry does not specify
  /// [DynamicPillEntry.queueMode].
  DynamicPillQueueMode get queueMode => _queueMode;

  /// Updates the default queuing strategy for subsequent [show] calls.
  set queueMode(DynamicPillQueueMode value) {
    if (_queueMode == value) return;
    _queueMode = value;
    notifyListeners();
  }

  /// Currently presented pill entry, or `null` when hidden.
  DynamicPillEntry? get currentEntry => _entry;

  /// Unmodifiable view of queued entries waiting behind [currentEntry].
  List<DynamicPillEntry> get queue =>
      List<DynamicPillEntry>.unmodifiable(_queue);

  /// Number of entries currently waiting in the queue.
  int get queueCount => _queue.length;

  /// Whether a pill is currently visible.
  bool get isVisible => _entry != null;

  /// Whether the active pill is expanded to display [DynamicPillEntry.expandedChild].
  bool get isExpanded => _isExpanded && (_entry?.expandedChild != null);

  /// Whether the active auto-dismiss timer is currently paused.
  bool get isPaused => _isPaused;

  /// Remaining duration before the active pill auto-dismisses, or `null` if
  /// the active pill is persistent.
  Duration? get remainingDuration {
    final base = _remainingDuration;
    if (base == null || _entry == null) return null;
    if (_isPaused || _timerStartedAt == null) return base;
    final elapsed = DateTime.now().difference(_timerStartedAt!);
    final left = base - elapsed;
    return left > Duration.zero ? left : Duration.zero;
  }

  /// Current numeric generation incremented whenever the active entry changes
  /// or dismisses.
  int get generation => _generation;

  /// Displays [entry], honoring [DynamicPillEntry.id] in-place updates and
  /// [DynamicPillQueueMode] queuing rules.
  void show(DynamicPillEntry entry) {
    if (_disposed) return;

    // In-place update when the new entry shares the active entry's non-null id.
    if (_entry != null && entry.id != null && _entry!.id == entry.id) {
      _activateEntry(entry, preserveExpanded: true);
      return;
    }

    final effectiveMode = entry.queueMode ?? _queueMode;
    if (_entry != null && effectiveMode != DynamicPillQueueMode.replace) {
      if (entry.id != null) {
        final existingIdx = _queue.indexWhere((e) => e.id == entry.id);
        if (existingIdx != -1) {
          _queue[existingIdx] = entry;
          notifyListeners();
          return;
        }
      }
      _queue.add(entry);
      notifyListeners();
      return;
    }

    _activateEntry(entry, preserveExpanded: false);
  }

  void _activateEntry(
    DynamicPillEntry entry, {
    required bool preserveExpanded,
  }) {
    final isNewPresentation = !preserveExpanded;
    _generation++;
    _cancelTimer();
    _cancelCountdownTicker();
    _cancelProgressSubscription();

    _entry = entry;
    _isExpanded = preserveExpanded
        ? (_isExpanded && entry.expandedChild != null)
        : (entry.initiallyExpanded && entry.expandedChild != null);
    _isPaused = _isExpanded;
    _remainingDuration = entry.duration;

    if (isNewPresentation && entry.haptics) {
      _triggerHaptic(entry.tone);
    }

    _bindProgressStream(entry);
    _scheduleTimerIfNeeded();
    notifyListeners();
  }

  void _bindProgressStream(DynamicPillEntry entry) {
    final stream = entry.progressStream;
    if (stream == null) return;
    final token = _generation;
    _progressSub = stream.listen(
      (value) {
        if (_disposed || token != _generation) return;
        updateProgress(value);
      },
      onError: (_) {
        // Intentionally ignored so transient stream errors don't crash the HUD.
      },
    );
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
    bool showCountdown = false,
    DynamicPillQueueMode? queueMode,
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
        showCountdown: showCountdown,
        queueMode: queueMode,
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
    bool showCountdown = false,
    DynamicPillQueueMode? queueMode,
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
        showCountdown: showCountdown,
        queueMode: queueMode,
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
    bool showCountdown = false,
    DynamicPillQueueMode? queueMode,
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
        showCountdown: showCountdown,
        queueMode: queueMode,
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
    bool showCountdown = false,
    DynamicPillQueueMode? queueMode,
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
        showCountdown: showCountdown,
        queueMode: queueMode,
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
    DynamicPillQueueMode? queueMode,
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
        queueMode: queueMode,
        duration: null,
        dismissible: dismissible,
        haptics: haptics,
      ),
    );
  }

  /// Displays a live countdown timer pill that updates its formatted remaining
  /// time and auto-transitions when [duration] reaches zero.
  void timer(
    String title, {
    required Duration duration,
    String? id,
    String Function(Duration remaining)? subtitleBuilder,
    DynamicPillTone tone = DynamicPillTone.info,
    String? completedTitle,
    String? completedSubtitle,
    DynamicPillTone completedTone = DynamicPillTone.success,
    Duration? completedDuration = DynamicPillEntry.defaultDuration,
    String? actionLabel,
    VoidCallback? onAction,
    Widget? expandedChild,
    bool dismissible = true,
    DynamicPillQueueMode? queueMode,
    bool haptics = true,
  }) {
    final safeDuration = duration < Duration.zero ? Duration.zero : duration;
    final totalMs = safeDuration.inMilliseconds;

    String formatRemaining(Duration left) {
      if (subtitleBuilder != null) return subtitleBuilder(left);
      final totalSeconds = (left.inMilliseconds / 1000).ceil();
      final minutes = totalSeconds ~/ 60;
      final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
      return '$minutes:$seconds remaining';
    }

    show(
      DynamicPillEntry(
        id: id,
        tone: tone,
        title: title,
        subtitle: formatRemaining(safeDuration),
        progress: totalMs > 0 ? 1.0 : 0.0,
        actionLabel: actionLabel,
        onAction: onAction,
        expandedChild: expandedChild,
        dismissible: dismissible,
        queueMode: queueMode,
        duration: null,
        haptics: haptics,
      ),
    );

    if (totalMs <= 0) {
      if (completedTitle != null) {
        show(
          DynamicPillEntry(
            id: id,
            tone: completedTone,
            title: completedTitle,
            subtitle: completedSubtitle,
            duration: completedDuration,
            haptics: haptics,
          ),
        );
      } else {
        dismiss();
      }
      return;
    }

    final token = _generation;
    var remaining = safeDuration;
    const tick = Duration(milliseconds: 200);
    _countdownTicker = Timer.periodic(
      tick,
      (t) {
        if (_disposed || token != _generation || _entry == null) {
          t.cancel();
          return;
        }
        remaining -= tick;
        if (remaining <= Duration.zero) {
          t.cancel();
          if (completedTitle != null) {
            show(
              DynamicPillEntry(
                id: id,
                tone: completedTone,
                title: completedTitle,
                subtitle: completedSubtitle,
                duration: completedDuration,
                haptics: haptics,
              ),
            );
          } else {
            dismiss();
          }
          return;
        }

        final fraction = (remaining.inMilliseconds / totalMs).clamp(0.0, 1.0);
        _entry = _entry!.copyWith(
          progress: fraction,
          subtitle: formatRemaining(remaining),
        );
        notifyListeners();
      },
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
    String? id,
    String? loadingSubtitle,
    String? successTitle,
    String? successSubtitle,
    String Function(T result)? onSuccess,
    String? Function(T result)? onSuccessSubtitle,
    String? errorTitle,
    String? errorSubtitle,
    String Function(Object error)? onError,
    String? Function(Object error)? onErrorSubtitle,
    DynamicPillQueueMode? queueMode,
    Duration resultDuration = DynamicPillEntry.defaultDuration,
    bool haptics = true,
  }) async {
    loading(
      loadingTitle,
      id: id,
      subtitle: loadingSubtitle,
      queueMode: queueMode,
      haptics: haptics,
    );
    final token = _generation;

    try {
      final result = await task();
      if (!_disposed && token == _generation) {
        success(
          onSuccess?.call(result) ?? successTitle ?? 'Done',
          id: id,
          subtitle: onSuccessSubtitle?.call(result) ?? successSubtitle,
          duration: resultDuration,
          haptics: haptics,
        );
      }
      return result;
    } catch (err) {
      if (!_disposed && token == _generation) {
        error(
          onError?.call(err) ?? errorTitle ?? 'Something went wrong',
          id: id,
          subtitle: onErrorSubtitle?.call(err) ?? errorSubtitle,
          duration: resultDuration,
          haptics: haptics,
        );
      }
      rethrow;
    }
  }

  /// Like [run], but catches errors after morphing to the error pill and
  /// returns `null` instead of rethrowing.
  Future<T?> runSafely<T>(
    String loadingTitle,
    Future<T> Function() task, {
    String? id,
    String? loadingSubtitle,
    String? successTitle,
    String? successSubtitle,
    String Function(T result)? onSuccess,
    String? Function(T result)? onSuccessSubtitle,
    String? errorTitle,
    String? errorSubtitle,
    String Function(Object error)? onError,
    String? Function(Object error)? onErrorSubtitle,
    DynamicPillQueueMode? queueMode,
    Duration resultDuration = DynamicPillEntry.defaultDuration,
    bool haptics = true,
  }) async {
    try {
      return await run<T>(
        loadingTitle,
        task,
        id: id,
        loadingSubtitle: loadingSubtitle,
        successTitle: successTitle,
        successSubtitle: successSubtitle,
        onSuccess: onSuccess,
        onSuccessSubtitle: onSuccessSubtitle,
        errorTitle: errorTitle,
        errorSubtitle: errorSubtitle,
        onError: onError,
        onErrorSubtitle: onErrorSubtitle,
        queueMode: queueMode,
        resultDuration: resultDuration,
        haptics: haptics,
      );
    } catch (_) {
      return null;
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
    final previousStream = _entry!.progressStream;
    _entry = transform(_entry!);
    if (!identical(previousStream, _entry!.progressStream)) {
      _cancelProgressSubscription();
      _bindProgressStream(_entry!);
    }
    if (resetTimer) {
      _remainingDuration = _entry!.duration;
      _cancelTimer();
      _scheduleTimerIfNeeded();
    }
    notifyListeners();
  }

  /// Updates either the active pill or a queued pill matching [id].
  ///
  /// Returns `true` if an entry with [id] was found and updated.
  bool updateById(
    String id,
    DynamicPillEntry Function(DynamicPillEntry current) transform, {
    bool resetTimer = false,
  }) {
    if (_disposed) return false;
    if (_entry?.id == id) {
      updateEntry(transform, resetTimer: resetTimer);
      return true;
    }
    final idx = _queue.indexWhere((e) => e.id == id);
    if (idx != -1) {
      _queue[idx] = transform(_queue[idx]);
      notifyListeners();
      return true;
    }
    return false;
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
    notifyListeners();
  }

  /// Resumes a paused auto-dismiss countdown.
  void resumeTimer() {
    if (_disposed || !_isPaused) return;
    _isPaused = false;
    _scheduleTimerIfNeeded();
    notifyListeners();
  }

  /// Dismisses the currently visible pill (or only entries matching [id] when
  /// [id] is provided), promoting the next queued pill if present.
  void dismiss({String? id}) {
    if (_disposed) return;

    if (id != null) {
      final beforeLen = _queue.length;
      _queue.removeWhere((e) => e.id == id);
      final removedQueued = _queue.length != beforeLen;
      if (_entry?.id != id) {
        if (removedQueued) {
          notifyListeners();
        }
        return;
      }
    }

    if (_entry == null) return;
    final dismissed = _entry;

    if (_queue.isNotEmpty) {
      final next = _queue.removeAt(0);
      _activateEntry(next, preserveExpanded: false);
      dismissed?.onDismissed?.call();
      return;
    }

    _generation++;
    _cancelTimer();
    _cancelCountdownTicker();
    _cancelProgressSubscription();
    _entry = null;
    _isExpanded = false;
    _isPaused = false;
    _remainingDuration = null;
    notifyListeners();
    dismissed?.onDismissed?.call();
  }

  /// Clears all pending queued entries without dismissing the active pill.
  void clearQueue() {
    if (_disposed || _queue.isEmpty) return;
    _queue.clear();
    notifyListeners();
  }

  /// Clears all pending queued entries and dismisses the active pill.
  void dismissAll() {
    if (_disposed) return;
    _queue.clear();
    dismiss();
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

  void _cancelCountdownTicker() {
    _countdownTicker?.cancel();
    _countdownTicker = null;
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
    _cancelCountdownTicker();
    _cancelProgressSubscription();
    _queue.clear();
    super.dispose();
  }
}

/// Global convenience facade bound to the active `DynamicPillScope`.
///
/// Wrap your app once in `DynamicPillScope` (typically in
/// `MaterialApp.builder`), then call `DynamicPill.success(...)`,
/// `DynamicPill.loading(...)`, or `DynamicPill.run(...)` from anywhere without
/// needing a [BuildContext].
abstract final class DynamicPill {
  /// Currently attached global [DynamicPillController], if a
  /// `DynamicPillScope` is mounted.
  static DynamicPillController? get maybeController =>
      DynamicPillRegistry.activeController;

  /// Currently visible entry on the global controller, if any.
  static DynamicPillEntry? get currentEntry =>
      DynamicPillRegistry.activeController?.currentEntry;

  /// Whether a pill is currently visible on the global controller.
  static bool get isVisible =>
      DynamicPillRegistry.activeController?.isVisible ?? false;

  /// Whether the active pill on the global controller is expanded.
  static bool get isExpanded =>
      DynamicPillRegistry.activeController?.isExpanded ?? false;

  /// Number of pending entries queued on the global controller.
  static int get queueCount =>
      DynamicPillRegistry.activeController?.queueCount ?? 0;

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
    bool showCountdown = false,
    DynamicPillQueueMode? queueMode,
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
        showCountdown: showCountdown,
        queueMode: queueMode,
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
    bool showCountdown = false,
    DynamicPillQueueMode? queueMode,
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
        showCountdown: showCountdown,
        queueMode: queueMode,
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
    bool showCountdown = false,
    DynamicPillQueueMode? queueMode,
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
        showCountdown: showCountdown,
        queueMode: queueMode,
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
    bool showCountdown = false,
    DynamicPillQueueMode? queueMode,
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
        showCountdown: showCountdown,
        queueMode: queueMode,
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
    DynamicPillQueueMode? queueMode,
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
        queueMode: queueMode,
        dismissible: dismissible,
        haptics: haptics,
      );

  /// Displays a live countdown timer pill.
  static void timer(
    String title, {
    required Duration duration,
    String? id,
    String Function(Duration remaining)? subtitleBuilder,
    DynamicPillTone tone = DynamicPillTone.info,
    String? completedTitle,
    String? completedSubtitle,
    DynamicPillTone completedTone = DynamicPillTone.success,
    Duration? completedDuration = DynamicPillEntry.defaultDuration,
    String? actionLabel,
    VoidCallback? onAction,
    Widget? expandedChild,
    bool dismissible = true,
    DynamicPillQueueMode? queueMode,
    bool haptics = true,
    DynamicPillController? controller,
  }) =>
      _resolve(controller).timer(
        title,
        duration: duration,
        id: id,
        subtitleBuilder: subtitleBuilder,
        tone: tone,
        completedTitle: completedTitle,
        completedSubtitle: completedSubtitle,
        completedTone: completedTone,
        completedDuration: completedDuration,
        actionLabel: actionLabel,
        onAction: onAction,
        expandedChild: expandedChild,
        dismissible: dismissible,
        queueMode: queueMode,
        haptics: haptics,
      );

  /// Executes [task] with a loading pill that automatically morphs to success
  /// or error when [task] completes.
  static Future<T> run<T>(
    String loadingTitle,
    Future<T> Function() task, {
    String? id,
    String? loadingSubtitle,
    String? successTitle,
    String? successSubtitle,
    String Function(T result)? onSuccess,
    String? Function(T result)? onSuccessSubtitle,
    String? errorTitle,
    String? errorSubtitle,
    String Function(Object error)? onError,
    String? Function(Object error)? onErrorSubtitle,
    DynamicPillQueueMode? queueMode,
    Duration resultDuration = DynamicPillEntry.defaultDuration,
    bool haptics = true,
    DynamicPillController? controller,
  }) =>
      _resolve(controller).run(
        loadingTitle,
        task,
        id: id,
        loadingSubtitle: loadingSubtitle,
        successTitle: successTitle,
        successSubtitle: successSubtitle,
        onSuccess: onSuccess,
        onSuccessSubtitle: onSuccessSubtitle,
        errorTitle: errorTitle,
        errorSubtitle: errorSubtitle,
        onError: onError,
        onErrorSubtitle: onErrorSubtitle,
        queueMode: queueMode,
        resultDuration: resultDuration,
        haptics: haptics,
      );

  /// Like [run], but catches errors after morphing to the error pill and
  /// returns `null` instead of rethrowing.
  static Future<T?> runSafely<T>(
    String loadingTitle,
    Future<T> Function() task, {
    String? id,
    String? loadingSubtitle,
    String? successTitle,
    String? successSubtitle,
    String Function(T result)? onSuccess,
    String? Function(T result)? onSuccessSubtitle,
    String? errorTitle,
    String? errorSubtitle,
    String Function(Object error)? onError,
    String? Function(Object error)? onErrorSubtitle,
    DynamicPillQueueMode? queueMode,
    Duration resultDuration = DynamicPillEntry.defaultDuration,
    bool haptics = true,
    DynamicPillController? controller,
  }) =>
      _resolve(controller).runSafely(
        loadingTitle,
        task,
        id: id,
        loadingSubtitle: loadingSubtitle,
        successTitle: successTitle,
        successSubtitle: successSubtitle,
        onSuccess: onSuccess,
        onSuccessSubtitle: onSuccessSubtitle,
        errorTitle: errorTitle,
        errorSubtitle: errorSubtitle,
        onError: onError,
        onErrorSubtitle: onErrorSubtitle,
        queueMode: queueMode,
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

  /// Replaces fields of the active pill in-place without resetting its timer
  /// unless [resetTimer] is `true`.
  static void updateEntry(
    DynamicPillEntry Function(DynamicPillEntry current) transform, {
    bool resetTimer = false,
    DynamicPillController? controller,
  }) =>
      _resolve(controller).updateEntry(transform, resetTimer: resetTimer);

  /// Updates either the active pill or a queued pill matching [id].
  static bool updateById(
    String id,
    DynamicPillEntry Function(DynamicPillEntry current) transform, {
    bool resetTimer = false,
    DynamicPillController? controller,
  }) =>
      _resolve(controller).updateById(id, transform, resetTimer: resetTimer);

  /// Expands the active pill when `expandedChild` is present.
  static void expand({DynamicPillController? controller}) =>
      _resolve(controller).expand();

  /// Collapses the active pill back to compact mode.
  static void collapse({DynamicPillController? controller}) =>
      _resolve(controller).collapse();

  /// Toggles the expanded state of the active pill.
  static void toggleExpanded({DynamicPillController? controller}) =>
      _resolve(controller).toggleExpanded();

  /// Dismisses the active pill (or only entries matching [id] when provided).
  static void dismiss({String? id, DynamicPillController? controller}) =>
      _resolve(controller).dismiss(id: id);

  /// Clears all pending queued entries without dismissing the active pill.
  static void clearQueue({DynamicPillController? controller}) =>
      _resolve(controller).clearQueue();

  /// Clears all pending queued entries and dismisses the active pill.
  static void dismissAll({DynamicPillController? controller}) =>
      _resolve(controller).dismissAll();
}
