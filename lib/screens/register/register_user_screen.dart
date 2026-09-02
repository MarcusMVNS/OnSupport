import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_text_styles.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/app_button.dart';
import '../pending_access/pending_access_screen.dart';

/// Tela de Cadastro de Usuário (Criar conta do usuário) do OnSupport.
class RegisterUserScreen extends StatefulWidget {
  const RegisterUserScreen({super.key});

  @override
  State<RegisterUserScreen> createState() => _RegisterUserScreenState();
}

class _RegisterUserScreenState extends State<RegisterUserScreen> {
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _companyCodeController = TextEditingController();

  bool _obscurePassword = true;

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _companyCodeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 24.0),
            child: Container(
              width: double.infinity,
              constraints: const BoxConstraints(maxWidth: 420),
              decoration: BoxDecoration(
                color: AppColors.cardBackground,
                borderRadius: BorderRadius.circular(16.0),
                border: Border.all(
                  color: AppColors.cardBorder,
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
                              AppColors.brandTitle.withValues(alpha: 0.4),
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
                                color: const Color(0xFF1E2023),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.1),
                                  width: 1,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.primaryButton.withValues(alpha: 0.25),
                                    blurRadius: 15,
                                    spreadRadius: 0,
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.support_agent_rounded,
                                color: AppColors.brandTitle,
                                size: 24,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Título OnSupport
                          Text(
                            'OnSupport',
                            style: AppTextStyles.brandLogo.copyWith(
                              color: AppColors.textWhite,
                              fontSize: 30,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 4),

                          // Subtítulo
                          Text(
                            'Registro de Acesso ao Centro de Comando',
                            style: AppTextStyles.screenSubtitle,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 24),

                          // Campo: Nome Completo
                          Text(
                            'Nome Completo',
                            style: AppTextStyles.fieldLabel,
                          ),
                          const SizedBox(height: 6),
                          AppTextField(
                            placeholder: 'Jane Doe',
                            controller: _fullNameController,
                            prefixIcon: const Icon(
                              Icons.person_outline_rounded,
                              size: 18,
                              color: AppColors.textGray,
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Campo: Endereço de E-mail
                          Text(
                            'Endereço de E-mail',
                            style: AppTextStyles.fieldLabel,
                          ),
                          const SizedBox(height: 6),
                          AppTextField(
                            placeholder: 'agent@company.com',
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            prefixIcon: const Icon(
                              Icons.mail_outline_rounded,
                              size: 18,
                              color: AppColors.textGray,
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Campo: Senha
                          Text(
                            'Senha',
                            style: AppTextStyles.fieldLabel,
                          ),
                          const SizedBox(height: 6),
                          AppTextField(
                            placeholder: '••••••••',
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            prefixIcon: const Icon(
                              Icons.lock_outline_rounded,
                              size: 18,
                              color: AppColors.textGray,
                            ),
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

                          // Campo: Código da Empresa
                          Text(
                            'Código da Empresa',
                            style: AppTextStyles.fieldLabel,
                          ),
                          const SizedBox(height: 6),
                          AppTextField(
                            placeholder: 'ORG-XXXX',
                            controller: _companyCodeController,
                            textCapitalization: TextCapitalization.characters,
                            prefixIcon: const Icon(
                              Icons.business_outlined,
                              size: 18,
                              color: AppColors.textGray,
                            ),
                          ),
                          const SizedBox(height: 24),

                          // Botão: CRIAR CONTA
                          AppPrimaryButton(
                            label: 'CRIAR CONTA',
                            onPressed: () {
                              Navigator.pushReplacement(
                                context,
                                MaterialPageRoute(
                                  builder: (context) =>
                                      const PendingAccessScreen(),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 24),

                          // Rodapé: Voltar ao Login
                          Container(
                            padding: const EdgeInsets.only(top: 16.0),
                            decoration: BoxDecoration(
                              border: Border(
                                top: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.08),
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
}
