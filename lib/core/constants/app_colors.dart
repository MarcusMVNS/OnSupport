import 'package:flutter/material.dart';

/// Cores estáticas legadas (equivalem ao tema escuro de `AppPalette.dark`).
///
/// Não reagem ao tema: código novo deve usar `context.appPalette`.
class AppColors {
  // Fundo da tela e painéis
  static const Color background = Color(0xFF12161C);
  static const Color surface = Color(0xFF171C23);
  static const Color surfaceContainerLow = Color(0xFF1A1F27);
  static const Color surfaceContainer = Color(0xFF212731);
  static const Color surfaceContainerHigh = Color(0xFF2A313C);
  static const Color cardBackground = Color(0xFF1A1F27);
  static const Color cardBorder = Color(0xFF2A313C);

  // Antigo efeito de vidro: agora superfície sólida
  static const Color glassBackground = Color(0xFF1A1F27);
  static const Color glassBorder = Color(0xFF2A313C);

  // Campos de texto
  static const Color inputBackground = Color(0xFF141920);
  static const Color inputBorder = Color(0xFF3A4350);
  static const Color inputBorderFocused = Color(0xFF6B93FF);

  // Botões
  static const Color primaryButton = Color(0xFF2F62F5);
  static const Color primaryButtonHover = Color(0xFF2754DB);
  static const Color secondaryButtonBg = Color(0xFF1A1F27);
  static const Color secondaryButtonBorder = Color(0xFF3A4350);

  // Textos e destaques
  static const Color brandTitle = Color(0xFFA9C1FF);
  static const Color textWhite = Color(0xFFE8ECF2);
  static const Color textGray = Color(0xFF9AA4B2);
  static const Color textLabel = Color(0xFFC3CAD5);
  static const Color linkColor = Color(0xFF8AAEFF);
  static const Color adminButtonText = Color(0xFFA9C1FF);

  // Feedback
  static const Color error = Color(0xFFF2837A);
}
