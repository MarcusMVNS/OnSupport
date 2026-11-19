import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/backend/backend_action.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/legal/terms_of_use.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/theme/app_palette.dart';
import '../../widgets/app_auth_layout.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/terms_acceptance_field.dart';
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
    if (!_agreeToTerms) {
      showBackendMessage('Leia e aceite os Termos de Uso para continuar.');
      return;
    }
    if (_companyNameController.text.trim().length < 2 ||
        _adminNameController.text.trim().length < 2 ||
        !_corporateEmailController.text.contains('@') ||
        !_adminEmailController.text.contains('@') ||
        _adminPasswordController.text.length < 8) {
      showBackendMessage(
        'Preencha os dados e use senha com pelo menos 8 caracteres.',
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
        acceptedTermsVersion: TermsOfUse.version,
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
    final palette = context.appPalette;
    final textStyles = context.appTextStyles;
    return AppAuthLayout(
      maxFormWidth: 440,
      child: AutofillGroup(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text('Cadastro de Empresa', style: textStyles.screenTitle),
            ),
            const SizedBox(height: 6),
            Text(
              'Configure sua conta organizacional principal.',
              style: textStyles.screenSubtitle,
            ),
            const SizedBox(height: 28),
            _buildSectionHeader('Dados da organização'),
            const SizedBox(height: 14),
            AppTextField(
              label: 'Nome da Empresa',
              labelIcon: Icons.business_outlined,
              placeholder: 'ex: CyberDyne Systems',
              controller: _companyNameController,
              autofillHints: const [AutofillHints.organizationName],
            ),
            const SizedBox(height: 14),
            AppTextField(
              label: 'E-mail Corporativo',
              labelIcon: Icons.mail_outline_rounded,
              placeholder: 'admin@empresa.com',
              controller: _corporateEmailController,
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 28),
            _buildSectionHeader('Dados do super-admin'),
            const SizedBox(height: 14),
            AppTextField(
              label: 'Nome Completo',
              labelIcon: Icons.person_outline_rounded,
              placeholder: 'Nome do Administrador',
              controller: _adminNameController,
              autofillHints: const [AutofillHints.name],
            ),
            const SizedBox(height: 14),
            AppTextField(
              label: 'E-mail',
              labelIcon: Icons.alternate_email_rounded,
              placeholder: 'admin@exemplo.com',
              controller: _adminEmailController,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
            ),
            const SizedBox(height: 14),
            AppTextField(
              label: 'Senha',
              labelIcon: Icons.lock_outline_rounded,
              placeholder: '••••••••',
              controller: _adminPasswordController,
              obscureText: _obscurePassword,
              autofillHints: const [AutofillHints.newPassword],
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
            const SizedBox(height: 20),
            TermsAcceptanceField(
              value: _agreeToTerms,
              enabled: !isSubmitting,
              trailingText: ' e reconheço que esta conta será o Super-Admin organizacional.',
              onChanged: (value) => setState(() => _agreeToTerms = value),
            ),
            const SizedBox(height: 24),
            AppPrimaryButton(
              label: isSubmitting ? 'Criando…' : 'Criar organização',
              onPressed: isSubmitting ? null : _register,
            ),
            const SizedBox(height: 20),
            const Divider(),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('Já possui registro?', style: textStyles.footerLabel),
                TextButton(
                  onPressed: () {
                    if (Navigator.canPop(context)) {
                      Navigator.pop(context);
                    }
                  },
                  child: const Text('Voltar ao login'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompanyCreated() {
    final palette = context.appPalette;
    final textStyles = context.appTextStyles;
    return AppAuthLayout(
      maxFormWidth: 440,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.check_circle_rounded,
                color: palette.success,
                size: 28,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    'Empresa criada com sucesso',
                    style: textStyles.screenTitle,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Guarde este código. Ele será obrigatório para o login do super-admin e para o cadastro dos demais usuários.',
            style: textStyles.screenSubtitle,
          ),
          const SizedBox(height: 24),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(18, 14, 8, 14),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: AppSpacing.borderRadiusCard,
              border: Border.all(color: palette.cardBorder),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Código da empresa', style: textStyles.caption),
                      const SizedBox(height: 4),
                      SelectableText(
                        _createdCompanyCode!,
                        key: const Key('created-company-code'),
                        style: AppFonts.mono(
                          color: palette.textPrimary,
                          fontSize: AppTypeScale.heading,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _copyCompanyCode,
                  icon: const Icon(Icons.copy_rounded),
                  label: const Text('Copiar código'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          AppPrimaryButton(label: 'Ir para o login', onPressed: _goToLogin),
          const SizedBox(height: 16),
          Text(
            'Se a confirmação de e-mail estiver ativada, confirme sua conta antes de entrar.',
            style: textStyles.caption,
          ),
          const SizedBox(height: 6),
          Text(
            'No primeiro acesso, conclua seu perfil e os dados obrigatórios da empresa.',
            style: textStyles.caption,
          ),
        ],
      ),
    );
  }

  /// Título de seção do formulário.
  Widget _buildSectionHeader(String title) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: context.appTextStyles.sectionHeader),
        ),
        const SizedBox(height: 8),
        const Divider(),
      ],
    );
  }
}
