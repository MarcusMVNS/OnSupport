import 'package:flutter/material.dart';

import '../core/constants/app_spacing.dart';
import '../core/constants/app_text_styles.dart';
import '../core/models/ticket_status.dart';
import '../core/theme/app_palette.dart';
import 'app_brand.dart';

/// Estrutura das telas de acesso (login, cadastros, recuperação de senha).
///
/// Em telas largas, um painel à esquerda mostra o ciclo de vida do chamado
/// nas cores do sistema de status; o formulário fica à direita, sem cartão.
/// Em telas estreitas, a marca aparece acima do formulário.
class AppAuthLayout extends StatelessWidget {
  const AppAuthLayout({
    super.key,
    required this.child,
    this.maxFormWidth = 420,
    this.leading,
  });

  /// Conteúdo do formulário.
  final Widget child;

  final double maxFormWidth;

  /// Ação opcional acima do formulário (ex.: voltar).
  final Widget? leading;

  static const double wideBreakpoint = 960;

  @override
  Widget build(BuildContext context) {
    final palette = context.appPalette;
    return Scaffold(
      backgroundColor: palette.background,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= wideBreakpoint;
          final form = SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: wide ? 48 : AppSpacing.marginMobile,
                  vertical: wide ? 48 : 24,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxFormWidth),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (leading != null) ...[
                        Align(alignment: Alignment.centerLeft, child: leading),
                        const SizedBox(height: 16),
                      ],
                      if (!wide) ...[
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: AppBrandLockup(iconSize: 44),
                        ),
                        const SizedBox(height: 32),
                      ],
                      child,
                    ],
                  ),
                ),
              ),
            ),
          );
          if (!wide) return form;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Expanded(flex: 5, child: _LifecyclePanel()),
              Expanded(flex: 6, child: form),
            ],
          );
        },
      ),
    );
  }
}

class _LifecyclePanel extends StatelessWidget {
  const _LifecyclePanel();

  static const _steps = [
    (
      TicketStatus.newTicket,
      'A triagem com IA classifica o relato e direciona para a área certa.',
    ),
    (
      TicketStatus.inProgress,
      'Um técnico assume o chamado e conversa com você por ele.',
    ),
    (TicketStatus.solved, 'A solução proposta aguarda a sua aprovação.'),
    (
      TicketStatus.closed,
      'Você aprova e o atendimento termina, ou reabre se o problema voltar.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final palette = context.appPalette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(right: BorderSide(color: palette.cardBorder)),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(56, 48, 48, 48),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const AppBrandLockup(),
              const Spacer(),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Text(
                  'Do chamado à solução, com a mesma clareza para quem pede '
                  'e para quem atende.',
                  style: AppFonts.sans(
                    fontSize: AppTypeScale.headingLarge,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.6,
                    height: 1.2,
                    color: palette.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 40),
              for (var i = 0; i < _steps.length; i++)
                _LifecycleStep(
                  status: _steps[i].$1,
                  description: _steps[i].$2,
                  last: i == _steps.length - 1,
                ),
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }
}

class _LifecycleStep extends StatelessWidget {
  const _LifecycleStep({
    required this.status,
    required this.description,
    required this.last,
  });

  final TicketStatus status;
  final String description;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final palette = context.appPalette;
    final color = palette.statusColor(status);
    // A linha entre os pontos é posicionada no Stack, que toma a altura do
    // texto já medido. Antes, o IntrinsicHeight guardava a altura calculada
    // com a fonte substituta e o texto estourava quando a fonte carregava.
    return Stack(
      children: [
        if (!last)
          Positioned(
            left: 9,
            top: 26,
            bottom: 4,
            child: Container(width: 2, color: palette.cardBorder),
          ),
        Padding(
          padding: EdgeInsets.only(bottom: last ? 0 : 22),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 4, left: 4, right: 4),
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: color.withValues(alpha: 0.25),
                      width: 3,
                      strokeAlign: BorderSide.strokeAlignOutside,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      status.label,
                      style: AppFonts.sans(
                        fontSize: AppTypeScale.body,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 400),
                      child: Text(
                        description,
                        style: AppFonts.sans(
                          fontSize: AppTypeScale.bodySmall,
                          color: palette.textSecondary,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Divisor com texto ao centro ("Nova organização?").
class AppLabeledDivider extends StatelessWidget {
  const AppLabeledDivider({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Divider()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(label, style: context.appTextStyles.caption),
        ),
        const Expanded(child: Divider()),
      ],
    );
  }
}
