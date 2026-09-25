import 'package:flutter/material.dart';

/// Semantic colors used by OnSupport widgets.
///
/// New and migrated widgets should read these colors through
/// `context.appPalette` so they react to the global light/dark preference.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.background,
    required this.surface,
    required this.surfaceContainerLow,
    required this.surfaceContainer,
    required this.surfaceContainerHigh,
    required this.cardBackground,
    required this.cardBorder,
    required this.glassBackground,
    required this.glassBorder,
    required this.inputBackground,
    required this.inputBorder,
    required this.inputBorderFocused,
    required this.primary,
    required this.primaryHover,
    required this.secondaryButtonBackground,
    required this.secondaryButtonBorder,
    required this.brandTitle,
    required this.textPrimary,
    required this.textSecondary,
    required this.textLabel,
    required this.link,
    required this.error,
    required this.success,
  });

  static const dark = AppPalette(
    background: Color(0xFF0B0C0E),
    surface: Color(0xFF111316),
    surfaceContainerLow: Color(0xFF16181C),
    surfaceContainer: Color(0xFF1E2023),
    surfaceContainerHigh: Color(0xFF282A2D),
    cardBackground: Color(0xFF131518),
    cardBorder: Color(0xFF23262B),
    glassBackground: Color(0x661A1C1F),
    glassBorder: Color(0x1AFFFFFF),
    inputBackground: Color(0xFF16181C),
    inputBorder: Color(0xFF33373E),
    inputBorderFocused: Color(0xFF0066FF),
    primary: Color(0xFF0066FF),
    primaryHover: Color(0xFF0054D6),
    secondaryButtonBackground: Color(0xFF16181C),
    secondaryButtonBorder: Color(0xFF2D3139),
    brandTitle: Color(0xFFB3C5FF),
    textPrimary: Color(0xFFFFFFFF),
    textSecondary: Color(0xFF9CA3AF),
    textLabel: Color(0xFFC2C6D8),
    link: Color(0xFF5B96F8),
    error: Color(0xFFFFB4AB),
    success: Color(0xFFC3F400),
  );

  static const light = AppPalette(
    background: Color(0xFFF4F6FA),
    surface: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFF8F9FC),
    surfaceContainer: Color(0xFFEEF1F6),
    surfaceContainerHigh: Color(0xFFE4E8EF),
    cardBackground: Color(0xFFFFFFFF),
    cardBorder: Color(0xFFD8DEE8),
    glassBackground: Color(0xE6FFFFFF),
    glassBorder: Color(0x290B1220),
    inputBackground: Color(0xFFFFFFFF),
    inputBorder: Color(0xFFC6CEDA),
    inputBorderFocused: Color(0xFF005FE6),
    primary: Color(0xFF005FE6),
    primaryHover: Color(0xFF004DBD),
    secondaryButtonBackground: Color(0xFFF0F3F8),
    secondaryButtonBorder: Color(0xFFC6CEDA),
    brandTitle: Color(0xFF234A9B),
    textPrimary: Color(0xFF111827),
    textSecondary: Color(0xFF5F6B7A),
    textLabel: Color(0xFF3E4A5A),
    link: Color(0xFF0057D6),
    error: Color(0xFFBA1A1A),
    success: Color(0xFF397000),
  );

  final Color background;
  final Color surface;
  final Color surfaceContainerLow;
  final Color surfaceContainer;
  final Color surfaceContainerHigh;
  final Color cardBackground;
  final Color cardBorder;
  final Color glassBackground;
  final Color glassBorder;
  final Color inputBackground;
  final Color inputBorder;
  final Color inputBorderFocused;
  final Color primary;
  final Color primaryHover;
  final Color secondaryButtonBackground;
  final Color secondaryButtonBorder;
  final Color brandTitle;
  final Color textPrimary;
  final Color textSecondary;
  final Color textLabel;
  final Color link;
  final Color error;
  final Color success;

  @override
  AppPalette copyWith({
    Color? background,
    Color? surface,
    Color? surfaceContainerLow,
    Color? surfaceContainer,
    Color? surfaceContainerHigh,
    Color? cardBackground,
    Color? cardBorder,
    Color? glassBackground,
    Color? glassBorder,
    Color? inputBackground,
    Color? inputBorder,
    Color? inputBorderFocused,
    Color? primary,
    Color? primaryHover,
    Color? secondaryButtonBackground,
    Color? secondaryButtonBorder,
    Color? brandTitle,
    Color? textPrimary,
    Color? textSecondary,
    Color? textLabel,
    Color? link,
    Color? error,
    Color? success,
  }) {
    return AppPalette(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceContainerLow:
          surfaceContainerLow ?? this.surfaceContainerLow,
      surfaceContainer: surfaceContainer ?? this.surfaceContainer,
      surfaceContainerHigh:
          surfaceContainerHigh ?? this.surfaceContainerHigh,
      cardBackground: cardBackground ?? this.cardBackground,
      cardBorder: cardBorder ?? this.cardBorder,
      glassBackground: glassBackground ?? this.glassBackground,
      glassBorder: glassBorder ?? this.glassBorder,
      inputBackground: inputBackground ?? this.inputBackground,
      inputBorder: inputBorder ?? this.inputBorder,
      inputBorderFocused: inputBorderFocused ?? this.inputBorderFocused,
      primary: primary ?? this.primary,
      primaryHover: primaryHover ?? this.primaryHover,
      secondaryButtonBackground:
          secondaryButtonBackground ?? this.secondaryButtonBackground,
      secondaryButtonBorder:
          secondaryButtonBorder ?? this.secondaryButtonBorder,
      brandTitle: brandTitle ?? this.brandTitle,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textLabel: textLabel ?? this.textLabel,
      link: link ?? this.link,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  @override
  AppPalette lerp(covariant AppPalette? other, double t) {
    if (other == null) return this;
    return AppPalette(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceContainerLow: Color.lerp(
        surfaceContainerLow,
        other.surfaceContainerLow,
        t,
      )!,
      surfaceContainer: Color.lerp(
        surfaceContainer,
        other.surfaceContainer,
        t,
      )!,
      surfaceContainerHigh: Color.lerp(
        surfaceContainerHigh,
        other.surfaceContainerHigh,
        t,
      )!,
      cardBackground: Color.lerp(cardBackground, other.cardBackground, t)!,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t)!,
      glassBackground: Color.lerp(glassBackground, other.glassBackground, t)!,
      glassBorder: Color.lerp(glassBorder, other.glassBorder, t)!,
      inputBackground: Color.lerp(inputBackground, other.inputBackground, t)!,
      inputBorder: Color.lerp(inputBorder, other.inputBorder, t)!,
      inputBorderFocused: Color.lerp(
        inputBorderFocused,
        other.inputBorderFocused,
        t,
      )!,
      primary: Color.lerp(primary, other.primary, t)!,
      primaryHover: Color.lerp(primaryHover, other.primaryHover, t)!,
      secondaryButtonBackground: Color.lerp(
        secondaryButtonBackground,
        other.secondaryButtonBackground,
        t,
      )!,
      secondaryButtonBorder: Color.lerp(
        secondaryButtonBorder,
        other.secondaryButtonBorder,
        t,
      )!,
      brandTitle: Color.lerp(brandTitle, other.brandTitle, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textLabel: Color.lerp(textLabel, other.textLabel, t)!,
      link: Color.lerp(link, other.link, t)!,
      error: Color.lerp(error, other.error, t)!,
      success: Color.lerp(success, other.success, t)!,
    );
  }
}

extension AppPaletteBuildContext on BuildContext {
  AppPalette get appPalette {
    final palette = Theme.of(this).extension<AppPalette>();
    if (palette != null) return palette;
    return Theme.of(this).brightness == Brightness.light
        ? AppPalette.light
        : AppPalette.dark;
  }
}
