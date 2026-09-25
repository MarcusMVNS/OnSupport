import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';

/// Barra de navegação inferior (BottomNavBar) com suporte aos itens do OnSupport.
class AppBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int>? onTap;
  final bool showCompanyTab;
  final bool showQueueTab;

  const AppBottomNavBar({
    super.key,
    this.currentIndex = 0,
    this.onTap,
    this.showCompanyTab = false,
    this.showQueueTab = false,
  });

  @override
  Widget build(BuildContext context) {
    final items = [
      _NavItem(
        logicalIndex: 0,
        icon: Icons.grid_view_outlined,
        filledIcon: Icons.grid_view_rounded,
        label: 'Dashboard',
      ),
      _NavItem(
        logicalIndex: 1,
        icon: Icons.confirmation_number_outlined,
        filledIcon: Icons.confirmation_number_rounded,
        label: 'Tickets',
      ),
      if (showQueueTab)
        _NavItem(
          logicalIndex: 2,
          icon: Icons.group_work_outlined,
          filledIcon: Icons.group_work_rounded,
          label: 'Fila',
        ),
      _NavItem(
        logicalIndex: 3,
        icon: Icons.person_outline,
        filledIcon: Icons.person_rounded,
        label: 'Perfil',
      ),
      if (showCompanyTab)
        _NavItem(
          logicalIndex: 4,
          icon: Icons.business_outlined,
          filledIcon: Icons.business_rounded,
          label: 'Empresa',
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
            final isActive = item.logicalIndex == currentIndex;

            return InkWell(
              onTap: () => onTap?.call(item.logicalIndex),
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
                        fontWeight: isActive
                            ? FontWeight.w700
                            : FontWeight.w500,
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
  final int logicalIndex;
  final IconData icon;
  final IconData? filledIcon;
  final String label;

  _NavItem({
    required this.logicalIndex,
    required this.icon,
    this.filledIcon,
    required this.label,
  });
}
