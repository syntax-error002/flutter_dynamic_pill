import 'dart:async';

import 'package:flutter/widgets.dart';

/// Semantic tone of a [DynamicPillEntry], controlling default icon and accent
/// styling.
enum DynamicPillTone {
  /// Neutral status notification without a semantic color accent.
  neutral,

  /// Informational status update.
  info,

  /// Completed or positive confirmation state.
  success,

  /// Non-fatal cautionary notice.
  warning,

  /// Failure or destructive alert state.
  error,

  /// Active background work with optional determinate progress.
  loading,
}

/// Controls how incoming pills interact with an already visible pill.
enum DynamicPillQueueMode {
  /// Immediately morphs the active pill to the newest entry.
  replace,

  /// Queues incoming entries FIFO and shows each after the current pill
  /// dismisses.
  enqueue,

  /// Queues incoming entries FIFO while rendering peeking stacked pills
  /// behind the active foreground pill.
  stack,
}

/// Signature for building custom compact content inside a dynamic pill.
typedef DynamicPillContentBuilder = Widget Function(
  BuildContext context,
  DynamicPillEntry entry,
  bool isExpanded,
);

/// Immutable configuration describing the content and behavior of a dynamic
/// pill presentation.
@immutable
class DynamicPillEntry {
  /// Creates a [DynamicPillEntry].
  ///
  /// When [duration] is `null`, the pill remains visible until replaced or
  /// dismissed manually. When [duration] is omitted it depends on [tone]:
  /// [DynamicPillTone.loading] pills stay until updated or dismissed,
  /// [DynamicPillTone.error] pills stay for [errorDuration], and every other
  /// tone auto-dismisses after [defaultDuration].
  const DynamicPillEntry({
    required this.title,
    this.id,
    this.tone = DynamicPillTone.neutral,
    this.subtitle,
    this.leading,
    this.trailing,
    this.progress,
    this.progressStream,
    this.actionLabel,
    this.onAction,
    this.dismissOnAction = true,
    this.expandedChild,
    this.initiallyExpanded = false,
    this.customBuilder,
    this.showCountdown = false,
    this.queueMode,
    Duration? duration = _toneDefault,
    this.dismissible,
    this.haptics = true,
    this.onTap,
    this.onDismissed,
  })  : duration = identical(duration, _toneDefault)
            ? (tone == DynamicPillTone.loading
                ? null
                : tone == DynamicPillTone.error
                    ? errorDuration
                    : defaultDuration)
            : duration,
        assert(
          progress == null || (progress >= 0.0 && progress <= 1.0),
          'progress must be between 0.0 and 1.0 inclusive.',
        );

  /// Default auto-dismiss duration for transient pill entries.
  static const Duration defaultDuration = Duration(seconds: 3);

  /// Default auto-dismiss duration for [DynamicPillTone.error] entries, a
  /// little longer so failures can be read.
  static const Duration errorDuration = Duration(seconds: 4);

  // Marks an omitted `duration` so the default can depend on `tone`.
  static const Duration _toneDefault = Duration(microseconds: -1);

  /// Optional identifier used to match, update in-place, or dismiss specific
  /// pill entries.
  final String? id;

  /// Semantic tone determining default leading icon and accent tint.
  final DynamicPillTone tone;

  /// Primary single-line status label displayed inside the pill.
  final String title;

  /// Optional secondary line displayed beneath [title].
  final String? subtitle;

  /// Optional custom leading widget. When omitted, a tone-appropriate icon or
  /// progress indicator is rendered automatically.
  final Widget? leading;

  /// Optional custom trailing widget rendered after the text and action button.
  final Widget? trailing;

  /// Optional determinate progress fraction in `[0.0, 1.0]`.
  ///
  /// When `null` and [tone] is [DynamicPillTone.loading], an indeterminate
  /// spinner is displayed.
  final double? progress;

  /// Optional stream emitting progress values in `[0.0, 1.0]`.
  ///
  /// Values outside `[0.0, 1.0]` are clamped safely by `DynamicPillController`.
  final Stream<double>? progressStream;

  /// Optional short label for an inline action button inside the pill.
  final String? actionLabel;

