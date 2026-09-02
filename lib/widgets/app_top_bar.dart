import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/app_text_styles.dart';

/// Barra superior compartilhada do OnSupport (TopAppBar).
class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  final VoidCallback? onNotificationTap;

  const AppTopBar({
    super.key,
    this.onNotificationTap,
  });

  @override
  Size get preferredSize => const Size.fromHeight(64.0);

  @override
  Widget build(BuildContext context) {
    return Container(
      height: preferredSize.height,
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.85),
        border: const Border(
          bottom: BorderSide(
            color: Color(0x1AFFFFFF), // border-white/10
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
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Logo com avatar tecnológico
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.2),
                      width: 1.0,
                    ),
                    gradient: const RadialGradient(
                      colors: [
                        Color(0xFF0066FF),
                        Color(0xFF001849),
                      ],
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x4D0066FF),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.auto_awesome,
                      size: 16,
                      color: AppColors.brandTitle,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  'OnSupport',
                  style: AppTextStyles.brandLogo.copyWith(
                    fontSize: 20,
                  ),
                ),
              ],
            ),

            // Botão de Notificações com badge de alerta
            IconButton(
              onPressed: onNotificationTap,
              icon: Stack(
                clipBehavior: Clip.none,
                children: [
                  const Icon(
                    Icons.notifications_none_rounded,
                    color: AppColors.textLabel,
                    size: 24,
                  ),
                  Positioned(
                    top: 1,
                    right: 1,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0xFFFFB4AB),
                        boxShadow: [
                          BoxShadow(
                            color: Color(0x99FFB4AB),
                            blurRadius: 6,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
