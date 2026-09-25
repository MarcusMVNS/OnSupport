import 'package:flutter/material.dart';

import '../../core/backend/backend_action.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_text_styles.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/app_button.dart';
import '../login/login_screen.dart';

/// Tela de Cadastro de Empresa (Registrar Empresa e Super-Admin) do OnSupport.
class RegisterCompanyScreen extends StatefulWidget {
  const RegisterCompanyScreen({super.key});

  @override
  State<RegisterCompanyScreen> createState() => _RegisterCompanyScreenState();
}

class _RegisterCompanyScreenState extends State<RegisterCompanyScreen>
    with BackendAction<RegisterCompanyScreen> {
  final TextEditingController _companyNameController = TextEditingController();
  final TextEditingController _corporateEmailController =
      TextEditingController();
  final TextEditingController _adminNameController = TextEditingController();
  final TextEditingController _adminEmailController = TextEditingController();
  final TextEditingController _adminPasswordController =
      TextEditingController();

  bool _obscurePassword = true;
  bool _agreeToTerms = false;

  Future<void> _register() async {
    if (!_agreeToTerms ||
        _companyNameController.text.trim().length < 2 ||
        _adminNameController.text.trim().length < 2 ||
        !_corporateEmailController.text.contains('@') ||
        !_adminEmailController.text.contains('@') ||
        _adminPasswordController.text.length < 8) {
      showBackendMessage(
        'Preencha os dados, use senha com pelo menos 8 caracteres e aceite os termos.',
      );
      return;
    }
    await runBackendAction((repository) async {
      await repository.registerCompany(
        companyName: _companyNameController.text,
        corporateEmail: _corporateEmailController.text,
        fullName: _adminNameController.text,
        email: _adminEmailController.text,
        password: _adminPasswordController.text,
      );
      await repository.signOut();
      if (!mounted) return;
      showBackendSuccess(
        'Empresa criada. Confirme seu e-mail; no primeiro acesso, deixe o código da empresa em branco.',
      );
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
        (_) => false,
      );
    });
  }

  @override
  void dispose() {
    _companyNameController.dispose();
    _corporateEmailController.dispose();
    _adminNameController.dispose();
    _adminEmailController.dispose();
    _adminPasswordController.dispose();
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
              constraints: const BoxConstraints(maxWidth: 420),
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
                    color: Color(0x80000000),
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
                    'Cadastro de Empresa',
                    style: AppTextStyles.screenTitle,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Configure sua conta organizacional principal.',
                    style: AppTextStyles.screenSubtitle,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),

                  // SEÇÃO 1: DADOS DA ORGANIZAÇÃO
                  _buildSectionHeader('DADOS DA ORGANIZAÇÃO'),
                  const SizedBox(height: 14),

                  // Campo: Nome da Empresa
                  _buildFieldLabel(Icons.business_outlined, 'Nome da Empresa'),
                  const SizedBox(height: 6),
                  AppTextField(
                    placeholder: 'ex: CyberDyne Systems',
                    controller: _companyNameController,
                  ),
                  const SizedBox(height: 14),

                  // Campo: E-mail Corporativo
                  _buildFieldLabel(
                    Icons.mail_outline_rounded,
                    'E-mail Corporativo',
                  ),
                  const SizedBox(height: 6),
                  AppTextField(
                    placeholder: 'admin@empresa.com',
                    controller: _corporateEmailController,
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 20),

                  // SEÇÃO 2: DADOS DO SUPER-ADMIN
                  _buildSectionHeader('DADOS DO SUPER-ADMIN'),
                  const SizedBox(height: 14),

                  // Campo: Nome Completo
                  _buildFieldLabel(
                    Icons.person_outline_rounded,
                    'Nome Completo',
                  ),
                  const SizedBox(height: 6),
                  AppTextField(
                    placeholder: 'Nome do Administrador',
                    controller: _adminNameController,
                  ),
                  const SizedBox(height: 14),

                  // Campo: E-mail
                  _buildFieldLabel(Icons.alternate_email_rounded, 'E-mail'),
                  const SizedBox(height: 6),
                  AppTextField(
                    placeholder: 'admin@exemplo.com',
                    controller: _adminEmailController,
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 14),

                  // Campo: Senha
                  _buildFieldLabel(Icons.lock_outline_rounded, 'Senha'),
                  const SizedBox(height: 6),
                  AppTextField(
                    placeholder: '••••••••',
                    controller: _adminPasswordController,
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
                  const SizedBox(height: 16),

                  // Checkbox: Termos de Uso
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: Checkbox(
                          value: _agreeToTerms,
                          activeColor: AppColors.primaryButton,
                          checkColor: Colors.white,
                          side: const BorderSide(
                            color: AppColors.inputBorder,
                            width: 1.5,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4.0),
                          ),
                          onChanged: (value) {
                            setState(() {
                              _agreeToTerms = value ?? false;
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            setState(() {
                              _agreeToTerms = !_agreeToTerms;
                            });
                          },
                          child: Text.rich(
                            TextSpan(
                              text: 'Eu concordo com os ',
                              style: AppTextStyles.footerLabel.copyWith(
                                fontSize: 12.0,
                                height: 1.3,
                              ),
                              children: [
                                TextSpan(
                                  text: 'Termos de Uso',
                                  style: TextStyle(
                                    color: AppColors.brandTitle,
                                    decoration: TextDecoration.underline,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const TextSpan(
                                  text: ' e reconheço que esta conta será o Super-Admin organizacional.',
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Botão: CRIAR ORGANIZAÇÃO
                  AppPrimaryButton(
                    label: isSubmitting ? 'CRIANDO...' : 'CRIAR ORGANIZAÇÃO',
                    icon: Icons.arrow_forward_rounded,
                    onPressed: isSubmitting ? null : _register,
                  ),
                  const SizedBox(height: 24),

                  // Rodapé: Acessar Console
                  Center(
                    child: GestureDetector(
                      onTap: () {
                        if (Navigator.canPop(context)) {
                          Navigator.pop(context);
                        }
                      },
                      child: Text.rich(
                        TextSpan(
                          text: 'Já possui registro? ',
                          style: AppTextStyles.footerLabel,
                          children: [
                            TextSpan(
                              text: 'Voltar ao Login',
                              style: AppTextStyles.footerLabel.copyWith(
                                color: AppColors.brandTitle,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Cabeçalho de seção com linha divisória sutil
  Widget _buildSectionHeader(String title) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AppTextStyles.sectionHeader),
        const SizedBox(height: 6),
        Container(height: 1, color: Colors.white.withValues(alpha: 0.08)),
      ],
    );
  }

  /// Label de campo com ícone
  Widget _buildFieldLabel(IconData icon, String label) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppColors.textLabel),
        const SizedBox(width: 6),
        Text(label, style: AppTextStyles.fieldLabel),
      ],
    );
  }
}