  /// Callback invoked when the user taps the inline action button.
  final VoidCallback? onAction;

  /// Whether tapping the action button also dismisses the pill.
  final bool dismissOnAction;

  /// Optional rich content revealed smoothly when the pill is expanded.
  final Widget? expandedChild;

  /// Whether the pill opens directly in its expanded state when
  /// [expandedChild] is provided.
  final bool initiallyExpanded;

  /// Optional builder replacing the default compact row inside the pill while
  /// retaining spring animations, gestures, theme surface, and [expandedChild].
  final DynamicPillContentBuilder? customBuilder;

  /// Whether to render a subtle auto-dismiss countdown indicator when
  /// [duration] is non-null and [tone] is not [DynamicPillTone.loading].
  final bool showCountdown;

  /// Optional per-entry queue override controlling how this entry interacts
  /// with an already visible pill.
  final DynamicPillQueueMode? queueMode;

  /// How long the pill remains visible before auto-dismissing.
  ///
  /// Pass `null` to keep the pill visible until updated or dismissed.
  final Duration? duration;

  /// Whether the user can swipe to dismiss the pill.
  ///
  /// When `null`, defaults to `false` for [DynamicPillTone.loading] and `true`
  /// for all other tones.
  final bool? dismissible;

  /// Whether subtle haptic feedback should fire on presentation and actions.
  final bool haptics;

  /// Optional callback invoked when the compact pill is tapped.
  ///
  /// If [expandedChild] is non-null and [onTap] is `null`, tapping toggles
  /// the expanded state automatically.
  final VoidCallback? onTap;

  /// Optional callback invoked after the pill is dismissed.
  final VoidCallback? onDismissed;

  /// Effective dismissibility resolving `null` based on [tone].
  bool get isDismissible => dismissible ?? (tone != DynamicPillTone.loading);

  /// Returns a copy of this entry with the specified fields replaced.
  ///
  /// Pass [clearProgress] as `true` to reset [progress] back to `null`.
  /// Pass [clearDuration] as `true` to reset [duration] back to `null`.
  /// Pass [clearSubtitle] as `true` to reset [subtitle] back to `null`.
  DynamicPillEntry copyWith({
    String? id,
    DynamicPillTone? tone,
    String? title,
    String? subtitle,
    bool clearSubtitle = false,
    Widget? leading,
    Widget? trailing,
    double? progress,
    bool clearProgress = false,
    Stream<double>? progressStream,
    String? actionLabel,
    VoidCallback? onAction,
    bool? dismissOnAction,
    Widget? expandedChild,
    bool? initiallyExpanded,
    DynamicPillContentBuilder? customBuilder,
    bool? showCountdown,
    DynamicPillQueueMode? queueMode,
    Duration? duration,
    bool clearDuration = false,
    bool? dismissible,
    bool? haptics,
    VoidCallback? onTap,
    VoidCallback? onDismissed,
  }) {
    return DynamicPillEntry(
      id: id ?? this.id,
      tone: tone ?? this.tone,
      title: title ?? this.title,
      subtitle: clearSubtitle ? null : (subtitle ?? this.subtitle),
      leading: leading ?? this.leading,
      trailing: trailing ?? this.trailing,
      progress: clearProgress ? null : (progress ?? this.progress),
      progressStream: progressStream ?? this.progressStream,
      actionLabel: actionLabel ?? this.actionLabel,
      onAction: onAction ?? this.onAction,
      dismissOnAction: dismissOnAction ?? this.dismissOnAction,
      expandedChild: expandedChild ?? this.expandedChild,
      initiallyExpanded: initiallyExpanded ?? this.initiallyExpanded,
      customBuilder: customBuilder ?? this.customBuilder,
      showCountdown: showCountdown ?? this.showCountdown,
      queueMode: queueMode ?? this.queueMode,
      duration: clearDuration ? null : (duration ?? this.duration),
      dismissible: dismissible ?? this.dismissible,
      haptics: haptics ?? this.haptics,
      onTap: onTap ?? this.onTap,
      onDismissed: onDismissed ?? this.onDismissed,
    );
  }
}
