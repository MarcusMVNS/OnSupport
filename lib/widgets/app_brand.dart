import 'package:flutter/material.dart';

import '../core/constants/app_spacing.dart';
import '../core/constants/app_text_styles.dart';
import '../core/models/ticket_status.dart';
import '../core/theme/app_palette.dart';

/// Asset do ícone oficial do OnSupport.
const String kOnSupportIconAsset = 'assets/brand/onsupport_icon.png';

/// Marca do OnSupport na barra superior: ícone oficial + nome do produto.
///
/// É fixa em todas as telas; o logo enviado pela empresa não aparece aqui.
class AppBrandTitle extends StatelessWidget {
  const AppBrandTitle({super.key, this.showWordmark = true});

  final bool showWordmark;

  @override
  Widget build(BuildContext context) {
    final palette = context.appPalette;
    return Semantics(
      label: 'OnSupport',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const AppBrandMark(size: 32),
          if (showWordmark) ...[
            const SizedBox(width: 10),
            Text(
              'OnSupport',
              style: AppFonts.sans(
                fontSize: AppTypeScale.titleSmall,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
                color: palette.textPrimary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Logo completo (ícone, nome e "AI HELPDESK"), para as telas de acesso.
class AppBrandLockup extends StatelessWidget {
  const AppBrandLockup({super.key, this.iconSize = 48});

  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final palette = context.appPalette;
    final scale = iconSize / 48;
    return Semantics(
      label: 'OnSupport, AI Helpdesk',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppBrandMark(size: iconSize),
          SizedBox(width: 12 * scale),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'OnSupport',
                style: AppFonts.sans(
                  fontSize: 26 * scale,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6 * scale,
                  height: 1.05,
                  color: palette.textPrimary,
                ),
              ),
              SizedBox(height: 2 * scale),
              Text(
                'AI HELPDESK',
                style: AppFonts.sans(
                  fontSize: 11 * scale + 1,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 2.4 * scale,
                  height: 1.2,
                  color: palette.link,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Ícone oficial do OnSupport.
class AppBrandMark extends StatelessWidget {
  const AppBrandMark({super.key, this.size = 32});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      kOnSupportIconAsset,
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
      errorBuilder: (context, _, _) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: context.appPalette.primary,
          borderRadius: AppSpacing.borderRadiusControl,
        ),
        child: Icon(
          Icons.support_agent_rounded,
          size: size * 0.58,
          color: context.appPalette.onPrimary,
        ),
      ),
    );
  }
}

/// Badge de status do chamado. Uma cor por estado, igual em toda a interface.
class AppStatusBadge extends StatelessWidget {
  const AppStatusBadge({super.key, required this.status, this.label});

  final TicketStatus status;

  /// Texto alternativo (por padrão, o rótulo do status).
  final String? label;

  @override
  Widget build(BuildContext context) {
    final color = context.appPalette.statusColor(status);
    return AppToneBadge(label: label ?? status.label, color: color, dot: true);
  }
}

/// Badge com tom de cor (categoria, prioridade, área, papel...).
class AppToneBadge extends StatelessWidget {
  const AppToneBadge({
    super.key,
    required this.label,
    required this.color,
    this.dot = false,
    this.icon,
  });

  final String label;
  final Color color;
  final bool dot;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    // No tema claro, o texto de 12px sobre o fundo tingido não atingia 4,5:1;
    // escurecer 15% mantém a cor reconhecível e passa de 5,2:1.
    final light = Theme.of(context).brightness == Brightness.light;
    final ink = light ? Color.lerp(color, Colors.black, 0.15)! : color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: light ? 0.10 : 0.12),
        borderRadius: AppSpacing.borderRadiusControl,
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: ink, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ] else if (icon != null) ...[
            Icon(icon, size: 13, color: ink),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: AppFonts.sans(
                fontSize: AppTypeScale.caption,
                fontWeight: FontWeight.w600,
                color: ink,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
