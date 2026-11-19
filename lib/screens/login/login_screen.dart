import 'package:flutter/material.dart';

import '../../core/backend/backend_action.dart';
import '../pending_access/pending_access_screen.dart';
import 'forgot_password_screen.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/theme/app_palette.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/app_button.dart';
import '../register/register_user_screen.dart';
import '../register/register_company_screen.dart';
import '../dashboard/dashboard_screen.dart';
import '../profile/profile_screen.dart';

/// Tela de Login do OnSupport idêntica ao design visual de referência.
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
    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: 16.0,
              vertical: 24.0,
            ),
            child: Container(
              width: double.infinity,
              constraints: const BoxConstraints(maxWidth: 400),
              padding: const EdgeInsets.symmetric(
                horizontal: 24.0,
                vertical: 32.0,
              ),
              decoration: BoxDecoration(
                color: palette.cardBackground,
                borderRadius: BorderRadius.circular(16.0),
                border: Border.all(color: palette.cardBorder, width: 1.0),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x80000000), // Sombra suave de profundidade
                    blurRadius: 30,
                    offset: Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Logo OnSupport
                  Text(
                    'OnSupport',
                    style: textStyles.brandLogo,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),

                  // Título e Subtítulo
                  Text(
                    'Acesso ao Sistema',
                    style: textStyles.screenTitle,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Centro de Comando',
                    style: textStyles.screenSubtitle,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 28),

                  // Campo: Código da Empresa
                  Row(
                    children: [
                      Icon(
                        Icons.business_outlined,
                        size: 16,
                        color: palette.textLabel,
                      ),
                      const SizedBox(width: 6),
                      Text('Código da Empresa', style: textStyles.fieldLabel),
                    ],
                  ),
                  const SizedBox(height: 6),
                  AppTextField(
                    placeholder: 'Digite o código da empresa',
                    controller: _companyCodeController,
                    textCapitalization: TextCapitalization.characters,
                  ),
                  const SizedBox(height: 16),

                  // Campo: E-mail / ID
                  Row(
                    children: [
                      Icon(
                        Icons.person_outline,
                        size: 16,
                        color: palette.textLabel,
                      ),
                      const SizedBox(width: 6),
                      Text('E-mail / ID', style: textStyles.fieldLabel),
                    ],
                  ),
                  const SizedBox(height: 6),
                  AppTextField(
                    placeholder: 'usuario@empresa.com',
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 16),

                  // Campo: Senha
                  Row(
                    children: [
                      Icon(
                        Icons.lock_outline,
                        size: 16,
                        color: palette.textLabel,
                      ),
                      const SizedBox(width: 6),
                      Text('Senha', style: textStyles.fieldLabel),
                    ],
                  ),
                  const SizedBox(height: 6),
                  AppTextField(
                    placeholder: '••••••••',
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    suffixIcon: IconButton(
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

                  // Link: Esqueci a senha?
                  Align(
                    alignment: Alignment.centerRight,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: GestureDetector(
                        onTap: isSubmitting
                            ? null
                            : () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) => ForgotPasswordScreen(
                                    initialEmail: _emailController.text,
                                  ),
                                ),
                              ),
                        child: Text(
                          'Esqueci a senha?',
                          style: textStyles.linkText,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Botão: ENTRAR
                  AppPrimaryButton(
                    label: isSubmitting ? 'ENTRANDO...' : 'ENTRAR',
                    icon: Icons.login_rounded,
                    onPressed: isSubmitting ? null : _signIn,
                  ),
                  const SizedBox(height: 10),

                  // Botão: CRIAR CONTA
                  AppSecondaryButton(
                    label: 'CRIAR CONTA',
                    icon: Icons.person_add_alt_outlined,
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

                  // Rodapé: Nova organização?
                  Text(
                    'Nova organização?',
                    style: textStyles.footerLabel,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),

                  // Botão: Registrar Empresa e Admin
                  AppAdminRegisterButton(
                    label: 'Registrar Empresa e Admin',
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
          ),
        ),
      ),
    );
  }
}
