import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/backend/backend_action.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/theme/app_palette.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_text_field.dart';

/// Recuperação de senha em duas etapas, sem depender de deep link:
/// 1. o usuário informa o e-mail e recebe um código de verificação;
/// 2. informa o código e a nova senha, e volta ao login.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, this.initialEmail});

  final String? initialEmail;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen>
    with BackendAction<ForgotPasswordScreen> {
  static const int _resendCooldownSeconds = 60;

  late final TextEditingController _emailController = TextEditingController(
    text: widget.initialEmail?.trim() ?? '',
  );
  final TextEditingController _codeController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();

  bool _codeSent = false;
  bool _obscurePassword = true;
  int _resendIn = 0;
  Timer? _resendTimer;

  static final RegExp _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

  Future<void> _sendCode() async {
    final email = _emailController.text.trim();
    if (!_emailPattern.hasMatch(email)) {
      showBackendMessage('Informe um e-mail válido.');
      return;
    }
    await runBackendAction((repository) async {
      await repository.requestPasswordReset(email);
      if (!mounted) return;
      setState(() => _codeSent = true);
      _startCooldown();
      showBackendSuccess(
        'Se o e-mail estiver cadastrado, você receberá um código de verificação.',
      );
    });
  }

  Future<void> _resetPassword() async {
    final code = _codeController.text.replaceAll(RegExp(r'\s'), '');
    final password = _passwordController.text;
    if (!RegExp(r'^[0-9]{6,10}$').hasMatch(code)) {
      showBackendMessage('Informe o código numérico recebido por e-mail.');
      return;
    }
    if (password.length < 8) {
      showBackendMessage('A nova senha deve ter pelo menos 8 caracteres.');
      return;
    }
    if (password != _confirmController.text) {
      showBackendMessage('A confirmação não corresponde à nova senha.');
      return;
    }
    await runBackendAction((repository) async {
      await repository.completePasswordReset(
        email: _emailController.text,
        code: code,
        newPassword: password,
      );
      if (!mounted) return;
      showBackendSuccess(
        'Senha redefinida. Entre com o código da empresa e a nova senha.',
      );
      Navigator.pop(context);
    });
  }

  void _startCooldown() {
    _resendTimer?.cancel();
    setState(() => _resendIn = _resendCooldownSeconds);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _resendIn <= 1) {
        timer.cancel();
        if (mounted) setState(() => _resendIn = 0);
        return;
      }
      setState(() => _resendIn--);
    });
  }

  void _changeEmail() {
    _resendTimer?.cancel();
    setState(() {
      _codeSent = false;
      _resendIn = 0;
      _codeController.clear();
    });
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _emailController.dispose();
    _codeController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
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
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
            child: Container(
              width: double.infinity,
              constraints: const BoxConstraints(maxWidth: 400),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              decoration: BoxDecoration(
                color: palette.cardBackground,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: palette.cardBorder),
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
                  Text(
                    'OnSupport',
                    style: textStyles.brandLogo,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Recuperar Senha',
                    style: textStyles.screenTitle,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _codeSent
                        ? 'Digite o código enviado para ${_emailController.text.trim()} e escolha uma nova senha.'
                        : 'Informe o e-mail da sua conta para receber um código de verificação.',
                    style: textStyles.screenSubtitle,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 28),
                  if (!_codeSent)
                    ..._buildEmailStep(context)
                  else
                    ..._buildResetStep(context),
                  const SizedBox(height: 24),
                  Center(
                    child: TextButton(
                      onPressed: isSubmitting
                          ? null
                          : () => Navigator.pop(context),
                      child: Text(
                        'Voltar ao login',
                        style: textStyles.linkText,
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

  Widget _label(BuildContext context, IconData icon, String text) {
    final palette = context.appPalette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Icon(icon, size: 16, color: palette.textLabel),
          const SizedBox(width: 6),
          Text(text, style: context.appTextStyles.fieldLabel),
        ],
      ),
    );
  }

  List<Widget> _buildEmailStep(BuildContext context) => [
    _label(context, Icons.mail_outline, 'E-mail'),
    AppTextField(
      placeholder: 'usuario@empresa.com',
      controller: _emailController,
      keyboardType: TextInputType.emailAddress,
    ),
    const SizedBox(height: 20),
    AppPrimaryButton(
      label: isSubmitting ? 'ENVIANDO...' : 'ENVIAR CÓDIGO',
      icon: Icons.send_rounded,
      onPressed: isSubmitting ? null : _sendCode,
    ),
  ];

  List<Widget> _buildResetStep(BuildContext context) {
    final palette = context.appPalette;
    final textStyles = context.appTextStyles;
    return [
      _label(context, Icons.pin_outlined, 'Código de verificação'),
      AppTextField(
        placeholder: 'Código recebido por e-mail',
        controller: _codeController,
        keyboardType: TextInputType.number,
      ),
      const SizedBox(height: 16),
      _label(context, Icons.lock_outline, 'Nova senha'),
      AppTextField(
        placeholder: 'Mínimo de 8 caracteres',
        controller: _passwordController,
        obscureText: _obscurePassword,
        suffixIcon: IconButton(
          tooltip: _obscurePassword ? 'Mostrar senha' : 'Ocultar senha',
          icon: Icon(
            _obscurePassword
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
            size: 20,
            color: palette.textSecondary,
          ),
          onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
        ),
      ),
      const SizedBox(height: 16),
      _label(context, Icons.lock_reset_outlined, 'Confirmar nova senha'),
      AppTextField(
        placeholder: 'Repita a nova senha',
        controller: _confirmController,
        obscureText: _obscurePassword,
      ),
      const SizedBox(height: 20),
      AppPrimaryButton(
        label: isSubmitting ? 'SALVANDO...' : 'REDEFINIR SENHA',
        icon: Icons.check_rounded,
        onPressed: isSubmitting ? null : _resetPassword,
      ),
      const SizedBox(height: 12),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          TextButton(
            onPressed: isSubmitting ? null : _changeEmail,
            child: Text('Trocar e-mail', style: textStyles.linkText),
          ),
          TextButton(
            onPressed: isSubmitting || _resendIn > 0 ? null : _sendCode,
            child: Text(
              _resendIn > 0 ? 'Reenviar em ${_resendIn}s' : 'Reenviar código',
              style: textStyles.linkText.copyWith(
                color: _resendIn > 0 ? palette.textSecondary : null,
              ),
            ),
          ),
        ],
      ),
    ];
  }
}
