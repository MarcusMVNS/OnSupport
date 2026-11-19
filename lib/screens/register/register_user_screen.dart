import 'package:flutter/material.dart';

import '../../core/backend/backend_action.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/legal/terms_of_use.dart';
import '../../core/models/remote_access.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/theme/app_palette.dart';
import '../../widgets/app_auth_layout.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/remote_access_platform_picker.dart';
import '../../widgets/terms_acceptance_field.dart';
import '../login/login_screen.dart';

enum RegistrationUserType { requester, technician }

/// Tela de Cadastro de Usuário (Criar conta do usuário) do OnSupport.
class RegisterUserScreen extends StatefulWidget {
  const RegisterUserScreen({super.key});

  @override
  State<RegisterUserScreen> createState() => _RegisterUserScreenState();
}

class _RegisterUserScreenState extends State<RegisterUserScreen>
    with BackendAction<RegisterUserScreen> {
  RegistrationUserType _selectedType = RegistrationUserType.requester;

  void _selectType(RegistrationUserType type) =>
      setState(() => _selectedType = type);

  Future<void> _register() async {
    if (_fullNameController.text.trim().length < 2 ||
        !_emailController.text.contains('@') ||
        _passwordController.text.length < 8 ||
        _companyCodeController.text.trim().isEmpty) {
      showBackendMessage(
        'Preencha os dados e use senha com pelo menos 8 caracteres.',
      );
      return;
    }
    final remoteAccessError = RemoteAccess.validate(
      _remotePlatform,
      _remoteCodeController.text,
    );
    if (remoteAccessError != null) {
      showBackendMessage('Acesso remoto: $remoteAccessError');
      return;
    }
    if (!_agreeToTerms) {
      showBackendMessage('Leia e aceite os Termos de Uso para continuar.');
      return;
    }
    await runBackendAction((repository) async {
      await repository.registerMember(
        companyCode: _companyCodeController.text,
        fullName: _fullNameController.text,
        email: _emailController.text,
        password: _passwordController.text,
        requestedRole: _selectedType == RegistrationUserType.technician
            ? 'tecnico'
            : 'requerente',
        acceptedTermsVersion: TermsOfUse.version,
        remoteAccessPlatform: _remotePlatform,
        remoteAccessCode: _remoteCodeController.text,
      );
      await repository.signOut();
      if (!mounted) return;
      showBackendSuccess(
        'Conta criada. Confirme seu e-mail; o acesso depende da aprovação do super-admin.',
      );
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
        (_) => false,
      );
    });
  }

  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _companyCodeController = TextEditingController();
  final TextEditingController _remoteCodeController = TextEditingController();
  String? _remotePlatform;

  bool _obscurePassword = true;
  bool _agreeToTerms = false;

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _companyCodeController.dispose();
    _remoteCodeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
              child: Text('Nova conta', style: textStyles.screenTitle),
            ),
            const SizedBox(height: 6),
            Text(
              'Registro de Acesso ao Centro de Comando',
              style: textStyles.screenSubtitle,
            ),
            const SizedBox(height: 28),
            Text('Tipo de usuário', style: textStyles.fieldLabel),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _buildTypeOption(
                    type: RegistrationUserType.requester,
                    label: 'Requerente',
                    icon: Icons.person_outline_rounded,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildTypeOption(
                    type: RegistrationUserType.technician,
                    label: 'Técnico',
                    icon: Icons.engineering_outlined,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _selectedType == RegistrationUserType.technician
                  ? 'O acesso como técnico depende da aprovação do super-admin.'
                  : 'O requerente poderá abrir e acompanhar seus chamados.',
              style: textStyles.caption,
            ),
            const SizedBox(height: 24),
            AppTextField(
              label: 'Nome Completo',
              labelIcon: Icons.person_outline_rounded,
              placeholder: 'Jane Doe',
              controller: _fullNameController,
              autofillHints: const [AutofillHints.name],
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'Endereço de E-mail',
              labelIcon: Icons.mail_outline_rounded,
              placeholder: 'agent@company.com',
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'Senha',
              labelIcon: Icons.lock_outline_rounded,
              placeholder: '••••••••',
              controller: _passwordController,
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
            const SizedBox(height: 16),
            AppTextField(
              label: 'Código da Empresa',
              labelIcon: Icons.business_outlined,
              placeholder: 'ORG-XXXX',
              controller: _companyCodeController,
              textCapitalization: TextCapitalization.characters,
            ),
            const SizedBox(height: 24),
            Text('Acesso Remoto (opcional)', style: textStyles.fieldLabel),
            const SizedBox(height: 6),
            RemoteAccessPlatformPicker(
              value: _remotePlatform,
              enabled: !isSubmitting,
              onChanged: (value) => setState(() {
                _remotePlatform = value;
                if (value == null) _remoteCodeController.clear();
              }),
            ),
            if (_remotePlatform != null) ...[
              const SizedBox(height: 8),
              AppTextField(
                placeholder: RemoteAccess.hint(_remotePlatform),
                controller: _remoteCodeController,
                prefixIcon: Icon(
                  Icons.screen_share_outlined,
                  size: 18,
                  color: palette.textSecondary,
                ),
              ),
            ],
            const SizedBox(height: 6),
            Text(
              'Permite que o técnico acesse seu computador durante o atendimento. Nunca informe a senha da ferramenta.',
              style: textStyles.caption,
            ),
            const SizedBox(height: 20),
            TermsAcceptanceField(
              value: _agreeToTerms,
              enabled: !isSubmitting,
              onChanged: (value) => setState(() => _agreeToTerms = value),
            ),
            const SizedBox(height: 24),
            AppPrimaryButton(
              label: isSubmitting ? 'Criando…' : 'Criar conta',
              onPressed: isSubmitting ? null : _register,
            ),
            const SizedBox(height: 20),
            const Divider(),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('Já possui conta?', style: textStyles.footerLabel),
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

  Widget _buildTypeOption({
    required RegistrationUserType type,
    required String label,
    required IconData icon,
  }) {
    final palette = context.appPalette;
    final selected = _selectedType == type;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: isSubmitting ? null : () => _selectType(type),
        borderRadius: AppSpacing.borderRadiusControl,
        child: AnimatedContainer(
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 160),
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: selected ? palette.primarySoft : palette.surface,
            borderRadius: AppSpacing.borderRadiusControl,
            border: Border.all(
              color: selected ? palette.primary : palette.inputBorder,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 20,
                color: selected ? palette.brandTitle : palette.textSecondary,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: context.appTextStyles.fieldLabel.copyWith(
                    color: selected ? palette.textPrimary : palette.textLabel,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
