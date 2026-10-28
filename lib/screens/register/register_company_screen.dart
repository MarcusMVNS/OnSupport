import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/backend/backend_action.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/theme/app_palette.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_text_field.dart';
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
  String? _createdCompanyCode;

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
      final result = await repository.registerCompany(
        companyName: _companyNameController.text,
        corporateEmail: _corporateEmailController.text,
        fullName: _adminNameController.text,
        email: _adminEmailController.text,
        password: _adminPasswordController.text,
      );
      await repository.signOut();
      if (!mounted) return;
      setState(() => _createdCompanyCode = result.companyCode);
    });
  }

  Future<void> _copyCompanyCode() async {
    final companyCode = _createdCompanyCode;
    if (companyCode == null) return;
    await Clipboard.setData(ClipboardData(text: companyCode));
    if (mounted) showBackendSuccess('Código da empresa copiado.');
  }

  void _goToLogin() {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (_) => false,
    );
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
    if (_createdCompanyCode != null) {
      return _buildCompanyCreated();
    }
    return Scaffold(
      backgroundColor: context.appPalette.background,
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
                color: context.appPalette.cardBackground,
                borderRadius: BorderRadius.circular(16.0),
                border: Border.all(color: context.appPalette.cardBorder, width: 1.0),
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
                    style: context.appTextStyles.brandLogo,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),

                  // Título e Subtítulo
                  Text(
                    'Cadastro de Empresa',
                    style: context.appTextStyles.screenTitle,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Configure sua conta organizacional principal.',
                    style: context.appTextStyles.screenSubtitle,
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
                        color: context.appPalette.textSecondary,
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
                          activeColor: context.appPalette.primary,
                          checkColor: Colors.white,
                          side: BorderSide(
                            color: context.appPalette.inputBorder,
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
                              style: context.appTextStyles.footerLabel.copyWith(
                                fontSize: 12.0,
                                height: 1.3,
                              ),
                              children: [
                                TextSpan(
                                  text: 'Termos de Uso',
                                  style: TextStyle(
                                    color: context.appPalette.brandTitle,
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
                          style: context.appTextStyles.footerLabel,
                          children: [
                            TextSpan(
                              text: 'Voltar ao Login',
                              style: context.appTextStyles.footerLabel.copyWith(
                                color: context.appPalette.brandTitle,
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

  Widget _buildCompanyCreated() {
    final palette = context.appPalette;
    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Container(
              width: double.infinity,
              constraints: const BoxConstraints(maxWidth: 460),
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                color: palette.cardBackground,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: palette.cardBorder),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: palette.primary.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.check_rounded,
                      color: palette.primary,
                      size: 38,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Empresa criada com sucesso',
                    style: context.appTextStyles.screenTitle,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Guarde este código. Ele será obrigatório para o login do super-admin e para o cadastro dos demais usuários.',
                    style: context.appTextStyles.screenSubtitle,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      color: palette.inputBackground,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: palette.inputBorder),
                    ),
                    child: Column(
                      children: [
                        Text(
                          'CÓDIGO DA EMPRESA',
                          style: context.appTextStyles.sectionHeader,
                        ),
                        const SizedBox(height: 8),
                        SelectableText(
                          _createdCompanyCode!,
                          key: const Key('created-company-code'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.4,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: _copyCompanyCode,
                    icon: const Icon(Icons.copy_rounded),
                    label: const Text('COPIAR CÓDIGO'),
                  ),
                  const SizedBox(height: 16),
                  AppPrimaryButton(
                    label: 'IR PARA O LOGIN',
                    icon: Icons.login_rounded,
                    onPressed: _goToLogin,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Se a confirmação de e-mail estiver ativada, confirme sua conta antes de entrar.',
                    style: context.appTextStyles.footerLabel,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'No primeiro acesso, conclua seu perfil e os dados obrigatórios da empresa.',
                    style: context.appTextStyles.footerLabel,
                    textAlign: TextAlign.center,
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
        Text(title, style: context.appTextStyles.sectionHeader),
        const SizedBox(height: 6),
        Container(height: 1, color: context.appPalette.cardBorder),
      ],
    );
  }

  /// Label de campo com ícone
  Widget _buildFieldLabel(IconData icon, String label) {
    return Row(
      children: [
        Icon(icon, size: 16, color: context.appPalette.textLabel),
        const SizedBox(width: 6),
        Text(label, style: context.appTextStyles.fieldLabel),
      ],
    );
  }
}
