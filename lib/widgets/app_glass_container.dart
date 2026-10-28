import 'dart:ui';
import 'package:flutter/material.dart';

import '../core/theme/app_palette.dart';
import '../core/constants/app_spacing.dart';

/// Container com efeito Glassmorphism (vidro fosco com desfoque e borda sutil).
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
    this.blur = 12.0,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveRadius = borderRadius ?? AppSpacing.borderRadiusXl;

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: effectiveRadius,
        boxShadow: const [
          BoxShadow(
            color: Color(0x80000000), // rgba(0, 0, 0, 0.5)
            blurRadius: 50,
            spreadRadius: 0,
            offset: Offset(0, 0),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: effectiveRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              color: context.appPalette.glassBackground,
              borderRadius: effectiveRadius,
              border: Border.all(
                color: context.appPalette.glassBorder,
                width: 1,
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
