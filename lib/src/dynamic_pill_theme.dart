import 'dart:ui';

import 'package:flutter/material.dart';

import 'dynamic_pill_entry.dart';

/// Visual styling and motion configuration for [DynamicPillScope].
///
/// Can be passed directly to `DynamicPillScope(theme: ...)` or registered in
/// `ThemeData(extensions: [DynamicPillTheme(...)])`.
@immutable
class DynamicPillTheme extends ThemeExtension<DynamicPillTheme> {
  /// Creates a [DynamicPillTheme].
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
    this.compactBorderRadius = 999.0,
    this.expandedBorderRadius = 26.0,
    this.compactPadding =
        const EdgeInsets.symmetric(horizontal: 14.0, vertical: 10.0),
    this.expandedPadding = const EdgeInsets.all(16.0),
    this.compactMaxWidth = 340.0,
    this.expandedMaxWidth = 380.0,
    this.elevation = 18.0,
    this.shadowColor,
    this.animationDuration = const Duration(milliseconds: 420),
    this.animationCurve = const Cubic(0.22, 1.0, 0.36, 1.0),
    this.titleStyle,
    this.subtitleStyle,
    this.actionStyle,
  });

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
  );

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

  /// Corner radius when the pill is in its compact state.
  final double compactBorderRadius;

  /// Corner radius when the pill is expanded with an `expandedChild`.
  final double expandedBorderRadius;

  /// Inner padding in compact state.
  final EdgeInsetsGeometry compactPadding;

  /// Inner padding in expanded state.
  final EdgeInsetsGeometry expandedPadding;

  /// Maximum width of the compact pill.
  final double compactMaxWidth;

  /// Maximum width of the expanded card.
  final double expandedMaxWidth;

  /// Drop shadow elevation beneath the pill.
  final double elevation;

  /// Shadow color used when [elevation] is non-zero.
  final Color? shadowColor;

  /// Duration of entrance, exit, and morphing transitions.
  final Duration animationDuration;

  /// Easing curve used for morphing transitions.
  final Curve animationCurve;

  /// Optional custom [TextStyle] for the primary title.
  final TextStyle? titleStyle;

  /// Optional custom [TextStyle] for the subtitle.
  final TextStyle? subtitleStyle;

  /// Optional custom [TextStyle] for the inline action button.
  final TextStyle? actionStyle;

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
  /// [ThemeExtension] registered on [BuildContext] and [dark] defaults.
  static DynamicPillTheme resolve(
    BuildContext context, [
    DynamicPillTheme? override,
  ]) {
    final ext = Theme.of(context).extension<DynamicPillTheme>();
    final base = dark;
    return base.merge(ext).merge(override);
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
      compactBorderRadius: other.compactBorderRadius,
      expandedBorderRadius: other.expandedBorderRadius,
      compactPadding: other.compactPadding,
      expandedPadding: other.expandedPadding,
      compactMaxWidth: other.compactMaxWidth,
      expandedMaxWidth: other.expandedMaxWidth,
      elevation: other.elevation,
      shadowColor: other.shadowColor ?? shadowColor,
      animationDuration: other.animationDuration,
      animationCurve: other.animationCurve,
      titleStyle: other.titleStyle ?? titleStyle,
      subtitleStyle: other.subtitleStyle ?? subtitleStyle,
      actionStyle: other.actionStyle ?? actionStyle,
    );
  }

  @override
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
      compactBorderRadius: compactBorderRadius ?? this.compactBorderRadius,
      expandedBorderRadius: expandedBorderRadius ?? this.expandedBorderRadius,
      compactPadding: compactPadding ?? this.compactPadding,
      expandedPadding: expandedPadding ?? this.expandedPadding,
      compactMaxWidth: compactMaxWidth ?? this.compactMaxWidth,
      expandedMaxWidth: expandedMaxWidth ?? this.expandedMaxWidth,
      elevation: elevation ?? this.elevation,
      shadowColor: shadowColor ?? this.shadowColor,
      animationDuration: animationDuration ?? this.animationDuration,
      animationCurve: animationCurve ?? this.animationCurve,
      titleStyle: titleStyle ?? this.titleStyle,
      subtitleStyle: subtitleStyle ?? this.subtitleStyle,
      actionStyle: actionStyle ?? this.actionStyle,
    );
  }

  @override
  DynamicPillTheme lerp(ThemeExtension<DynamicPillTheme>? other, double t) {
    if (other is! DynamicPillTheme) return this;
    return DynamicPillTheme(
      backgroundColor: Color.lerp(backgroundColor, other.backgroundColor, t),
      foregroundColor: Color.lerp(foregroundColor, other.foregroundColor, t),
      subtitleColor: Color.lerp(subtitleColor, other.subtitleColor, t),
      borderColor: Color.lerp(borderColor, other.borderColor, t),
      neutralColor: Color.lerp(neutralColor, other.neutralColor, t),
      infoColor: Color.lerp(infoColor, other.infoColor, t),
      successColor: Color.lerp(successColor, other.successColor, t),
      warningColor: Color.lerp(warningColor, other.warningColor, t),
      errorColor: Color.lerp(errorColor, other.errorColor, t),
      loadingColor: Color.lerp(loadingColor, other.loadingColor, t),
      compactBorderRadius:
          lerpDouble(compactBorderRadius, other.compactBorderRadius, t) ??
              compactBorderRadius,
      expandedBorderRadius:
          lerpDouble(expandedBorderRadius, other.expandedBorderRadius, t) ??
              expandedBorderRadius,
      compactPadding:
          EdgeInsetsGeometry.lerp(compactPadding, other.compactPadding, t) ??
              compactPadding,
      expandedPadding:
          EdgeInsetsGeometry.lerp(expandedPadding, other.expandedPadding, t) ??
              expandedPadding,
      compactMaxWidth: lerpDouble(compactMaxWidth, other.compactMaxWidth, t) ??
          compactMaxWidth,
      expandedMaxWidth:
          lerpDouble(expandedMaxWidth, other.expandedMaxWidth, t) ??
              expandedMaxWidth,
      elevation: lerpDouble(elevation, other.elevation, t) ?? elevation,
      shadowColor: Color.lerp(shadowColor, other.shadowColor, t),
      animationDuration: t < 0.5 ? animationDuration : other.animationDuration,
      animationCurve: t < 0.5 ? animationCurve : other.animationCurve,
      titleStyle: TextStyle.lerp(titleStyle, other.titleStyle, t),
      subtitleStyle: TextStyle.lerp(subtitleStyle, other.subtitleStyle, t),
      actionStyle: TextStyle.lerp(actionStyle, other.actionStyle, t),
    );
  }
}
