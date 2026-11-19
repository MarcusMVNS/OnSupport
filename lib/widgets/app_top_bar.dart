import 'package:flutter/material.dart';

import '../core/theme/app_palette.dart';
import 'app_brand.dart';

/// Barra superior compartilhada do OnSupport.
class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  const AppTopBar({super.key});

  @override
  Size get preferredSize => const Size.fromHeight(60.0);

  @override
  Widget build(BuildContext context) {
    final palette = context.appPalette;
    return Container(
      height: preferredSize.height,
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(bottom: BorderSide(color: palette.cardBorder)),
      ),
      child: const SafeArea(
        bottom: false,
        child: Row(children: [AppBrandTitle()]),
      ),
    );
  }
}
