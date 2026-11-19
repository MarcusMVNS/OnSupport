import 'package:flutter/material.dart';

import '../../core/backend/backend_action.dart';
import '../../core/session/app_session_controller.dart';
import '../dashboard/dashboard_screen.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/theme/app_palette.dart';
import '../../widgets/app_auth_layout.dart';
import '../../widgets/app_brand.dart';
import '../login/login_screen.dart';
import '../profile/profile_screen.dart';

/// Tela de Espera da Aprovação do Acesso (Acesso Pendente) do OnSupport.
class PendingAccessScreen extends StatefulWidget {
  const PendingAccessScreen({super.key, this.onProfileChecked});

  final ValueChanged<Map<String, dynamic>>? onProfileChecked;

  @override
  State<PendingAccessScreen> createState() => _PendingAccessScreenState();
}

class _PendingAccessScreenState extends State<PendingAccessScreen>
    with BackendAction<PendingAccessScreen> {
  bool get _isChecking => isSubmitting;

  void _handleCheckStatus() async {
    await runBackendAction((repository) async {
      final profile = await repository.currentProfile();
      if (!mounted) return;
      if (profile['estado'] == 'ativo') {
        if (widget.onProfileChecked != null) {
          widget.onProfileChecked!(profile);
          return;
        }
        final profileCompleted = profile['perfil_completo_em'] != null;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute<void>(
            builder: (_) => profileCompleted
                ? DashboardScreen(
                    userRole: switch (profile['papel']) {
                      'super_admin' => UserRole.admin,
                      'tecnico' => UserRole.technician,
                      _ => UserRole.requester,
                    },
                    userName: profile['nome_completo'] as String,
                  )
                : ProfileScreen(
                    isAdmin: profile['papel'] == 'super_admin',
                    canAccessQueue: false,
                    onboardingRequired: true,
                  ),
          ),
        );
      } else {
        showBackendMessage(
          profile['estado'] == 'pendente'
              ? 'Seu acesso ainda está pendente de aprovação pelo administrador.'
              : 'Seu acesso não está autorizado.',
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.appPalette;
    final textStyles = context.appTextStyles;
    return AppAuthLayout(
      maxFormWidth: 400,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: palette.surfaceContainer,
              borderRadius: AppSpacing.borderRadiusCard,
              border: Border.all(color: palette.cardBorder),
            ),
            child: Icon(
              Icons.lock_clock_rounded,
              size: 28,
              color: palette.warning,
            ),
          ),
          const SizedBox(height: 24),
          Semantics(
            header: true,
            child: Text('Acesso Pendente', style: textStyles.screenTitle),
          ),
          const SizedBox(height: 8),
          Text(
            'Aguarde a atribuição de acesso pelo administrador do sistema para visualizar o dashboard.',
            style: textStyles.screenSubtitle,
          ),
          const SizedBox(height: 16),
          AppToneBadge(
            label: 'Sistema bloqueado',
            color: palette.warning,
            dot: true,
          ),
          const SizedBox(height: 32),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: FilledButton.icon(
              onPressed: _isChecking ? null : _handleCheckStatus,
              icon: _isChecking
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: palette.textSecondary,
                      ),
                    )
                  : const Icon(Icons.refresh_rounded),
              label: const Text('Verificar Status'),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: OutlinedButton.icon(
              onPressed: () async {
                final session = AppSessionScope.maybeOf(context);
                if (session != null) {
                  await session.signOut();
                  return;
                }
                await runBackendAction((repository) async {
                  await repository.signOut();
                  if (!context.mounted) return;
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                    (route) => false,
                  );
                });
              },
              icon: const Icon(Icons.exit_to_app_rounded),
              label: const Text('Voltar para Login'),
            ),
          ),
        ],
      ),
    );
  }
}
