import 'dart:ui';

import 'package:flutter/widgets.dart';

import 'dynamic_pill_entry.dart';

/// Visual styling and motion configuration for `DynamicPillScope`.
///
/// Pass directly to `DynamicPillScope(theme: ...)` or scope a subtree via
/// [DynamicPillThemeScope].
@immutable
class DynamicPillTheme {
  /// Creates a [DynamicPillTheme].
  ///
  /// Any omitted properties fall back to the nearest [DynamicPillThemeScope]
  /// or [DynamicPillTheme.dark] defaults when resolved.
  const DynamicPillTheme({
    this.backgroundColor,
    this.foregroundColor,
    this.subtitleColor,
    this.borderColor,
    this.neutralColor,
    this.infoColor,
    this.successColor,
    this.warningColor,
    this.errorColor,
    this.loadingColor,
    double? compactBorderRadius,
    double? expandedBorderRadius,
    EdgeInsetsGeometry? compactPadding,
    EdgeInsetsGeometry? expandedPadding,
    double? compactMaxWidth,
    double? expandedMaxWidth,
    double? elevation,
    double? backdropBlur,
    this.shadowColor,
    Duration? animationDuration,
    Curve? animationCurve,
    this.titleStyle,
    this.subtitleStyle,
    this.actionStyle,
  })  : _compactBorderRadius = compactBorderRadius,
        _expandedBorderRadius = expandedBorderRadius,
        _compactPadding = compactPadding,
        _expandedPadding = expandedPadding,
        _compactMaxWidth = compactMaxWidth,
        _expandedMaxWidth = expandedMaxWidth,
        _elevation = elevation,
        _backdropBlur = backdropBlur,
        _animationDuration = animationDuration,
        _animationCurve = animationCurve;

  /// Default dark capsule theme inspired by modern island HUDs.
  static const DynamicPillTheme dark = DynamicPillTheme(
    backgroundColor: Color(0xFF101116),
    foregroundColor: Color(0xFFF8FAFC),
    subtitleColor: Color(0xFF94A3B8),
    borderColor: Color(0x22FFFFFF),
    neutralColor: Color(0xFFE2E8F0),
    infoColor: Color(0xFF38BDF8),
    successColor: Color(0xFF34D399),
    warningColor: Color(0xFFFBBF24),
    errorColor: Color(0xFFF87171),
    loadingColor: Color(0xFF60A5FA),
    shadowColor: Color(0x5C000000),
    compactBorderRadius: 999.0,
    expandedBorderRadius: 26.0,
    compactPadding: EdgeInsets.symmetric(horizontal: 14.0, vertical: 10.0),
    expandedPadding: EdgeInsets.all(16.0),
    compactMaxWidth: 340.0,
    expandedMaxWidth: 380.0,
    elevation: 18.0,
    backdropBlur: 0.0,
    animationDuration: Duration(milliseconds: 420),
    animationCurve: Cubic(0.22, 1.0, 0.36, 1.0),
  );

  /// Light surface capsule theme for apps preferring bright overlays.
  static const DynamicPillTheme light = DynamicPillTheme(
    backgroundColor: Color(0xFFFDFEFE),
    foregroundColor: Color(0xFF0F172A),
    subtitleColor: Color(0xFF64748B),
    borderColor: Color(0x180F172A),
    neutralColor: Color(0xFF334155),
    infoColor: Color(0xFF0284C7),
    successColor: Color(0xFF059669),
    warningColor: Color(0xFFD97706),
    errorColor: Color(0xFFDC2626),
    loadingColor: Color(0xFF2563EB),
    shadowColor: Color(0x280F172A),
    compactBorderRadius: 999.0,
    expandedBorderRadius: 26.0,
    compactPadding: EdgeInsets.symmetric(horizontal: 14.0, vertical: 10.0),
    expandedPadding: EdgeInsets.all(16.0),
    compactMaxWidth: 340.0,
    expandedMaxWidth: 380.0,
    elevation: 18.0,
    backdropBlur: 0.0,
    animationDuration: Duration(milliseconds: 420),
    animationCurve: Cubic(0.22, 1.0, 0.36, 1.0),
  );

