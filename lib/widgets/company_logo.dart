import 'package:flutter/material.dart';

import '../core/session/app_session_controller.dart';
import '../core/theme/app_palette.dart';

/// Displays the authenticated company's visual identity without exposing the
/// private object path. The session owns the signed URL and this widget keeps
/// the supplied fallback when the image is unavailable.
class CompanyLogo extends StatelessWidget {
  const CompanyLogo({
    super.key,
    required this.size,
    required this.fallback,
    this.borderRadius = const BorderRadius.all(Radius.circular(8)),
    this.showBorder = true,
  });

  final double size;
  final Widget fallback;
  final BorderRadius borderRadius;
  final bool showBorder;

  @override
  Widget build(BuildContext context) {
    final session = AppSessionScope.maybeOf(context);
    final logoUrl = session?.companyLogoUrl;
    final companyName = session?.companyName ?? 'Empresa';
    final fallbackContent = Center(child: fallback);

    return Semantics(
      image: logoUrl != null,
      label: 'Logo de $companyName',
      child: Container(
        width: size,
        height: size,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: context.appPalette.surfaceContainer,
          borderRadius: borderRadius,
          border: showBorder
              ? Border.all(color: context.appPalette.cardBorder)
              : null,
        ),
        child: logoUrl == null
            ? fallbackContent
            : Image.network(
                logoUrl,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) => fallbackContent,
              ),
      ),
    );
  }
}
