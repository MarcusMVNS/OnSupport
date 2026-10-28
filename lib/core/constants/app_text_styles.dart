import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';
import '../theme/app_palette.dart';

/// Estilos tipográficos refinados para o OnSupport (Sora e Inter).
class AppTextStyles {
  // Logo OnSupport
  static TextStyle brandLogo = GoogleFonts.sora(
    fontSize: 34,
    fontWeight: FontWeight.w700,
    color: AppColors.brandTitle,
    letterSpacing: -0.5,
  );

  // Título: Acesso ao Sistema
  static TextStyle screenTitle = GoogleFonts.sora(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    color: AppColors.textWhite,
  );

  // Subtítulo: Centro de Comando
  static TextStyle screenSubtitle = GoogleFonts.inter(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.textGray,
  );

  // Labels dos Campos e Seções
  static TextStyle sectionHeader = GoogleFonts.inter(
    fontSize: 11,
    fontWeight: FontWeight.w700,
    color: AppColors.brandTitle,
    letterSpacing: 1.2,
  );

  static TextStyle fieldLabel = GoogleFonts.inter(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: AppColors.textLabel,
  );

  // Texto digitado e placeholder no Input
  static TextStyle inputText = GoogleFonts.inter(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    color: AppColors.textWhite,
  );

  static TextStyle inputPlaceholder = GoogleFonts.inter(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    color: AppColors.textGray,
  );

  // Link: Esqueci a senha?
  static TextStyle linkText = GoogleFonts.inter(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.linkColor,
  );

  // Botões
  static TextStyle buttonPrimary = GoogleFonts.inter(
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: Colors.white,
    letterSpacing: 0.8,
  );

  static TextStyle buttonSecondary = GoogleFonts.inter(
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: Colors.white,
    letterSpacing: 0.8,
  );

  static TextStyle footerLabel = GoogleFonts.inter(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textGray,
  );

  static TextStyle adminButton = GoogleFonts.inter(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: AppColors.adminButtonText,
  );
}

/// Theme-aware typography for widgets that must react to the selected
/// appearance without duplicating font metrics across the application.
///
/// The static members on [AppTextStyles] remain available for legacy screens
/// while they are migrated. New code should use `context.appTextStyles`.
@immutable
class ResolvedAppTextStyles {
  const ResolvedAppTextStyles(this.palette);

  final AppPalette palette;

  TextStyle get brandLogo => GoogleFonts.sora(
    fontSize: 34,
    fontWeight: FontWeight.w700,
    color: palette.brandTitle,
    letterSpacing: -0.5,
  );

  TextStyle get screenTitle => GoogleFonts.sora(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    color: palette.textPrimary,
  );

  TextStyle get screenSubtitle => GoogleFonts.inter(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: palette.textSecondary,
  );

  TextStyle get sectionHeader => GoogleFonts.inter(
    fontSize: 11,
    fontWeight: FontWeight.w700,
    color: palette.brandTitle,
    letterSpacing: 1.2,
  );

  TextStyle get fieldLabel => GoogleFonts.inter(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: palette.textLabel,
  );

  TextStyle get inputText => GoogleFonts.inter(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    color: palette.textPrimary,
  );

  TextStyle get inputPlaceholder => GoogleFonts.inter(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    color: palette.textSecondary,
  );

  TextStyle get linkText => GoogleFonts.inter(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: palette.link,
  );

  TextStyle get buttonPrimary => GoogleFonts.inter(
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: Colors.white,
    letterSpacing: 0.8,
  );

  TextStyle get buttonSecondary => GoogleFonts.inter(
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: palette.textPrimary,
    letterSpacing: 0.8,
  );

  TextStyle get footerLabel => GoogleFonts.inter(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: palette.textSecondary,
  );

  TextStyle get adminButton => GoogleFonts.inter(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: palette.brandTitle,
  );
}

extension AppTextStylesBuildContext on BuildContext {
  ResolvedAppTextStyles get appTextStyles =>
      ResolvedAppTextStyles(appPalette);
}