  /// Translucent dark frosted-glass theme with backdrop blur.
  static const DynamicPillTheme glass = DynamicPillTheme(
    backgroundColor: Color(0xB811131A),
    foregroundColor: Color(0xFFF8FAFC),
    subtitleColor: Color(0xFFCBD5E1),
    borderColor: Color(0x38FFFFFF),
    neutralColor: Color(0xFFE2E8F0),
    infoColor: Color(0xFF38BDF8),
    successColor: Color(0xFF34D399),
    warningColor: Color(0xFFFBBF24),
    errorColor: Color(0xFFF87171),
    loadingColor: Color(0xFF60A5FA),
    shadowColor: Color(0x4D000000),
    compactBorderRadius: 999.0,
    expandedBorderRadius: 26.0,
    compactPadding: EdgeInsets.symmetric(horizontal: 14.0, vertical: 10.0),
    expandedPadding: EdgeInsets.all(16.0),
    compactMaxWidth: 340.0,
    expandedMaxWidth: 380.0,
    elevation: 18.0,
    backdropBlur: 20.0,
    animationDuration: Duration(milliseconds: 420),
    animationCurve: Cubic(0.22, 1.0, 0.36, 1.0),
  );

  /// Translucent light frosted-glass theme with backdrop blur.
  static const DynamicPillTheme glassLight = DynamicPillTheme(
    backgroundColor: Color(0xCCF8FAFC),
    foregroundColor: Color(0xFF0F172A),
    subtitleColor: Color(0xFF475569),
    borderColor: Color(0x330F172A),
    neutralColor: Color(0xFF334155),
    infoColor: Color(0xFF0284C7),
    successColor: Color(0xFF059669),
    warningColor: Color(0xFFD97706),
    errorColor: Color(0xFFDC2626),
    loadingColor: Color(0xFF2563EB),
    shadowColor: Color(0x260F172A),
    compactBorderRadius: 999.0,
    expandedBorderRadius: 26.0,
    compactPadding: EdgeInsets.symmetric(horizontal: 14.0, vertical: 10.0),
    expandedPadding: EdgeInsets.all(16.0),
    compactMaxWidth: 340.0,
    expandedMaxWidth: 380.0,
    elevation: 18.0,
    backdropBlur: 20.0,
    animationDuration: Duration(milliseconds: 420),
    animationCurve: Cubic(0.22, 1.0, 0.36, 1.0),
  );

  /// Returns [light] or [dark] (or [glassLight] / [glass] when
  /// [frosted] is `true`) matching the platform's current brightness.
  static DynamicPillTheme adaptive(
    BuildContext context, {
    bool frosted = false,
  }) {
    final platformBrightness = MediaQuery.platformBrightnessOf(context);
    final isDark = platformBrightness == Brightness.dark;
    if (frosted) {
      return isDark ? glass : glassLight;
    }
    return isDark ? dark : light;
  }

  /// Surface background color of the pill.
  final Color? backgroundColor;

  /// Primary text and default icon color inside the pill.
  final Color? foregroundColor;

  /// Secondary text color used for subtitles.
  final Color? subtitleColor;

  /// Subtle hairline border color around the pill.
  final Color? borderColor;

  /// Accent color for [DynamicPillTone.neutral].
  final Color? neutralColor;

  /// Accent color for [DynamicPillTone.info].
  final Color? infoColor;

  /// Accent color for [DynamicPillTone.success].
  final Color? successColor;

  /// Accent color for [DynamicPillTone.warning].
  final Color? warningColor;

  /// Accent color for [DynamicPillTone.error].
  final Color? errorColor;

  /// Accent color for [DynamicPillTone.loading] and progress bars.
  final Color? loadingColor;

  final double? _compactBorderRadius;
  final double? _expandedBorderRadius;
  final EdgeInsetsGeometry? _compactPadding;
  final EdgeInsetsGeometry? _expandedPadding;
  final double? _compactMaxWidth;
  final double? _expandedMaxWidth;
  final double? _elevation;
  final double? _backdropBlur;
  final Duration? _animationDuration;
  final Curve? _animationCurve;

  /// Corner radius when the pill is in its compact state.
  double get compactBorderRadius => _compactBorderRadius ?? 999.0;

  /// Corner radius when the pill is expanded with an `expandedChild`.
  double get expandedBorderRadius => _expandedBorderRadius ?? 26.0;

