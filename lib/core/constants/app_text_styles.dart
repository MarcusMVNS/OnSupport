import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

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
