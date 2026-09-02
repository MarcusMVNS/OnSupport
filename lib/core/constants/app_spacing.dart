import 'package:flutter/material.dart';

/// Espaçamentos e dimensões definidos no design system do OnSupport.
class AppSpacing {
  // Escala de Espaçamento
  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 16.0;
  static const double gutter = 20.0;
  static const double lg = 24.0;
  static const double xl = 40.0;
  static const double xxl = 64.0;

  // Margens de Tela
  static const double marginMobile = 16.0;
  static const double marginDesktop = 32.0;

  // Raios de Borda (Border Radius)
  static const double radiusDefault = 2.0;
  static const double radiusLg = 4.0;
  static const double radiusXl = 8.0;
  static const double radiusFull = 12.0;

  static final BorderRadius borderRadiusDefault = BorderRadius.circular(radiusDefault);
  static final BorderRadius borderRadiusLg = BorderRadius.circular(radiusLg);
  static final BorderRadius borderRadiusXl = BorderRadius.circular(radiusXl);
  static final BorderRadius borderRadiusFull = BorderRadius.circular(radiusFull);
}
