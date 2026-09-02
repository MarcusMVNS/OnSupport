import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';

/// Barra de navegação inferior (BottomNavBar) com suporte aos itens do OnSupport.
class AppBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int>? onTap;

  const AppBottomNavBar({
    super.key,
    this.currentIndex = 4, // 4 = Empresa
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final items = [
      _NavItem(icon: Icons.dashboard_outlined, label: 'Dashboard'),
      _NavItem(icon: Icons.confirmation_number_outlined, label: 'Tickets'),
      _NavItem(icon: Icons.assignment_outlined, label: 'Tasks'),
      _NavItem(icon: Icons.account_circle_outlined, label: 'Perfil'),
      _NavItem(
        icon: Icons.business,
        label: 'Empresa',
        filledIcon: Icons.business_rounded,
      ),
    ];

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow.withValues(alpha: 0.95),
        border: const Border(
          top: BorderSide(
            color: Color(0x14FFFFFF), // border-white/5
            width: 1.0,
          ),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x80000000),
            blurRadius: 16,
            offset: Offset(0, -4),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: SafeArea(
        top: false,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: List.generate(items.length, (index) {
            final item = items[index];
            final isActive = index == currentIndex;

            return InkWell(
              onTap: () => onTap?.call(index),
              borderRadius: BorderRadius.circular(20),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: EdgeInsets.symmetric(
                  horizontal: isActive ? 16.0 : 8.0,
                  vertical: 4.0,
                ),
                decoration: BoxDecoration(
                  color: isActive
                      ? AppColors.primaryButton.withValues(alpha: 0.15)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isActive && item.filledIcon != null
                          ? item.filledIcon
                          : item.icon,
                      size: 22,
                      color: isActive
                          ? AppColors.brandTitle
                          : AppColors.textGray,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.label,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight:
                            isActive ? FontWeight.w700 : FontWeight.w500,
                        color: isActive
                            ? AppColors.brandTitle
                            : AppColors.textGray,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

class _NavItem {
  final IconData icon;
  final IconData? filledIcon;
  final String label;

  _NavItem({
    required this.icon,
    this.filledIcon,
    required this.label,
  });
}