  /// Inner padding in compact state.
  EdgeInsetsGeometry get compactPadding =>
      _compactPadding ??
      const EdgeInsets.symmetric(horizontal: 14.0, vertical: 10.0);

  /// Inner padding in expanded state.
  EdgeInsetsGeometry get expandedPadding =>
      _expandedPadding ?? const EdgeInsets.all(16.0);

  /// Maximum width of the compact pill.
  double get compactMaxWidth => _compactMaxWidth ?? 340.0;

  /// Maximum width of the expanded card.
  double get expandedMaxWidth => _expandedMaxWidth ?? 380.0;

  /// Drop shadow elevation beneath the pill.
  double get elevation => _elevation ?? 18.0;

  /// Gaussian backdrop blur sigma applied behind translucent pill surfaces.
  ///
  /// When `0.0` (the default), no `BackdropFilter` is created.
  double get backdropBlur => _backdropBlur ?? 0.0;

  /// Shadow color used when [elevation] is non-zero.
  final Color? shadowColor;

  /// Duration of entrance, exit, and morphing transitions.
  Duration get animationDuration =>
      _animationDuration ?? const Duration(milliseconds: 420);

  /// Easing curve used for morphing transitions.
  Curve get animationCurve =>
      _animationCurve ?? const Cubic(0.22, 1.0, 0.36, 1.0);

  /// Optional custom [TextStyle] for the primary title.
  final TextStyle? titleStyle;

  /// Optional custom [TextStyle] for the subtitle.
  final TextStyle? subtitleStyle;

  /// Optional custom [TextStyle] for the inline action button.
  final TextStyle? actionStyle;

  /// Returns the fully resolved pill theme for widgets rendered inside a
  /// pill (for example `expandedChild` or `customBuilder` content), or
  /// [dark] when there is no enclosing [DynamicPillThemeScope].
  ///
  /// ```dart
  /// Text('2x Flat White', style: TextStyle(
  ///   color: DynamicPillTheme.of(context).subtitleColor,
  /// ));
  /// ```
  static DynamicPillTheme of(BuildContext context) =>
      dark.merge(DynamicPillThemeScope.maybeOf(context));

  /// Estimated brightness of this pill surface based on [backgroundColor].
  Brightness get effectiveBrightness {
    final bg = backgroundColor ?? dark.backgroundColor!;
    return bg.computeLuminance() < 0.5 ? Brightness.dark : Brightness.light;
  }

  /// Resolves the accent color for the given [tone].
  Color accentFor(DynamicPillTone tone) {
    return switch (tone) {
      DynamicPillTone.neutral => neutralColor ?? dark.neutralColor!,
      DynamicPillTone.info => infoColor ?? dark.infoColor!,
      DynamicPillTone.success => successColor ?? dark.successColor!,
      DynamicPillTone.warning => warningColor ?? dark.warningColor!,
      DynamicPillTone.error => errorColor ?? dark.errorColor!,
      DynamicPillTone.loading => loadingColor ?? dark.loadingColor!,
    };
  }

  /// Resolves effective theme defaults by merging [override] with any
  /// ancestor [DynamicPillThemeScope] and [dark] defaults.
  static DynamicPillTheme resolve(
    BuildContext context, [
    DynamicPillTheme? override,
  ]) {
    final scoped = DynamicPillThemeScope.maybeOf(context);
    return dark.merge(scoped).merge(override);
  }

  /// Returns a new [DynamicPillTheme] applying non-null fields from [other].
  DynamicPillTheme merge(DynamicPillTheme? other) {
    if (other == null) return this;
    return DynamicPillTheme(
      backgroundColor: other.backgroundColor ?? backgroundColor,
      foregroundColor: other.foregroundColor ?? foregroundColor,
      subtitleColor: other.subtitleColor ?? subtitleColor,
      borderColor: other.borderColor ?? borderColor,
      neutralColor: other.neutralColor ?? neutralColor,
      infoColor: other.infoColor ?? infoColor,
      successColor: other.successColor ?? successColor,
      warningColor: other.warningColor ?? warningColor,
      errorColor: other.errorColor ?? errorColor,
      loadingColor: other.loadingColor ?? loadingColor,
      compactBorderRadius: other._compactBorderRadius ?? _compactBorderRadius,
      expandedBorderRadius:
          other._expandedBorderRadius ?? _expandedBorderRadius,
      compactPadding: other._compactPadding ?? _compactPadding,
      expandedPadding: other._expandedPadding ?? _expandedPadding,
      compactMaxWidth: other._compactMaxWidth ?? _compactMaxWidth,
      expandedMaxWidth: other._expandedMaxWidth ?? _expandedMaxWidth,
      elevation: other._elevation ?? _elevation,
      backdropBlur: other._backdropBlur ?? _backdropBlur,
      shadowColor: other.shadowColor ?? shadowColor,
      animationDuration: other._animationDuration ?? _animationDuration,
      animationCurve: other._animationCurve ?? _animationCurve,
      titleStyle: other.titleStyle ?? titleStyle,
      subtitleStyle: other.subtitleStyle ?? subtitleStyle,
      actionStyle: other.actionStyle ?? actionStyle,
    );
  }

