import 'package:flutter/material.dart';

import '../models/ticket_status.dart';

/// Tokens de cor semânticos do OnSupport.
///
/// Direção "mesa de operação": superfícies neutras e calmas, o azul
/// OnSupport como única cor de ação e um sistema de status com uma cor por
/// estado do chamado, usado igual em listas, Kanban e dashboard.
///
/// Leia sempre por `context.appPalette` para reagir ao tema claro/escuro.
/// Todos os pares texto/fundo foram conferidos para contraste mínimo de
/// 4,5:1 (texto) e 3:1 (bordas de controles e foco).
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
    required this.onPrimary,
    required this.primarySoft,
    required this.secondaryButtonBackground,
    required this.secondaryButtonBorder,
    required this.brandTitle,
    required this.textPrimary,
    required this.textSecondary,
    required this.textLabel,
    required this.link,
    required this.error,
    required this.success,
    required this.warning,
    required this.statusNew,
    required this.statusProgress,
    required this.statusSolved,
    required this.statusClosed,
    required this.focusRing,
    required this.shadow,
  });

  static const light = AppPalette(
    background: Color(0xFFF6F7F9),
    surface: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFF1F3F6),
    surfaceContainer: Color(0xFFEBEEF2),
    surfaceContainerHigh: Color(0xFFE2E6EC),
    cardBackground: Color(0xFFFFFFFF),
    cardBorder: Color(0xFFDDE1E8),
    glassBackground: Color(0xFFFFFFFF),
    glassBorder: Color(0xFFDDE1E8),
    inputBackground: Color(0xFFFFFFFF),
    inputBorder: Color(0xFFC4CBD6),
    inputBorderFocused: Color(0xFF1F5EFF),
    primary: Color(0xFF1F5EFF),
    primaryHover: Color(0xFF1A4FD6),
    onPrimary: Color(0xFFFFFFFF),
    primarySoft: Color(0xFFE8EEFF),
    secondaryButtonBackground: Color(0xFFFFFFFF),
    secondaryButtonBorder: Color(0xFFC4CBD6),
    brandTitle: Color(0xFF1D3F9E),
    textPrimary: Color(0xFF18202B),
    textSecondary: Color(0xFF5A6474),
    textLabel: Color(0xFF3A4453),
    link: Color(0xFF1A55E6),
    error: Color(0xFFC8352E),
    success: Color(0xFF1E7F52),
    warning: Color(0xFFA35F00),
    statusNew: Color(0xFF1F5EFF),
    statusProgress: Color(0xFFA35F00),
    statusSolved: Color(0xFF1E7F52),
    statusClosed: Color(0xFF6B7280),
    focusRing: Color(0xFF1F5EFF),
    shadow: Color(0x14101828),
  );

  static const dark = AppPalette(
    background: Color(0xFF12161C),
    surface: Color(0xFF171C23),
    surfaceContainerLow: Color(0xFF1A1F27),
    surfaceContainer: Color(0xFF212731),
    surfaceContainerHigh: Color(0xFF2A313C),
    cardBackground: Color(0xFF1A1F27),
    cardBorder: Color(0xFF2A313C),
    glassBackground: Color(0xFF1A1F27),
    glassBorder: Color(0xFF2A313C),
    inputBackground: Color(0xFF141920),
    inputBorder: Color(0xFF3A4350),
    inputBorderFocused: Color(0xFF6B93FF),
    primary: Color(0xFF2F62F5),
    primaryHover: Color(0xFF2754DB),
    onPrimary: Color(0xFFFFFFFF),
    primarySoft: Color(0xFF1C2A4D),
    secondaryButtonBackground: Color(0xFF1A1F27),
    secondaryButtonBorder: Color(0xFF3A4350),
    brandTitle: Color(0xFFA9C1FF),
    textPrimary: Color(0xFFE8ECF2),
    textSecondary: Color(0xFF9AA4B2),
    textLabel: Color(0xFFC3CAD5),
    link: Color(0xFF8AAEFF),
    error: Color(0xFFF2837A),
    success: Color(0xFF4CC38A),
    warning: Color(0xFFF0B44C),
    statusNew: Color(0xFF7FA3FF),
    statusProgress: Color(0xFFF0B44C),
    statusSolved: Color(0xFF4CC38A),
    statusClosed: Color(0xFF8B95A3),
    focusRing: Color(0xFF6B93FF),
    shadow: Color(0x52000000),
  );

  final Color background;
  final Color surface;
  final Color surfaceContainerLow;
  final Color surfaceContainer;
  final Color surfaceContainerHigh;
  final Color cardBackground;
  final Color cardBorder;

  /// Mantidos por compatibilidade: agora são superfícies sólidas (sem desfoque).
  final Color glassBackground;
  final Color glassBorder;

  final Color inputBackground;
  final Color inputBorder;
  final Color inputBorderFocused;
  final Color primary;
  final Color primaryHover;

  /// Texto e ícones sobre [primary].
  final Color onPrimary;

  /// Fundo suave do azul, para seleção e destaques discretos.
  final Color primarySoft;

  final Color secondaryButtonBackground;
  final Color secondaryButtonBorder;
  final Color brandTitle;
  final Color textPrimary;
  final Color textSecondary;
  final Color textLabel;
  final Color link;
  final Color error;
  final Color success;
  final Color warning;

  /// Sistema de status dos chamados: uma cor por estado, em toda a interface.
  final Color statusNew;
  final Color statusProgress;
  final Color statusSolved;
  final Color statusClosed;

  /// Anel de foco de teclado.
  final Color focusRing;

  /// Sombra discreta usada só em camadas flutuantes (avisos, menus).
  final Color shadow;

  Color statusColor(TicketStatus status) => switch (status) {
    TicketStatus.newTicket => statusNew,
    TicketStatus.inProgress => statusProgress,
    TicketStatus.solved => statusSolved,
    TicketStatus.closed => statusClosed,
  };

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
    Color? onPrimary,
    Color? primarySoft,
    Color? secondaryButtonBackground,
    Color? secondaryButtonBorder,
    Color? brandTitle,
    Color? textPrimary,
    Color? textSecondary,
    Color? textLabel,
    Color? link,
    Color? error,
    Color? success,
    Color? warning,
    Color? statusNew,
    Color? statusProgress,
    Color? statusSolved,
    Color? statusClosed,
    Color? focusRing,
    Color? shadow,
  }) {
    return AppPalette(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceContainerLow: surfaceContainerLow ?? this.surfaceContainerLow,
      surfaceContainer: surfaceContainer ?? this.surfaceContainer,
      surfaceContainerHigh: surfaceContainerHigh ?? this.surfaceContainerHigh,
      cardBackground: cardBackground ?? this.cardBackground,
      cardBorder: cardBorder ?? this.cardBorder,
      glassBackground: glassBackground ?? this.glassBackground,
      glassBorder: glassBorder ?? this.glassBorder,
      inputBackground: inputBackground ?? this.inputBackground,
      inputBorder: inputBorder ?? this.inputBorder,
      inputBorderFocused: inputBorderFocused ?? this.inputBorderFocused,
      primary: primary ?? this.primary,
      primaryHover: primaryHover ?? this.primaryHover,
      onPrimary: onPrimary ?? this.onPrimary,
      primarySoft: primarySoft ?? this.primarySoft,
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
      warning: warning ?? this.warning,
      statusNew: statusNew ?? this.statusNew,
      statusProgress: statusProgress ?? this.statusProgress,
      statusSolved: statusSolved ?? this.statusSolved,
      statusClosed: statusClosed ?? this.statusClosed,
      focusRing: focusRing ?? this.focusRing,
      shadow: shadow ?? this.shadow,
    );
  }

  @override
  AppPalette lerp(covariant AppPalette? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      background: l(background, other.background),
      surface: l(surface, other.surface),
      surfaceContainerLow: l(surfaceContainerLow, other.surfaceContainerLow),
      surfaceContainer: l(surfaceContainer, other.surfaceContainer),
      surfaceContainerHigh: l(surfaceContainerHigh, other.surfaceContainerHigh),
      cardBackground: l(cardBackground, other.cardBackground),
      cardBorder: l(cardBorder, other.cardBorder),
      glassBackground: l(glassBackground, other.glassBackground),
      glassBorder: l(glassBorder, other.glassBorder),
      inputBackground: l(inputBackground, other.inputBackground),
      inputBorder: l(inputBorder, other.inputBorder),
      inputBorderFocused: l(inputBorderFocused, other.inputBorderFocused),
      primary: l(primary, other.primary),
      primaryHover: l(primaryHover, other.primaryHover),
      onPrimary: l(onPrimary, other.onPrimary),
      primarySoft: l(primarySoft, other.primarySoft),
      secondaryButtonBackground: l(
        secondaryButtonBackground,
        other.secondaryButtonBackground,
      ),
      secondaryButtonBorder: l(
        secondaryButtonBorder,
        other.secondaryButtonBorder,
      ),
      brandTitle: l(brandTitle, other.brandTitle),
      textPrimary: l(textPrimary, other.textPrimary),
      textSecondary: l(textSecondary, other.textSecondary),
      textLabel: l(textLabel, other.textLabel),
      link: l(link, other.link),
      error: l(error, other.error),
      success: l(success, other.success),
      warning: l(warning, other.warning),
      statusNew: l(statusNew, other.statusNew),
      statusProgress: l(statusProgress, other.statusProgress),
      statusSolved: l(statusSolved, other.statusSolved),
      statusClosed: l(statusClosed, other.statusClosed),
      focusRing: l(focusRing, other.focusRing),
      shadow: l(shadow, other.shadow),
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
