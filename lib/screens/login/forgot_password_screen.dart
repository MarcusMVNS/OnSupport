import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/backend/backend_action.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/theme/app_palette.dart';
import '../../widgets/app_auth_layout.dart';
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
    final textStyles = context.appTextStyles;
    return AppAuthLayout(
      leading: TextButton.icon(
        onPressed: isSubmitting ? null : () => Navigator.pop(context),
        icon: const Icon(Icons.arrow_back_rounded),
        label: const Text('Voltar ao login'),
      ),
      child: AutofillGroup(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text('Recuperar Senha', style: textStyles.screenTitle),
            ),
            const SizedBox(height: 6),
            Text(
              _codeSent
                  ? 'Digite o código enviado para ${_emailController.text.trim()} e escolha uma nova senha.'
                  : 'Informe o e-mail da sua conta para receber um código de verificação.',
              style: textStyles.screenSubtitle,
            ),
            const SizedBox(height: 28),
            if (!_codeSent)
              ..._buildEmailStep(context)
            else
              ..._buildResetStep(context),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildEmailStep(BuildContext context) => [
    AppTextField(
      label: 'E-mail',
      labelIcon: Icons.mail_outline,
      placeholder: 'usuario@empresa.com',
      controller: _emailController,
      keyboardType: TextInputType.emailAddress,
      autofillHints: const [AutofillHints.email],
    ),
    const SizedBox(height: 20),
    AppPrimaryButton(
      label: isSubmitting ? 'Enviando…' : 'Enviar código',
      onPressed: isSubmitting ? null : _sendCode,
    ),
  ];

  List<Widget> _buildResetStep(BuildContext context) {
    final palette = context.appPalette;
    return [
      AppTextField(
        label: 'Código de verificação',
        labelIcon: Icons.pin_outlined,
        placeholder: 'Código recebido por e-mail',
        controller: _codeController,
        keyboardType: TextInputType.number,
        autofillHints: const [AutofillHints.oneTimeCode],
      ),
      const SizedBox(height: 16),
      AppTextField(
        label: 'Nova senha',
        labelIcon: Icons.lock_outline,
        placeholder: 'Mínimo de 8 caracteres',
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
          onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
        ),
      ),
      const SizedBox(height: 16),
      AppTextField(
        label: 'Confirmar nova senha',
        labelIcon: Icons.lock_reset_outlined,
        placeholder: 'Repita a nova senha',
        controller: _confirmController,
        obscureText: _obscurePassword,
        autofillHints: const [AutofillHints.newPassword],
      ),
      const SizedBox(height: 20),
      AppPrimaryButton(
        label: isSubmitting ? 'Salvando…' : 'Redefinir senha',
        onPressed: isSubmitting ? null : _resetPassword,
      ),
      const SizedBox(height: 12),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          TextButton(
            onPressed: isSubmitting ? null : _changeEmail,
            child: const Text('Trocar e-mail'),
          ),
          TextButton(
            onPressed: isSubmitting || _resendIn > 0 ? null : _sendCode,
            child: Text(
              _resendIn > 0 ? 'Reenviar em ${_resendIn}s' : 'Reenviar código',
            ),
          ),
        ],
      ),
    ];
  }
}