  /// Returns a copy of this theme with the specified fields replaced.
  DynamicPillTheme copyWith({
    Color? backgroundColor,
    Color? foregroundColor,
    Color? subtitleColor,
    Color? borderColor,
    Color? neutralColor,
    Color? infoColor,
    Color? successColor,
    Color? warningColor,
    Color? errorColor,
    Color? loadingColor,
    double? compactBorderRadius,
    double? expandedBorderRadius,
    EdgeInsetsGeometry? compactPadding,
    EdgeInsetsGeometry? expandedPadding,
    double? compactMaxWidth,
    double? expandedMaxWidth,
    double? elevation,
    double? backdropBlur,
    Color? shadowColor,
    Duration? animationDuration,
    Curve? animationCurve,
    TextStyle? titleStyle,
    TextStyle? subtitleStyle,
    TextStyle? actionStyle,
  }) {
    return DynamicPillTheme(
      backgroundColor: backgroundColor ?? this.backgroundColor,
      foregroundColor: foregroundColor ?? this.foregroundColor,
      subtitleColor: subtitleColor ?? this.subtitleColor,
      borderColor: borderColor ?? this.borderColor,
      neutralColor: neutralColor ?? this.neutralColor,
      infoColor: infoColor ?? this.infoColor,
      successColor: successColor ?? this.successColor,
      warningColor: warningColor ?? this.warningColor,
      errorColor: errorColor ?? this.errorColor,
      loadingColor: loadingColor ?? this.loadingColor,
      compactBorderRadius: compactBorderRadius ?? _compactBorderRadius,
      expandedBorderRadius: expandedBorderRadius ?? _expandedBorderRadius,
      compactPadding: compactPadding ?? _compactPadding,
      expandedPadding: expandedPadding ?? _expandedPadding,
      compactMaxWidth: compactMaxWidth ?? _compactMaxWidth,
      expandedMaxWidth: expandedMaxWidth ?? _expandedMaxWidth,
      elevation: elevation ?? _elevation,
      backdropBlur: backdropBlur ?? _backdropBlur,
      shadowColor: shadowColor ?? this.shadowColor,
      animationDuration: animationDuration ?? _animationDuration,
      animationCurve: animationCurve ?? _animationCurve,
      titleStyle: titleStyle ?? this.titleStyle,
      subtitleStyle: subtitleStyle ?? this.subtitleStyle,
      actionStyle: actionStyle ?? this.actionStyle,
    );
  }

