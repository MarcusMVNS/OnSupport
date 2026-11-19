import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';
import '../theme/app_palette.dart';

/// Famílias tipográficas do OnSupport.
///
/// Hanken Grotesk em toda a interface (títulos e corpo); JetBrains Mono só
/// para dados que são código de fato: ID do chamado, código da empresa e
/// código de acesso remoto.
class AppFonts {
  AppFonts._();

  /// Mesma assinatura de `GoogleFonts.<família>`.
  static const sans = GoogleFonts.hankenGrotesk;
  static const mono = GoogleFonts.jetBrainsMono;

  static TextTheme sansTextTheme([TextTheme? base]) =>
      GoogleFonts.hankenGroteskTextTheme(base);

  /// Carrega as fontes antes da primeira pintura.
  ///
  /// Sem isso, a primeira tela é medida com a fonte substituta e alguns
  /// componentes (como chips) guardam a largura errada. O limite de tempo
  /// garante que o app abre mesmo sem rede.
  static Future<void> preload({
    Duration timeout = const Duration(seconds: 4),
  }) async {
    for (final weight in const [
      FontWeight.w400,
      FontWeight.w500,
      FontWeight.w600,
      FontWeight.w700,
      FontWeight.w800,
    ]) {
      sans(fontWeight: weight);
    }
    mono(fontWeight: FontWeight.w500);
    mono(fontWeight: FontWeight.w700);
    try {
      await GoogleFonts.pendingFonts().timeout(timeout);
    } catch (_) {
      // Segue com a fonte substituta; o texto é refeito quando carregar.
    }
  }
}

/// Escala tipográfica única (px): 12 · 14 · 16 · 18 · 20 · 24 · 28 · 32.
class AppTypeScale {
  AppTypeScale._();

  static const double caption = 12;
  static const double bodySmall = 14;
  static const double body = 16;
  static const double titleSmall = 18;
  static const double title = 20;
  static const double heading = 24;
  static const double headingLarge = 28;
  static const double display = 32;
}

/// Estilos estáticos legados (tema escuro). Prefira `context.appTextStyles`.
class AppTextStyles {
  static TextStyle brandLogo = AppFonts.sans(
    fontSize: AppTypeScale.display,
    fontWeight: FontWeight.w800,
    color: AppColors.brandTitle,
    letterSpacing: -0.8,
  );

  static TextStyle screenTitle = AppFonts.sans(
    fontSize: AppTypeScale.heading,
    fontWeight: FontWeight.w700,
    color: AppColors.textWhite,
    letterSpacing: -0.3,
  );

  static TextStyle screenSubtitle = AppFonts.sans(
    fontSize: AppTypeScale.bodySmall,
    fontWeight: FontWeight.w400,
    color: AppColors.textGray,
  );

  static TextStyle sectionHeader = AppFonts.sans(
    fontSize: AppTypeScale.bodySmall,
    fontWeight: FontWeight.w700,
    color: AppColors.textWhite,
  );

  static TextStyle fieldLabel = AppFonts.sans(
    fontSize: AppTypeScale.bodySmall,
    fontWeight: FontWeight.w600,
    color: AppColors.textLabel,
  );

  static TextStyle inputText = AppFonts.sans(
    fontSize: AppTypeScale.body,
    fontWeight: FontWeight.w400,
    color: AppColors.textWhite,
  );

  static TextStyle inputPlaceholder = AppFonts.sans(
    fontSize: AppTypeScale.body,
    fontWeight: FontWeight.w400,
    color: AppColors.textGray,
  );

  static TextStyle linkText = AppFonts.sans(
    fontSize: AppTypeScale.bodySmall,
    fontWeight: FontWeight.w600,
    color: AppColors.linkColor,
  );

  static TextStyle buttonPrimary = AppFonts.sans(
    fontSize: AppTypeScale.bodySmall,
    fontWeight: FontWeight.w600,
    color: Colors.white,
  );

  static TextStyle buttonSecondary = AppFonts.sans(
    fontSize: AppTypeScale.bodySmall,
    fontWeight: FontWeight.w600,
    color: Colors.white,
  );

