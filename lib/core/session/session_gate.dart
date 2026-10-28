import 'package:flutter/material.dart';

import '../../screens/dashboard/dashboard_screen.dart';
import '../../screens/company/company_settings_screen.dart';
import '../../screens/login/login_screen.dart';
import '../../screens/pending_access/pending_access_screen.dart';
import '../../screens/profile/profile_screen.dart';
import '../theme/app_palette.dart';
import 'app_session_controller.dart';

/// Mounts exactly one navigation tree for the current access state. Changing
/// phase changes the Navigator key, which removes every route from the previous
/// phase and prevents an incomplete profile from returning to protected pages.
class SessionGate extends StatelessWidget {
  const SessionGate({super.key, required this.controller});

  final AppSessionController controller;

  @override
  Widget build(BuildContext context) {
    return AppSessionScope(
      controller: controller,
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final phase = controller.phase;
          return Navigator(
            key: ValueKey<String>('session-${phase.name}'),
            onGenerateInitialRoutes: (_, _) => [
              MaterialPageRoute<void>(
                settings: RouteSettings(name: '/${phase.name}'),
                builder: (_) => _screenForPhase(phase),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _screenForPhase(AppSessionPhase phase) {
    return switch (phase) {
      AppSessionPhase.loading => const _SessionLoadingScreen(),
      AppSessionPhase.signedOut => LoginScreen(
        onAuthenticated: controller.acceptProfile,
      ),
      AppSessionPhase.pendingApproval => PendingAccessScreen(
        onProfileChecked: controller.acceptProfile,
      ),
      AppSessionPhase.profileRequired => PopScope<void>(
        canPop: false,
        child: ProfileScreen(
          isAdmin: controller.isAdmin,
          canAccessQueue: false,
          onboardingRequired: true,
          onProfileCompleted: controller.refreshProfile,
        ),
      ),
      AppSessionPhase.companyRequired => PopScope<void>(
        canPop: false,
        child: CompanySettingsScreen(
          onboardingRequired: true,
          onCompanyCompleted: controller.refreshProfile,
        ),
      ),
      AppSessionPhase.ready => DashboardScreen(
        userRole: switch (controller.role) {
          'super_admin' => UserRole.admin,
          'tecnico' => UserRole.technician,
          _ => UserRole.requester,
        },
        userName: controller.userName,
      ),
      AppSessionPhase.accessDenied => _SessionStatusScreen(
        icon: Icons.lock_person_rounded,
        title: 'Acesso não autorizado',
        message:
            'Seu acesso foi bloqueado ou rejeitado. Entre em contato com o administrador da empresa.',
        primaryLabel: 'SAIR DA CONTA',
        onPrimary: controller.signOut,
      ),
      AppSessionPhase.failure => _SessionStatusScreen(
        icon: Icons.cloud_off_rounded,
        title: 'Não foi possível carregar o perfil',
        message:
            controller.errorMessage ??
            'Verifique sua conexão e tente novamente.',
        primaryLabel: 'TENTAR NOVAMENTE',
        onPrimary: controller.refreshProfile,
        secondaryLabel: 'Sair da conta',
        onSecondary: controller.signOut,
      ),
    };
  }
}

class _SessionLoadingScreen extends StatelessWidget {
  const _SessionLoadingScreen();

  @override
  Widget build(BuildContext context) {
    final palette = context.appPalette;
    return Scaffold(
      backgroundColor: palette.background,
      body: Center(
        child: Semantics(
          label: 'Carregando sessão',
          child: CircularProgressIndicator(color: palette.primary),
        ),
      ),
    );
  }
}

class _SessionStatusScreen extends StatefulWidget {
  const _SessionStatusScreen({
    required this.icon,
    required this.title,
    required this.message,
    required this.primaryLabel,
    required this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
  });

  final IconData icon;
  final String title;
  final String message;
  final String primaryLabel;
  final Future<void> Function() onPrimary;
  final String? secondaryLabel;
  final Future<void> Function()? onSecondary;

  @override
  State<_SessionStatusScreen> createState() => _SessionStatusScreenState();
}

class _SessionStatusScreenState extends State<_SessionStatusScreen> {
  bool _submitting = false;

  Future<void> _run(Future<void> Function() action) async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.appPalette;
    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.cardBackground,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: palette.cardBorder),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(widget.icon, size: 44, color: palette.brandTitle),
                      const SizedBox(height: 18),
                      Text(
                        widget.title,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        widget.message,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: palette.textSecondary,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: _submitting
                              ? null
                              : () => _run(widget.onPrimary),
                          child: _submitting
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text(widget.primaryLabel),
                        ),
                      ),
                      if (widget.secondaryLabel != null &&
                          widget.onSecondary != null) ...[
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: _submitting
                              ? null
                              : () => _run(widget.onSecondary!),
                          child: Text(widget.secondaryLabel!),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