  /// Linearly interpolates between two [DynamicPillTheme] instances.
  static DynamicPillTheme lerp(
    DynamicPillTheme? a,
    DynamicPillTheme? b,
    double t,
  ) {
    final first = a ?? dark;
    final second = b ?? dark;
    return DynamicPillTheme(
      backgroundColor:
          Color.lerp(first.backgroundColor, second.backgroundColor, t),
      foregroundColor:
          Color.lerp(first.foregroundColor, second.foregroundColor, t),
      subtitleColor: Color.lerp(first.subtitleColor, second.subtitleColor, t),
      borderColor: Color.lerp(first.borderColor, second.borderColor, t),
      neutralColor: Color.lerp(first.neutralColor, second.neutralColor, t),
      infoColor: Color.lerp(first.infoColor, second.infoColor, t),
      successColor: Color.lerp(first.successColor, second.successColor, t),
      warningColor: Color.lerp(first.warningColor, second.warningColor, t),
      errorColor: Color.lerp(first.errorColor, second.errorColor, t),
      loadingColor: Color.lerp(first.loadingColor, second.loadingColor, t),
      compactBorderRadius:
          lerpDouble(first.compactBorderRadius, second.compactBorderRadius, t),
      expandedBorderRadius: lerpDouble(
        first.expandedBorderRadius,
        second.expandedBorderRadius,
        t,
      ),
      compactPadding: EdgeInsetsGeometry.lerp(
          first.compactPadding, second.compactPadding, t),
      expandedPadding: EdgeInsetsGeometry.lerp(
        first.expandedPadding,
        second.expandedPadding,
        t,
      ),
      compactMaxWidth:
          lerpDouble(first.compactMaxWidth, second.compactMaxWidth, t),
      expandedMaxWidth:
          lerpDouble(first.expandedMaxWidth, second.expandedMaxWidth, t),
      elevation: lerpDouble(first.elevation, second.elevation, t),
      backdropBlur: lerpDouble(first.backdropBlur, second.backdropBlur, t),
      shadowColor: Color.lerp(first.shadowColor, second.shadowColor, t),
      animationDuration:
          t < 0.5 ? first.animationDuration : second.animationDuration,
      animationCurve: t < 0.5 ? first.animationCurve : second.animationCurve,
      titleStyle: TextStyle.lerp(first.titleStyle, second.titleStyle, t),
      subtitleStyle:
          TextStyle.lerp(first.subtitleStyle, second.subtitleStyle, t),
      actionStyle: TextStyle.lerp(first.actionStyle, second.actionStyle, t),
    );
  }

  // Value equality lets DynamicPillThemeScope skip notifying dependents when
  // an identical theme is resolved again on rebuild.
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is DynamicPillTheme &&
        other.backgroundColor == backgroundColor &&
        other.foregroundColor == foregroundColor &&
        other.subtitleColor == subtitleColor &&
        other.borderColor == borderColor &&
        other.neutralColor == neutralColor &&
        other.infoColor == infoColor &&
        other.successColor == successColor &&
        other.warningColor == warningColor &&
        other.errorColor == errorColor &&
        other.loadingColor == loadingColor &&
        other._compactBorderRadius == _compactBorderRadius &&
        other._expandedBorderRadius == _expandedBorderRadius &&
        other._compactPadding == _compactPadding &&
        other._expandedPadding == _expandedPadding &&
        other._compactMaxWidth == _compactMaxWidth &&
        other._expandedMaxWidth == _expandedMaxWidth &&
        other._elevation == _elevation &&
        other._backdropBlur == _backdropBlur &&
        other.shadowColor == shadowColor &&
        other._animationDuration == _animationDuration &&
        other._animationCurve == _animationCurve &&
        other.titleStyle == titleStyle &&
        other.subtitleStyle == subtitleStyle &&
        other.actionStyle == actionStyle;
  }

  @override
  int get hashCode => Object.hashAll(<Object?>[
        backgroundColor,
        foregroundColor,
        subtitleColor,
        borderColor,
        neutralColor,
        infoColor,
        successColor,
        warningColor,
        errorColor,
        loadingColor,
        _compactBorderRadius,
        _expandedBorderRadius,
        _compactPadding,
        _expandedPadding,
        _compactMaxWidth,
        _expandedMaxWidth,
        _elevation,
        _backdropBlur,
        shadowColor,
        _animationDuration,
        _animationCurve,
        titleStyle,
        subtitleStyle,
        actionStyle,
      ]);
}

/// Provides a [DynamicPillTheme] to descendant `DynamicPillScope` widgets
/// (and to custom widgets inside `expandedChild`) without requiring Material
/// or Cupertino theme dependencies.
class DynamicPillThemeScope extends InheritedWidget {
  /// Creates a [DynamicPillThemeScope].
  const DynamicPillThemeScope({
    super.key,
    required this.theme,
    required super.child,
  });

  /// Theme configuration inherited by descendant `DynamicPillScope`s and
  /// expanded pill content.
  final DynamicPillTheme theme;

  /// Returns the nearest ancestor [DynamicPillTheme], or `null` if none exists.
  static DynamicPillTheme? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<DynamicPillThemeScope>()
        ?.theme;
  }

  @override
  bool updateShouldNotify(DynamicPillThemeScope oldWidget) =>
      theme != oldWidget.theme;
}