  static TextStyle footerLabel = AppFonts.sans(
    fontSize: AppTypeScale.bodySmall,
    fontWeight: FontWeight.w400,
    color: AppColors.textGray,
  );

  static TextStyle adminButton = AppFonts.sans(
    fontSize: AppTypeScale.bodySmall,
    fontWeight: FontWeight.w600,
    color: AppColors.adminButtonText,
  );
}

/// Tipografia que reage ao tema claro/escuro. Use `context.appTextStyles`.
@immutable
class ResolvedAppTextStyles {
  const ResolvedAppTextStyles(this.palette);

  final AppPalette palette;

  /// Logotipo "OnSupport": o único lugar em que o tipo vira desenho.
  TextStyle get brandLogo => AppFonts.sans(
    fontSize: AppTypeScale.display,
    fontWeight: FontWeight.w800,
    color: palette.textPrimary,
    letterSpacing: -0.8,
    height: 1.1,
  );

  TextStyle get screenTitle => AppFonts.sans(
    fontSize: AppTypeScale.heading,
    fontWeight: FontWeight.w700,
    color: palette.textPrimary,
    letterSpacing: -0.3,
    height: 1.25,
  );

  TextStyle get screenSubtitle => AppFonts.sans(
    fontSize: AppTypeScale.bodySmall,
    fontWeight: FontWeight.w400,
    color: palette.textSecondary,
    height: 1.45,
  );

  /// Título de seção dentro de cards e formulários (sem caixa alta).
  TextStyle get sectionHeader => AppFonts.sans(
    fontSize: AppTypeScale.bodySmall,
    fontWeight: FontWeight.w700,
    color: palette.textPrimary,
    height: 1.4,
  );

  TextStyle get fieldLabel => AppFonts.sans(
    fontSize: AppTypeScale.bodySmall,
    fontWeight: FontWeight.w600,
    color: palette.textLabel,
  );

  TextStyle get inputText => AppFonts.sans(
    fontSize: AppTypeScale.body,
    fontWeight: FontWeight.w400,
    color: palette.textPrimary,
  );

  TextStyle get inputPlaceholder => AppFonts.sans(
    fontSize: AppTypeScale.body,
    fontWeight: FontWeight.w400,
    color: palette.textSecondary,
  );

  TextStyle get linkText => AppFonts.sans(
    fontSize: AppTypeScale.bodySmall,
    fontWeight: FontWeight.w600,
    color: palette.link,
  );

  TextStyle get buttonPrimary => AppFonts.sans(
    fontSize: AppTypeScale.bodySmall,
    fontWeight: FontWeight.w600,
    color: palette.onPrimary,
  );

  TextStyle get buttonSecondary => AppFonts.sans(
    fontSize: AppTypeScale.bodySmall,
    fontWeight: FontWeight.w600,
    color: palette.textPrimary,
  );

  TextStyle get footerLabel => AppFonts.sans(
    fontSize: AppTypeScale.bodySmall,
    fontWeight: FontWeight.w400,
    color: palette.textSecondary,
  );

  TextStyle get adminButton => AppFonts.sans(
    fontSize: AppTypeScale.bodySmall,
    fontWeight: FontWeight.w600,
    color: palette.brandTitle,
  );

  /// Corpo de texto padrão.
  TextStyle get body => AppFonts.sans(
    fontSize: AppTypeScale.bodySmall,
    fontWeight: FontWeight.w400,
    color: palette.textPrimary,
    height: 1.5,
  );

  /// Metadados e legendas.
  TextStyle get caption => AppFonts.sans(
    fontSize: AppTypeScale.caption,
    fontWeight: FontWeight.w500,
    color: palette.textSecondary,
    height: 1.4,
  );

  /// Dados que são código: ID do chamado, código da empresa, acesso remoto.
  TextStyle get code => AppFonts.mono(
    fontSize: 13,
    fontWeight: FontWeight.w500,
    color: palette.textLabel,
  );
}

extension AppTextStylesBuildContext on BuildContext {
  ResolvedAppTextStyles get appTextStyles => ResolvedAppTextStyles(appPalette);
}
