import 'package:flutter/material.dart';

import '../core/theme/app_palette.dart';
import '../core/constants/app_spacing.dart';

/// Painel de superfície sólida.
///
/// Antes usava vidro fosco (desfoque de fundo), caro de renderizar no web.
/// O nome foi mantido por compatibilidade; `blur` é ignorado.
class AppGlassContainer extends StatelessWidget {
  final Widget child;
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;
  final EdgeInsetsGeometry? padding;
  final double blur;

  const AppGlassContainer({
    super.key,
    required this.child,
    this.width,
    this.height,
    this.borderRadius,
    this.padding,
    this.blur = 0,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      padding: padding,
      decoration: BoxDecoration(
        color: context.appPalette.cardBackground,
        borderRadius: borderRadius ?? AppSpacing.borderRadiusLayer,
        border: Border.all(color: context.appPalette.cardBorder),
      ),
      child: child,
    );
  }
}
