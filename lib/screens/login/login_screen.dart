import 'package:flutter/material.dart';

import '../../core/backend/backend_action.dart';
import '../pending_access/pending_access_screen.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_text_styles.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/app_button.dart';
import '../register/register_user_screen.dart';
import '../register/register_company_screen.dart';
import '../dashboard/dashboard_screen.dart';

/// Tela de Login do OnSupport idêntica ao design visual de referência.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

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
    if (_emailController.text.trim().isEmpty ||
        _passwordController.text.isEmpty) {
      showBackendMessage('Preencha e-mail e senha.');
      return;
    }
    await runBackendAction((repository) async {
      final profile = await repository.signIn(
        companyCode: _companyCodeController.text,
        email: _emailController.text,
        password: _passwordController.text,
      );
      if (!mounted) return;
      if (profile['papel'] == 'super_admin') {
        final company = profile['empresas'] as Map<String, dynamic>;
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Código da empresa'),
            content: SelectableText(
              'Compartilhe este código com sua equipe:\n${company['codigo']}',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('CONTINUAR'),
              ),
            ],
          ),
        );
        if (!mounted) return;
      }
      Navigator.pushReplacement(
        context,
        MaterialPageRoute<void>(
          builder: (_) => profile['estado'] == 'pendente'
              ? const PendingAccessScreen()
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
    return Scaffold(
      backgroundColor: AppColors.background,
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
                color: AppColors.cardBackground,
                borderRadius: BorderRadius.circular(16.0),
                border: Border.all(color: AppColors.cardBorder, width: 1.0),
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
                    style: AppTextStyles.brandLogo,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),

                  // Título e Subtítulo
                  Text(
                    'Acesso ao Sistema',
                    style: AppTextStyles.screenTitle,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Centro de Comando',
                    style: AppTextStyles.screenSubtitle,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 28),

                  // Campo: Código da Empresa
                  Row(
                    children: [
                      const Icon(
                        Icons.business_outlined,
                        size: 16,
                        color: AppColors.textLabel,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Código da Empresa',
                        style: AppTextStyles.fieldLabel,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  AppTextField(
                    placeholder: 'Código (opcional para super-admin)',
                    controller: _companyCodeController,
                  ),
                  const SizedBox(height: 16),

                  // Campo: E-mail / ID
                  Row(
                    children: [
                      const Icon(
                        Icons.person_outline,
                        size: 16,
                        color: AppColors.textLabel,
                      ),
                      const SizedBox(width: 6),
                      Text('E-mail / ID', style: AppTextStyles.fieldLabel),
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
                      const Icon(
                        Icons.lock_outline,
                        size: 16,
                        color: AppColors.textLabel,
                      ),
                      const SizedBox(width: 6),
                      Text('Senha', style: AppTextStyles.fieldLabel),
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
                        color: AppColors.textGray,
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
                        onTap: () {},
                        child: Text(
                          'Esqueci a senha?',
                          style: AppTextStyles.linkText,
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
                    style: AppTextStyles.footerLabel,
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
