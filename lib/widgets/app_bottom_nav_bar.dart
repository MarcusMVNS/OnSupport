import 'package:flutter/material.dart';

import '../core/constants/app_spacing.dart';
import '../core/constants/app_text_styles.dart';
import '../core/theme/app_palette.dart';

/// Navegação principal do OnSupport.
///
/// Abaixo de [AppSpacing.breakpointDesktop] é uma barra inferior; a partir
/// dela, a mesma navegação vira uma barra lateral. Os destinos, as permissões
/// por papel e o comportamento de [onTap] são idênticos nos dois formatos.
///
/// Uso nas telas:
/// ```dart
/// final navigation = AppBottomNavBar(...);
/// return Scaffold(
///   bottomNavigationBar: navigation,
///   body: AppBottomNavBar.frame(context, navigation, conteudo),
/// );
/// ```
class AppBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int>? onTap;
  final bool showCompanyTab;
  final bool showQueueTab;
  final bool showProjectsTab;

  const AppBottomNavBar({
    super.key,
    this.currentIndex = 0,
    this.onTap,
    this.showCompanyTab = false,
    this.showQueueTab = false,
    this.showProjectsTab = false,
  });

  /// Largura a partir da qual a navegação fica na lateral.
  static bool usesSideNavigation(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= AppSpacing.breakpointDesktop;

  /// Abre um destino da barra sem empilhar telas.
  ///
  /// Mantém apenas a primeira rota (o Dashboard) por baixo: a troca entre
  /// destinos é feita só pela barra, sem seta de voltar entre eles.
  static Future<void> openTab(BuildContext context, Widget screen) {
    return Navigator.of(context).pushAndRemoveUntil<void>(
      MaterialPageRoute<void>(builder: (_) => screen),
      (route) => route.isFirst,
    );
  }

  /// Posiciona a barra lateral ao lado de [body] em telas largas.
  static Widget frame(
    BuildContext context,
    AppBottomNavBar? navigation,
    Widget body,
  ) {
    if (navigation == null || !usesSideNavigation(context)) return body;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _AppSideNavigation(navigation: navigation),
        Expanded(child: body),
      ],
    );
  }

  List<_NavItem> get _items => [
    const _NavItem(
      logicalIndex: 0,
      icon: Icons.grid_view_outlined,
      filledIcon: Icons.grid_view_rounded,
      label: 'Dashboard',
    ),
    const _NavItem(
      logicalIndex: 1,
      icon: Icons.confirmation_number_outlined,
      filledIcon: Icons.confirmation_number_rounded,
      label: 'Tickets',
    ),
    if (showQueueTab)
      const _NavItem(
        logicalIndex: 2,
        icon: Icons.inbox_outlined,
        filledIcon: Icons.inbox_rounded,
        label: 'Fila',
      ),
    if (showProjectsTab)
      const _NavItem(
        logicalIndex: 5,
        icon: Icons.view_kanban_outlined,
        filledIcon: Icons.view_kanban_rounded,
        label: 'Projetos',
      ),
    const _NavItem(
      logicalIndex: 3,
      icon: Icons.person_outline,
      filledIcon: Icons.person_rounded,
      label: 'Perfil',
    ),
    if (showCompanyTab)
      const _NavItem(
        logicalIndex: 4,
        icon: Icons.business_outlined,
        filledIcon: Icons.business_rounded,
        label: 'Empresa',
      ),
  ];

  @override
  Widget build(BuildContext context) {
    if (usesSideNavigation(context)) return const SizedBox.shrink();

    final palette = context.appPalette;
    final items = _items;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(top: BorderSide(color: palette.cardBorder)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Row(
            children: [
              for (final item in items)
                Expanded(
                  child: _BottomNavItem(
                    item: item,
                    active: item.logicalIndex == currentIndex,
                    onTap: () => onTap?.call(item.logicalIndex),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomNavItem extends StatelessWidget {
  const _BottomNavItem({
    required this.item,
    required this.active,
    required this.onTap,
  });

  final _NavItem item;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.appPalette;
    final color = active ? palette.brandTitle : palette.textSecondary;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Semantics(
      button: true,
      selected: active,
      label: item.label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppSpacing.borderRadiusControl,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                width: 52,
                height: 28,
                decoration: BoxDecoration(
                  color: active ? palette.primarySoft : Colors.transparent,
                  borderRadius: AppSpacing.borderRadiusFull,
                ),
                child: Icon(
                  active ? item.filledIcon : item.icon,
                  size: 21,
                  color: color,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppFonts.sans(
                  fontSize: AppTypeScale.caption,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AppSideNavigation extends StatelessWidget {
  const _AppSideNavigation({required this.navigation});

  final AppBottomNavBar navigation;

  @override
  Widget build(BuildContext context) {
    final palette = context.appPalette;
    final items = navigation._items;
    final selected = items.indexWhere(
      (item) => item.logicalIndex == navigation.currentIndex,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(right: BorderSide(color: palette.cardBorder)),
      ),
      child: NavigationRail(
        selectedIndex: selected < 0 ? null : selected,
        onDestinationSelected: (index) =>
            navigation.onTap?.call(items[index].logicalIndex),
        labelType: NavigationRailLabelType.all,
        groupAlignment: -0.92,
        minWidth: 88,
        destinations: [
          for (final item in items)
            NavigationRailDestination(
              icon: Icon(item.icon),
              selectedIcon: Icon(item.filledIcon),
              label: Text(item.label),
              padding: const EdgeInsets.symmetric(vertical: 4),
            ),
        ],
      ),
    );
  }
}

class _NavItem {
  final int logicalIndex;
  final IconData icon;
  final IconData filledIcon;
  final String label;

  const _NavItem({
    required this.logicalIndex,
    required this.icon,
    required this.filledIcon,
    required this.label,
  });
}
