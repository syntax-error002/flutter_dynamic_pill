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
  bool _pausedByUser = false;
  bool _disposed = false;
  int _generation = 0;
  int _timerEpoch = 0;
  int _runCounter = 0;

  /// Countdown configuration attached to entries created by [timer]. Looked
  /// up by entry identity when an entry becomes active, so a queued timer only
  /// starts ticking once it is actually on screen.
  final Expando<_CountdownSpec> _countdownSpecs = Expando<_CountdownSpec>();

  Timer? _dismissTimer;
  Timer? _countdownTicker;
  Duration? _remainingDuration;
  // Monotonic clock for the running dismiss timer: unaffected by the user
  // or the network changing the device's wall-clock time.
  final Stopwatch _timerClock = Stopwatch();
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

  /// Whether the active auto-dismiss timer is currently paused, either
  /// explicitly through [pauseTimer] or because the pill is expanded.
  bool get isPaused => _entry != null && (_pausedByUser || isExpanded);

  /// Remaining duration before the active pill auto-dismisses, or `null` if
  /// the active pill is persistent.
  Duration? get remainingDuration {
    final base = _remainingDuration;
    if (base == null || _entry == null) return null;
    if (isPaused || !_timerClock.isRunning) return base;
    final elapsed = _timerClock.elapsed;
    final left = base - elapsed;
    return left > Duration.zero ? left : Duration.zero;
  }

  /// Current numeric generation incremented whenever the active entry changes
  /// or dismisses.
  int get generation => _generation;

  /// Incremented whenever the auto-dismiss countdown restarts from the full
  /// [DynamicPillEntry.duration] (a new pill, an in-place update, or
  /// [updateEntry] with `resetTimer: true`). Countdown indicators use it to
  /// re-sync.
  int get timerEpoch => _timerEpoch;

  /// Displays [entry], honoring [DynamicPillEntry.id] in-place updates and
  /// [DynamicPillQueueMode] queuing rules.
  void show(DynamicPillEntry entry) {
    if (_disposed) return;

    // In-place update when the new entry shares the active entry's non-null id.
    if (_entry != null && entry.id != null && _entry!.id == entry.id) {
      _activateEntry(entry, inPlace: true);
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

    _activateEntry(entry, inPlace: false);
  }

  void _activateEntry(
    DynamicPillEntry entry, {
    required bool inPlace,
  }) {
    final previous = _entry;
    // Keep listening when an in-place update carries the same stream: most
    // streams are single-subscription and cannot be listened to twice.
    final keepStream = inPlace &&
        _progressSub != null &&
        entry.progressStream != null &&
        identical(previous?.progressStream, entry.progressStream);
    _generation++;
    _timerEpoch++;
    _cancelTimer();
    _cancelCountdownTicker();
    if (!keepStream) _cancelProgressSubscription();

    _entry = entry;
    _isExpanded = inPlace
        ? (_isExpanded && entry.expandedChild != null)
        : (entry.initiallyExpanded && entry.expandedChild != null);
    if (!inPlace) {
      // A brand-new presentation starts with a running timer. Hover/drag
      // holds are re-applied by the scope if the pointer is still on the pill.
      _pausedByUser = false;
    }
    _remainingDuration = entry.duration;

    // Fire haptics for new presentations, and for in-place morphs that change
    // meaning (for example loading -> success), but not for progress updates.
    final toneChanged = previous == null || previous.tone != entry.tone;
    if (entry.haptics && (!inPlace || toneChanged)) {
      _triggerHaptic(entry.tone);
    }

    if (!keepStream) _bindProgressStream(entry);
    _startCountdownIfNeeded(entry);
    _scheduleTimerIfNeeded();
    notifyListeners();
  }

  void _bindProgressStream(DynamicPillEntry entry) {
    final stream = entry.progressStream;
    if (stream == null) return;
    late final StreamSubscription<double> sub;
    sub = stream.listen(
      (value) {
        if (_disposed || !identical(_progressSub, sub)) return;
        updateProgress(value);
      },
      onError: (_) {
        // Intentionally ignored so transient stream errors don't crash the HUD.
      },
    );
    _progressSub = sub;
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
    Duration? duration = DynamicPillEntry.errorDuration,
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

    String formatRemaining(Duration left) {
      if (subtitleBuilder != null) return subtitleBuilder(left);
      final totalSeconds = (left.inMilliseconds / 1000).ceil();
      final minutes = totalSeconds ~/ 60;
      final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
      return '$minutes:$seconds remaining';
    }

    final completedEntry = completedTitle == null
        ? null
        : DynamicPillEntry(
            id: id,
            tone: completedTone,
            title: completedTitle,
            subtitle: completedSubtitle,
            duration: completedDuration,
            haptics: haptics,
          );

    if (safeDuration <= Duration.zero) {
      // Nothing to count down: go straight to the completed state, if any.
      if (completedEntry != null) {
        show(completedEntry.copyWith(queueMode: queueMode));
      }
      return;
    }

    final entry = DynamicPillEntry(
      id: id,
      tone: tone,
      title: title,
      subtitle: formatRemaining(safeDuration),
      progress: 1.0,
      actionLabel: actionLabel,
      onAction: onAction,
      expandedChild: expandedChild,
      dismissible: dismissible,
      queueMode: queueMode,
      duration: null,
      haptics: haptics,
    );
    _countdownSpecs[entry] = _CountdownSpec(
      duration: safeDuration,
      format: formatRemaining,
      completed: completedEntry,
    );
    show(entry);
  }

  /// Starts the live countdown for [entry] if it was created by [timer].
  ///
  /// The ticker is cancelled whenever another entry is activated, so it only
  /// ever mutates its own pill. Elapsed time is derived from [Timer.tick],
  /// which accounts for missed ticks, so the countdown does not drift when
  /// frames are dropped or the app is briefly suspended.
  void _startCountdownIfNeeded(DynamicPillEntry entry) {
    final spec = _countdownSpecs[entry];
    if (spec == null) return;
    const tick = Duration(milliseconds: 200);
    final totalMs = spec.duration.inMilliseconds;
    _countdownTicker = Timer.periodic(tick, (t) {
      if (_disposed || _entry == null) {
        t.cancel();
        return;
      }
      final remaining = spec.duration - tick * t.tick;
      if (remaining <= Duration.zero) {
        t.cancel();
        _countdownTicker = null;
        final completed = spec.completed;
        if (completed != null) {
          _activateEntry(
            completed,
            inPlace: completed.id != null && completed.id == _entry?.id,
          );
        } else {
          dismiss();
        }
        return;
      }
      final fraction = (remaining.inMilliseconds / totalMs).clamp(0.0, 1.0);
      _entry = _entry!.copyWith(
        progress: fraction,
        subtitle: spec.format(remaining),
      );
      notifyListeners();
    });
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
    // Every run is tracked by id so its result can find its own pill even if
    // that pill was updated in place or is still waiting in the queue.
    final runId = id ?? '__dynamic_pill_run_${++_runCounter}';
    loading(
      loadingTitle,
      id: runId,
      subtitle: loadingSubtitle,
      queueMode: queueMode,
      haptics: haptics,
    );

    try {
      final result = await task();
      _settleRun(
        runId,
        DynamicPillEntry(
          id: runId,
          tone: DynamicPillTone.success,
          title: onSuccess?.call(result) ?? successTitle ?? 'Done',
          subtitle: onSuccessSubtitle?.call(result) ?? successSubtitle,
          duration: resultDuration,
          haptics: haptics,
        ),
      );
      return result;
    } catch (err) {
      _settleRun(
        runId,
        DynamicPillEntry(
          id: runId,
          tone: DynamicPillTone.error,
          title: onError?.call(err) ?? errorTitle ?? 'Something went wrong',
          subtitle: onErrorSubtitle?.call(err) ?? errorSubtitle,
          duration: resultDuration,
          haptics: haptics,
        ),
      );
      rethrow;
    }
  }

  /// Morphs the pill tracked by [runId] into [outcome]: in place when it is
  /// on screen, or inside the queue when it has not been shown yet. Does
  /// nothing when the pill was replaced or dismissed in the meantime.
  void _settleRun(String runId, DynamicPillEntry outcome) {
    if (_disposed) return;
    if (_entry?.id == runId) {
      _activateEntry(outcome, inPlace: true);
      return;
    }
    final idx = _queue.indexWhere((e) => e.id == runId);
    if (idx != -1) {
      _queue[idx] = outcome;
      notifyListeners();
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

  /// Updates the progress (and optionally [title] or [subtitle]) on a pill
  /// without triggering an entrance animation.
  ///
  /// When [id] is given, only the pill with that id is updated (whether it is
  /// on screen or queued), so a background job can never overwrite an
  /// unrelated pill that replaced it. Without [id], the active pill is
  /// updated.
  void updateProgress(
    double? progress, {
    String? title,
    String? subtitle,
    String? id,
  }) {
    if (_disposed) return;
    if (progress != null && !progress.isFinite) return;
    final clamped = progress?.clamp(0.0, 1.0);
    DynamicPillEntry apply(DynamicPillEntry e) => e.copyWith(
          progress: clamped,
          clearProgress: progress == null,
          title: title,
          subtitle: subtitle,
        );

    if (id != null && _entry?.id != id) {
      final idx = _queue.indexWhere((e) => e.id == id);
      if (idx == -1) return;
      _queue[idx] = apply(_queue[idx]);
      notifyListeners();
      return;
    }
    if (_entry == null) return;
    _entry = apply(_entry!);
    notifyListeners();
  }

  /// Replaces fields of the active pill in-place without resetting the timer
  /// unless [resetTimer] is `true`.
  void updateEntry(
    DynamicPillEntry Function(DynamicPillEntry current) transform, {
    bool resetTimer = false,
  }) {
    if (_disposed || _entry == null) return;
    final wasPaused = isPaused;
    final previousStream = _entry!.progressStream;
    _entry = transform(_entry!);
    if (!identical(previousStream, _entry!.progressStream)) {
      _cancelProgressSubscription();
      _bindProgressStream(_entry!);
    }
    if (_isExpanded && _entry!.expandedChild == null) {
      // Nothing left to show expanded; collapse so the timer is not held.
      _isExpanded = false;
    }
    if (resetTimer) {
      _timerEpoch++;
      _remainingDuration = _entry!.duration;
      _cancelTimer();
      _scheduleTimerIfNeeded();
    } else {
      _applyPauseTransition(wasPaused);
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
      final previous = _queue[idx];
      final next = transform(previous);
      // Keep a queued timer() pill counting down after it is transformed.
      final spec = _countdownSpecs[previous];
      if (spec != null) _countdownSpecs[next] = spec;
      _queue[idx] = next;
      notifyListeners();
      return true;
    }
    return false;
  }

  /// Expands the active pill when [DynamicPillEntry.expandedChild] is present.
  ///
  /// The auto-dismiss timer is held while the pill is expanded.
  void expand() {
    if (_disposed || _entry?.expandedChild == null || _isExpanded) return;
    final wasPaused = isPaused;
    _isExpanded = true;
    _applyPauseTransition(wasPaused);
    notifyListeners();
  }

  /// Collapses an expanded pill back to its compact capsule form.
  ///
  /// The auto-dismiss timer resumes unless it is also held by [pauseTimer].
  void collapse() {
    if (_disposed || !_isExpanded) return;
    final wasPaused = isPaused;
    _isExpanded = false;
    _applyPauseTransition(wasPaused);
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
  ///
  /// The hold applies to the current pill (including in-place updates of it)
  /// and is released by [resumeTimer] or when a different pill is shown.
  void pauseTimer() {
    if (_disposed || _pausedByUser) return;
    final wasPaused = isPaused;
    _pausedByUser = true;
    _applyPauseTransition(wasPaused);
    notifyListeners();
  }

  /// Releases a [pauseTimer] hold. The countdown resumes unless the pill is
  /// still expanded.
  void resumeTimer() {
    if (_disposed || !_pausedByUser) return;
    final wasPaused = isPaused;
    _pausedByUser = false;
    _applyPauseTransition(wasPaused);
    notifyListeners();
  }

  /// Freezes or restarts the dismiss timer when the effective paused state
  /// changed from [wasPaused].
  void _applyPauseTransition(bool wasPaused) {
    final nowPaused = isPaused;
    if (wasPaused == nowPaused) return;
    if (nowPaused) {
      if (_dismissTimer != null &&
          _timerClock.isRunning &&
          _remainingDuration != null) {
        final elapsed = _timerClock.elapsed;
        final left = _remainingDuration! - elapsed;
        _remainingDuration = left > Duration.zero ? left : Duration.zero;
      }
      _cancelTimer();
    } else {
      _scheduleTimerIfNeeded();
    }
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
      _activateEntry(next, inPlace: false);
      dismissed?.onDismissed?.call();
      return;
    }

    _generation++;
    _cancelTimer();
    _cancelCountdownTicker();
    _cancelProgressSubscription();
    _entry = null;
    _isExpanded = false;
    _pausedByUser = false;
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
    if (duration == null || isPaused || _entry == null) return;
    _timerClock
      ..reset()
      ..start();
    // A zero duration still goes through a timer, so the pill is dismissed
    // after the current call finishes instead of re-entering it.
    _dismissTimer = Timer(
      duration > Duration.zero ? duration : Duration.zero,
      dismiss,
    );
  }

  void _cancelTimer() {
    _dismissTimer?.cancel();
    _dismissTimer = null;
    _timerClock
      ..stop()
      ..reset();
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
    Duration? duration = DynamicPillEntry.errorDuration,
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
  ///
  /// Pass [id] to update only the pill with that id, so a background job can
  /// never overwrite an unrelated pill that replaced it.
  static void updateProgress(
    double? progress, {
    String? title,
    String? subtitle,
    String? id,
    DynamicPillController? controller,
  }) =>
      _resolve(controller).updateProgress(
        progress,
        title: title,
        subtitle: subtitle,
        id: id,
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

class _CountdownSpec {
  const _CountdownSpec({
    required this.duration,
    required this.format,
    required this.completed,
  });

  final Duration duration;
  final String Function(Duration remaining) format;
  final DynamicPillEntry? completed;
}
