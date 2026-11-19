import 'package:flutter/material.dart';

import '../../core/backend/backend_action.dart';
import '../pending_access/pending_access_screen.dart';
import 'forgot_password_screen.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/theme/app_palette.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/app_auth_layout.dart';
import '../../widgets/app_button.dart';
import '../register/register_user_screen.dart';
import '../register/register_company_screen.dart';
import '../dashboard/dashboard_screen.dart';
import '../profile/profile_screen.dart';

/// Tela de login do OnSupport.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.onAuthenticated});

  final ValueChanged<Map<String, dynamic>>? onAuthenticated;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with BackendAction<LoginScreen> {
  final TextEditingController _companyCodeController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _obscurePassword = true;

  Future<void> _signIn() async {
    if (_companyCodeController.text.trim().isEmpty ||
        _emailController.text.trim().isEmpty ||
        _passwordController.text.isEmpty) {
      showBackendMessage('Preencha código da empresa, e-mail e senha.');
      return;
    }
    await runBackendAction((repository) async {
      final profile = await repository.signIn(
        companyCode: _companyCodeController.text,
        email: _emailController.text,
        password: _passwordController.text,
      );
      if (!mounted) return;
      if (widget.onAuthenticated != null) {
        widget.onAuthenticated!(profile);
        return;
      }
      final profileCompleted = profile['perfil_completo_em'] != null;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute<void>(
          builder: (_) => profile['estado'] == 'pendente'
              ? const PendingAccessScreen()
              : !profileCompleted
              ? ProfileScreen(
                  isAdmin: profile['papel'] == 'super_admin',
                  canAccessQueue: false,
                  onboardingRequired: true,
                  onProfileCompleted: () async {
                    if (!mounted) return;
                    Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => DashboardScreen(
                          userRole: switch (profile['papel']) {
                            'super_admin' => UserRole.admin,
                            'tecnico' => UserRole.technician,
                            _ => UserRole.requester,
                          },
                          userName: profile['nome_completo'] as String,
                        ),
                      ),
                      (_) => false,
                    );
                  },
                )
              : DashboardScreen(
                  userRole: switch (profile['papel']) {
                    'super_admin' => UserRole.admin,
                    'tecnico' => UserRole.technician,
                    _ => UserRole.requester,
                  },
                  userName: profile['nome_completo'] as String,
                ),
        ),
      );
    });
  }

  @override
  void dispose() {
    _companyCodeController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.appPalette;
    final textStyles = context.appTextStyles;
    return AppAuthLayout(
      child: AutofillGroup(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text('Acesso ao Sistema', style: textStyles.screenTitle),
            ),
            const SizedBox(height: 6),
            Text(
              'Use o código da sua empresa, o e-mail e a senha cadastrados.',
              style: textStyles.screenSubtitle,
            ),
            const SizedBox(height: 28),
            AppTextField(
              label: 'Código da Empresa',
              labelIcon: Icons.business_outlined,
              placeholder: 'Digite o código da empresa',
              controller: _companyCodeController,
              textCapitalization: TextCapitalization.characters,
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'E-mail / ID',
              labelIcon: Icons.person_outline,
              placeholder: 'usuario@empresa.com',
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'Senha',
              labelIcon: Icons.lock_outline,
              placeholder: '••••••••',
              controller: _passwordController,
              obscureText: _obscurePassword,
              autofillHints: const [AutofillHints.password],
              suffixIcon: IconButton(
                tooltip: _obscurePassword ? 'Mostrar senha' : 'Ocultar senha',
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 20,
                  color: palette.textSecondary,
                ),
                onPressed: () {
                  setState(() {
                    _obscurePassword = !_obscurePassword;
                  });
                },
              ),
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: isSubmitting
                    ? null
                    : () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => ForgotPasswordScreen(
                            initialEmail: _emailController.text,
                          ),
                        ),
                      ),
                child: const Text('Esqueci a senha?'),
              ),
            ),
            const SizedBox(height: 12),
            AppPrimaryButton(
              label: isSubmitting ? 'Entrando…' : 'Entrar',
              onPressed: isSubmitting ? null : _signIn,
            ),
            const SizedBox(height: 10),
            AppSecondaryButton(
              label: 'Criar conta',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const RegisterUserScreen(),
                  ),
                );
              },
            ),
            const SizedBox(height: 32),
            const AppLabeledDivider(label: 'Nova organização?'),
            const SizedBox(height: 12),
            AppAdminRegisterButton(
              label: 'Registrar empresa e admin',
              icon: Icons.domain_add_rounded,
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const RegisterCompanyScreen(),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
