import 'package:flutter/material.dart';

import '../core/theme/app_palette.dart';
import '../core/constants/app_text_styles.dart';
import 'company_logo.dart';

/// Barra superior compartilhada do OnSupport (TopAppBar).
class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  const AppTopBar({super.key});

  @override
  Size get preferredSize => const Size.fromHeight(64.0);

  @override
  Widget build(BuildContext context) {
    return Container(
      height: preferredSize.height,
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      decoration: BoxDecoration(
        color: context.appPalette.surface.withValues(alpha: 0.85),
        border: Border(
          bottom: BorderSide(
            color: context.appPalette.cardBorder,
            width: 1.0,
          ),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A0066FF),
            blurRadius: 15,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: Row(
          children: [
            // Logo com avatar tecnológico
            Row(
              children: [
                CompanyLogo(
                  size: 32,
                  borderRadius: BorderRadius.circular(9),
                  fallback: Icon(
                    Icons.auto_awesome,
                    size: 16,
                    color: context.appPalette.brandTitle,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  'OnSupport',
                  style: context.appTextStyles.brandLogo.copyWith(fontSize: 20),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
