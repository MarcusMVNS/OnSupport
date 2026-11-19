import 'package:flutter/material.dart';

/// Espaçamentos e raios do design system do OnSupport.
class AppSpacing {
  // Escala de espaçamento (base 4)
  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 16.0;
  static const double gutter = 20.0;
  static const double lg = 24.0;
  static const double xl = 40.0;
  static const double xxl = 64.0;

  // Margens de tela
  static const double marginMobile = 16.0;
  static const double marginDesktop = 32.0;

  // Três raios, por hierarquia:
  // controles (botões, campos, badges) · cards · camadas (diálogos, painéis)
  static const double radiusControl = 6.0;
  static const double radiusCard = 10.0;
  static const double radiusLayer = 16.0;

  // Nomes antigos, mantidos e mapeados para a nova escala
  static const double radiusDefault = radiusControl;
  static const double radiusLg = radiusCard;
  static const double radiusXl = radiusLayer;
  static const double radiusFull = 999.0;

  static final BorderRadius borderRadiusControl = BorderRadius.circular(
    radiusControl,
  );
  static final BorderRadius borderRadiusCard = BorderRadius.circular(
    radiusCard,
  );
  static final BorderRadius borderRadiusLayer = BorderRadius.circular(
    radiusLayer,
  );

  static final BorderRadius borderRadiusDefault = borderRadiusControl;
  static final BorderRadius borderRadiusLg = borderRadiusCard;
  static final BorderRadius borderRadiusXl = borderRadiusLayer;
  static final BorderRadius borderRadiusFull = BorderRadius.circular(
    radiusFull,
  );

  // Pontos de quebra
  static const double breakpointTablet = 768.0;
  static const double breakpointDesktop = 1024.0;
}
