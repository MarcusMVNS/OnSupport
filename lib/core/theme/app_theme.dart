import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

import '../constants/app_spacing.dart';
import '../constants/app_text_styles.dart';
import 'app_palette.dart';

/// Tema global do OnSupport.
///
/// Os componentes do Material seguem a linguagem do shadcn/ui: raios
/// contidos, bordas finas no lugar de sombras, estados de hover discretos e
/// anel de foco visível para navegação por teclado.
class AppTheme {
  static ThemeData get darkTheme => _build(AppPalette.dark, Brightness.dark);

  static ThemeData get lightTheme => _build(AppPalette.light, Brightness.light);

  static ThemeData _build(AppPalette p, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: p.primary,
          brightness: brightness,
        ).copyWith(
          primary: p.primary,
          onPrimary: p.onPrimary,
          primaryContainer: p.primarySoft,
          onPrimaryContainer: p.brandTitle,
          secondary: p.brandTitle,
          onSecondary: p.surface,
          secondaryContainer: p.surfaceContainer,
          onSecondaryContainer: p.textPrimary,
          tertiary: p.success,
          surface: p.surface,
          onSurface: p.textPrimary,
          onSurfaceVariant: p.textSecondary,
          surfaceContainerLowest: p.background,
          surfaceContainerLow: p.surfaceContainerLow,
          surfaceContainer: p.surfaceContainer,
          surfaceContainerHigh: p.surfaceContainerHigh,
          surfaceContainerHighest: p.surfaceContainerHigh,
          outline: p.inputBorder,
          outlineVariant: p.cardBorder,
          error: p.error,
          onError: isDark ? const Color(0xFF2A0907) : Colors.white,
          shadow: p.shadow,
          surfaceTint: Colors.transparent,
        );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: p.background,
      canvasColor: p.surface,
      extensions: <ThemeExtension<dynamic>>[p],
    );
    final textTheme = AppFonts.sansTextTheme(base.textTheme)
        .apply(bodyColor: p.textPrimary, displayColor: p.textPrimary);

    TextStyle sans(double size, FontWeight weight, Color color) =>
        AppFonts.sans(fontSize: size, fontWeight: weight, color: color);

    final controlShape = RoundedRectangleBorder(
      borderRadius: AppSpacing.borderRadiusControl,
    );
    final buttonText = sans(
      AppTypeScale.bodySmall,
      FontWeight.w600,
      p.textPrimary,
    );
    const buttonMinSize = Size(64, 40);
    const buttonPadding = EdgeInsets.symmetric(horizontal: 16, vertical: 10);

    WidgetStateProperty<T> states<T>(T Function(Set<WidgetState>) resolve) =>
        WidgetStateProperty.resolveWith(resolve);

    bool isDisabled(Set<WidgetState> s) => s.contains(WidgetState.disabled);
    bool isFocused(Set<WidgetState> s) => s.contains(WidgetState.focused);
    bool isHovered(Set<WidgetState> s) => s.contains(WidgetState.hovered);
    bool isPressed(Set<WidgetState> s) => s.contains(WidgetState.pressed);

    final focusSide = BorderSide(color: p.focusRing, width: 2);

    // Ação principal: azul sólido.
    final solidStyle = ButtonStyle(
      backgroundColor: states(
        (s) => isDisabled(s)
            ? p.surfaceContainerHigh
            : (isHovered(s) || isPressed(s))
            ? p.primaryHover
            : p.primary,
      ),
      foregroundColor: states(
        (s) => isDisabled(s) ? p.textSecondary : p.onPrimary,
      ),
      iconColor: states((s) => isDisabled(s) ? p.textSecondary : p.onPrimary),
      overlayColor: states(
        (s) => isPressed(s)
            ? p.onPrimary.withValues(alpha: 0.10)
            : Colors.transparent,
      ),
      side: states(
        (s) => isFocused(s)
            ? BorderSide(color: p.textPrimary, width: 2)
            : BorderSide.none,
      ),
      elevation: const WidgetStatePropertyAll(0),
      shadowColor: const WidgetStatePropertyAll(Colors.transparent),
      textStyle: WidgetStatePropertyAll(buttonText),
      minimumSize: const WidgetStatePropertyAll(buttonMinSize),
      padding: const WidgetStatePropertyAll(buttonPadding),
      shape: WidgetStatePropertyAll(controlShape),
      iconSize: const WidgetStatePropertyAll(18),
    );

    // Ação secundária: contorno neutro.
    final outlineStyle = ButtonStyle(
      backgroundColor: states(
        (s) => isDisabled(s)
            ? Colors.transparent
            : (isHovered(s) || isPressed(s))
            ? p.surfaceContainer
            : p.secondaryButtonBackground,
      ),
      foregroundColor: states(
        (s) => isDisabled(s)
            ? p.textSecondary.withValues(alpha: 0.7)
            : p.textPrimary,
      ),
      iconColor: states(
        (s) => isDisabled(s)
            ? p.textSecondary.withValues(alpha: 0.7)
            : p.textPrimary,
      ),
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      side: states(
        (s) => isFocused(s)
            ? focusSide
            : BorderSide(
                color: isDisabled(s) ? p.cardBorder : p.secondaryButtonBorder,
              ),
      ),
      elevation: const WidgetStatePropertyAll(0),
      textStyle: WidgetStatePropertyAll(buttonText),
      minimumSize: const WidgetStatePropertyAll(buttonMinSize),
      padding: const WidgetStatePropertyAll(buttonPadding),
      shape: WidgetStatePropertyAll(controlShape),
      iconSize: const WidgetStatePropertyAll(18),
    );

    // Ação terciária: texto em azul com fundo suave no hover.
    final ghostStyle = ButtonStyle(
      backgroundColor: states(
        (s) => (isHovered(s) || isPressed(s)) && !isDisabled(s)
            ? p.primarySoft
            : Colors.transparent,
      ),
      foregroundColor: states(
        (s) => isDisabled(s) ? p.textSecondary.withValues(alpha: 0.7) : p.link,
      ),
      iconColor: states(
        (s) => isDisabled(s) ? p.textSecondary.withValues(alpha: 0.7) : p.link,
      ),
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      side: states((s) => isFocused(s) ? focusSide : BorderSide.none),
      textStyle: WidgetStatePropertyAll(buttonText),
      minimumSize: const WidgetStatePropertyAll(Size(48, 40)),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
      shape: WidgetStatePropertyAll(controlShape),
      iconSize: const WidgetStatePropertyAll(18),
    );

    OutlineInputBorder inputBorder(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: AppSpacing.borderRadiusControl,
          borderSide: BorderSide(color: color, width: width),
        );

    return base.copyWith(
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      hoverColor: p.textPrimary.withValues(alpha: 0.04),
      focusColor: p.focusRing.withValues(alpha: 0.14),
      splashColor: p.textPrimary.withValues(alpha: 0.06),
      highlightColor: Colors.transparent,
      splashFactory: InkRipple.splashFactory,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.fuchsia: FadeForwardsPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: p.surface,
        foregroundColor: p.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: 16,
        titleTextStyle: sans(
          AppTypeScale.titleSmall,
          FontWeight.w700,
          p.textPrimary,
        ),
        iconTheme: IconThemeData(color: p.textPrimary, size: 22),
        actionsIconTheme: IconThemeData(color: p.textSecondary, size: 22),
        shape: Border(bottom: BorderSide(color: p.cardBorder)),
      ),
      cardTheme: CardThemeData(
        color: p.cardBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: AppSpacing.borderRadiusCard,
          side: BorderSide(color: p.cardBorder),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: p.cardBorder,
        thickness: 1,
        space: 1,
      ),
      filledButtonTheme: FilledButtonThemeData(style: solidStyle),
      elevatedButtonTheme: ElevatedButtonThemeData(style: solidStyle),
      outlinedButtonTheme: OutlinedButtonThemeData(style: outlineStyle),
      textButtonTheme: TextButtonThemeData(style: ghostStyle),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          foregroundColor: states(
            (s) => isDisabled(s)
                ? p.textSecondary.withValues(alpha: 0.5)
                : p.textSecondary,
          ),
          backgroundColor: states(
            (s) => (isHovered(s) || isPressed(s)) && !isDisabled(s)
                ? p.surfaceContainer
                : Colors.transparent,
          ),
          overlayColor: const WidgetStatePropertyAll(Colors.transparent),
          side: states((s) => isFocused(s) ? focusSide : BorderSide.none),
          shape: WidgetStatePropertyAll(controlShape),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: p.primary,
        foregroundColor: p.onPrimary,
        elevation: 2,
        focusElevation: 2,
        hoverElevation: 3,
        highlightElevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: AppSpacing.borderRadiusCard,
        ),
        extendedTextStyle: buttonText,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.inputBackground,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        hintStyle: sans(AppTypeScale.body, FontWeight.w400, p.textSecondary),
        labelStyle: sans(AppTypeScale.bodySmall, FontWeight.w500, p.textLabel),
        floatingLabelStyle: sans(
          AppTypeScale.bodySmall,
          FontWeight.w600,
          p.textLabel,
        ),
        helperStyle: sans(
          AppTypeScale.caption,
          FontWeight.w400,
          p.textSecondary,
        ),
        errorStyle: sans(AppTypeScale.caption, FontWeight.w500, p.error),
        prefixIconColor: p.textSecondary,
        suffixIconColor: p.textSecondary,
        border: inputBorder(p.inputBorder),
        enabledBorder: inputBorder(p.inputBorder),
        focusedBorder: inputBorder(p.focusRing, 2),
        errorBorder: inputBorder(p.error),
        focusedErrorBorder: inputBorder(p.error, 2),
        disabledBorder: inputBorder(p.cardBorder),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: p.primary,
        selectionColor: p.primary.withValues(alpha: 0.25),
        selectionHandleColor: p.primary,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.surface,
        selectedColor: p.primarySoft,
        disabledColor: p.surfaceContainer,
        side: BorderSide(color: p.cardBorder),
        shape: RoundedRectangleBorder(
          borderRadius: AppSpacing.borderRadiusControl,
        ),
        labelStyle: sans(13, FontWeight.w500, p.textPrimary),
        secondaryLabelStyle: sans(13, FontWeight.w600, p.brandTitle),
        checkmarkColor: p.brandTitle,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        side: BorderSide(color: p.inputBorder, width: 1.5),
        fillColor: states(
          (s) => s.contains(WidgetState.selected)
              ? (isDisabled(s) ? p.textSecondary : p.primary)
              : Colors.transparent,
        ),
        checkColor: WidgetStatePropertyAll(p.onPrimary),
      ),
      radioTheme: RadioThemeData(
        fillColor: states(
          (s) => s.contains(WidgetState.selected) ? p.primary : p.inputBorder,
        ),
      ),
      switchTheme: SwitchThemeData(
        trackColor: states(
          (s) => s.contains(WidgetState.selected)
              ? p.primary
              : p.surfaceContainerHigh,
        ),
        trackOutlineColor: states(
          (s) => s.contains(WidgetState.selected)
              ? Colors.transparent
              : p.inputBorder,
        ),
        thumbColor: states(
          (s) =>
              s.contains(WidgetState.selected) ? p.onPrimary : p.textSecondary,
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: p.textPrimary,
          borderRadius: AppSpacing.borderRadiusControl,
        ),
        textStyle: sans(AppTypeScale.caption, FontWeight.w500, p.surface),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        waitDuration: const Duration(milliseconds: 400),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: AppSpacing.borderRadiusLayer,
          side: BorderSide(color: p.cardBorder),
        ),
        titleTextStyle: sans(
          AppTypeScale.titleSmall,
          FontWeight.w700,
          p.textPrimary,
        ),
        contentTextStyle: AppFonts.sans(
          fontSize: AppTypeScale.bodySmall,
          color: p.textLabel,
          height: 1.5,
        ),
        actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: p.surfaceContainerLow,
        headerForegroundColor: p.textPrimary,
        dividerColor: p.cardBorder,
        shape: RoundedRectangleBorder(
          borderRadius: AppSpacing.borderRadiusLayer,
        ),
        todayBorder: BorderSide(color: p.primary),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: AppSpacing.borderRadiusLayer,
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 3,
        shadowColor: p.shadow,
        shape: RoundedRectangleBorder(
          borderRadius: AppSpacing.borderRadiusCard,
          side: BorderSide(color: p.cardBorder),
        ),
        textStyle: sans(AppTypeScale.bodySmall, FontWeight.w500, p.textPrimary),
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(p.surface),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          shadowColor: WidgetStatePropertyAll(p.shadow),
          side: WidgetStatePropertyAll(BorderSide(color: p.cardBorder)),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: AppSpacing.borderRadiusCard),
          ),
        ),
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: AppSpacing.borderRadiusControl,
        ),
        iconColor: p.textSecondary,
        titleTextStyle: sans(
          AppTypeScale.bodySmall,
          FontWeight.w600,
          p.textPrimary,
        ),
        subtitleTextStyle: sans(13, FontWeight.w400, p.textSecondary),
      ),
      expansionTileTheme: ExpansionTileThemeData(
        shape: const Border(),
        collapsedShape: const Border(),
        iconColor: p.textSecondary,
        collapsedIconColor: p.textSecondary,
        textColor: p.textPrimary,
        collapsedTextColor: p.textPrimary,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.surface,
        indicatorColor: p.primarySoft,
        surfaceTintColor: Colors.transparent,
        labelTextStyle: WidgetStatePropertyAll(
          sans(AppTypeScale.caption, FontWeight.w600, p.textSecondary),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: p.surface,
        indicatorColor: p.primarySoft,
        selectedIconTheme: IconThemeData(color: p.brandTitle),
        unselectedIconTheme: IconThemeData(color: p.textSecondary),
        selectedLabelTextStyle: sans(
          AppTypeScale.caption,
          FontWeight.w700,
          p.brandTitle,
        ),
        unselectedLabelTextStyle: sans(
          AppTypeScale.caption,
          FontWeight.w500,
          p.textSecondary,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: p.primary,
        linearTrackColor: p.surfaceContainerHigh,
        circularTrackColor: Colors.transparent,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStatePropertyAll(
          p.textSecondary.withValues(alpha: 0.35),
        ),
        radius: const Radius.circular(999),
        thickness: const WidgetStatePropertyAll(6),
      ),
    );
  }
}
