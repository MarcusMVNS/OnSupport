import 'package:flutter/material.dart';

import '../../core/backend/backend_action.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/legal/terms_of_use.dart';
import '../../core/models/remote_access.dart';
import '../../core/theme/app_palette.dart';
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
              decoration: BoxDecoration(
                color: context.appPalette.cardBackground,
                borderRadius: BorderRadius.circular(16.0),
                border: Border.all(
                  color: context.appPalette.cardBorder,
                  width: 1.0,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x80000000),
                    blurRadius: 30,
                    offset: Offset(0, 10),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16.0),
                child: Stack(
                  children: [
                    // Linha de realce de gradiente sutil no topo do card
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: 1,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.transparent,
                              context.appPalette.brandTitle.withValues(
                                alpha: 0.4,
                              ),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Conteúdo do formulário
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24.0,
                        vertical: 28.0,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Ícone de suporte superior
                          Center(
                            child: Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: context.appPalette.surfaceContainer,
                                border: Border.all(
                                  color: context.appPalette.cardBorder,
                                  width: 1,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: context.appPalette.primary
                                        .withValues(alpha: 0.25),
                                    blurRadius: 15,
                                    spreadRadius: 0,
                                  ),
                                ],
                              ),
                              child: Icon(
                                Icons.support_agent_rounded,
                                color: context.appPalette.brandTitle,
                                size: 24,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Título OnSupport
                          Text(
                            'OnSupport',
                            style: context.appTextStyles.brandLogo.copyWith(
                              color: context.appPalette.textPrimary,
                              fontSize: 30,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 4),

                          // Subtítulo
                          Text(
                            'Registro de Acesso ao Centro de Comando',
                            style: context.appTextStyles.screenSubtitle,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 24),

                          Text(
                            'Tipo de usuário',
                            style: context.appTextStyles.fieldLabel,
                          ),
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
                            style: context.appTextStyles.screenSubtitle
                                .copyWith(fontSize: 11),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 20),

                          // Campo: Nome Completo
                          Text(
                            'Nome Completo',
                            style: context.appTextStyles.fieldLabel,
                          ),
                          const SizedBox(height: 6),
                          AppTextField(
                            placeholder: 'Jane Doe',
                            controller: _fullNameController,
                            prefixIcon: Icon(
                              Icons.person_outline_rounded,
                              size: 18,
                              color: context.appPalette.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Campo: Endereço de E-mail
                          Text(
                            'Endereço de E-mail',
                            style: context.appTextStyles.fieldLabel,
                          ),
                          const SizedBox(height: 6),
                          AppTextField(
                            placeholder: 'agent@company.com',
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            prefixIcon: Icon(
                              Icons.mail_outline_rounded,
                              size: 18,
                              color: context.appPalette.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Campo: Senha
                          Text(
                            'Senha',
                            style: context.appTextStyles.fieldLabel,
                          ),
                          const SizedBox(height: 6),
                          AppTextField(
                            placeholder: '••••••••',
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            prefixIcon: Icon(
                              Icons.lock_outline_rounded,
                              size: 18,
                              color: context.appPalette.textSecondary,
                            ),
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

                          // Campo: Acesso remoto (opcional)
                          Text(
                            'Acesso Remoto (opcional)',
                            style: context.appTextStyles.fieldLabel,
                          ),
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
                                color: context.appPalette.textSecondary,
                              ),
                            ),
                          ],
                          const SizedBox(height: 6),
                          Text(
                            'Permite que o técnico acesse seu computador durante o atendimento. Nunca informe a senha da ferramenta.',
                            style: context.appTextStyles.footerLabel.copyWith(
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Campo: Código da Empresa
                          Text(
                            'Código da Empresa',
                            style: context.appTextStyles.fieldLabel,
                          ),
                          const SizedBox(height: 6),
                          AppTextField(
                            placeholder: 'ORG-XXXX',
                            controller: _companyCodeController,
                            textCapitalization: TextCapitalization.characters,
                            prefixIcon: Icon(
                              Icons.business_outlined,
                              size: 18,
                              color: context.appPalette.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Aceite dos Termos de Uso
                          TermsAcceptanceField(
                            value: _agreeToTerms,
                            enabled: !isSubmitting,
                            onChanged: (value) =>
                                setState(() => _agreeToTerms = value),
                          ),
                          const SizedBox(height: 24),

                          // Botão: CRIAR CONTA
                          AppPrimaryButton(
                            label: isSubmitting ? 'CRIANDO...' : 'CRIAR CONTA',
                            onPressed: isSubmitting ? null : _register,
                          ),
                          const SizedBox(height: 24),

                          // Rodapé: Voltar ao Login
                          Container(
                            padding: const EdgeInsets.only(top: 16.0),
                            decoration: BoxDecoration(
                              border: Border(
                                top: BorderSide(
                                  color: context.appPalette.cardBorder,
                                  width: 1.0,
                                ),
                              ),
                            ),
                            child: Center(
                              child: GestureDetector(
                                onTap: () {
                                  if (Navigator.canPop(context)) {
                                    Navigator.pop(context);
                                  }
                                },
                                child: Text.rich(
                                  TextSpan(
                                    text: 'Já possui conta? ',
                                    style: context.appTextStyles.footerLabel,
                                    children: [
                                      TextSpan(
                                        text: 'Voltar ao Login',
                                        style: context.appTextStyles.footerLabel
                                            .copyWith(
                                              color:
                                                  context.appPalette.brandTitle,
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                    ],
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTypeOption({
    required RegistrationUserType type,
    required String label,
    required IconData icon,
  }) {
    final selected = _selectedType == type;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: isSubmitting ? null : () => _selectType(type),
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 76,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? context.appPalette.primary.withValues(alpha: 0.18)
                : context.appPalette.surfaceContainer,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected
                  ? context.appPalette.primary
                  : context.appPalette.inputBorder,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 23,
                color: selected
                    ? context.appPalette.brandTitle
                    : context.appPalette.textSecondary,
              ),
              const SizedBox(height: 6),
              FittedBox(
                child: Text(
                  label,
                  style: context.appTextStyles.fieldLabel.copyWith(
                    color: selected
                        ? context.appPalette.textPrimary
                        : context.appPalette.textSecondary,
                    fontSize: 11,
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
