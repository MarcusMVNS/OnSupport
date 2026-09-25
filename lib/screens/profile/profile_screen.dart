import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend_action.dart';
import '../../core/backend/backend_config.dart';
import '../../core/backend/onsupport_repository.dart';

import 'package:google_fonts/google_fonts.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/constants/app_text_styles.dart';
import '../../widgets/app_bottom_nav_bar.dart';
import '../../widgets/app_text_field.dart';
import '../login/login_screen.dart';
import '../tickets/tickets_screen.dart';
import '../company/company_settings_screen.dart';

/// Tela de Perfil e Ajuste de Cadastro do Usuário do OnSupport.
class ProfileScreen extends StatefulWidget {
  final bool isAdmin;
  final bool canAccessQueue;

  const ProfileScreen({
    super.key,
    this.isAdmin = false,
    this.canAccessQueue = false,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with BackendAction<ProfileScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();

  bool _pushNotifications = true;
  bool _systemEmails = false;
  bool _isSaving = false;
  bool _isLoading = BackendConfig.isConfigured;
  String? _loadError;
  Map<String, dynamic>? _profile;
  late int _currentNavIndex;

  @override
  void initState() {
    super.initState();
    // 3 = Perfil no AppBottomNavBar
    _currentNavIndex = 3;
    if (BackendConfig.isConfigured) {
      _loadProfile();
    } else {
      _loadError = 'Configure o Supabase para carregar o perfil.';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final profile = await OnSupportRepository(Supabase.instance.client)
          .currentProfile();
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _nameController.text = profile['nome_completo'] as String? ?? '';
        _emailController.text =
            profile['email'] as String? ??
            Supabase.instance.client.auth.currentUser?.email ??
            '';
        _phoneController.text = profile['telefone'] as String? ?? '';
        _pushNotifications = profile['receber_push'] as bool? ?? true;
        _systemEmails = profile['receber_emails'] as bool? ?? false;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _loadError = 'Não foi possível carregar o perfil.');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleSave() async {
    if (_nameController.text.trim().length < 2) {
      showBackendMessage('Informe seu nome completo.');
      return;
    }
    setState(() => _isSaving = true);
    await runBackendAction((repository) async {
      final profile = await repository.updateProfile(
        fullName: _nameController.text,
        phone: _phoneController.text,
        pushNotifications: _pushNotifications,
        systemEmails: _systemEmails,
      );
      if (!mounted) return;
      setState(() => _profile = {...?_profile, ...profile});
      showBackendSuccess('Configurações do perfil atualizadas.');
    });
    if (mounted) setState(() => _isSaving = false);
  }

  void _showChangePasswordDialog() {
    final oldPasswordController = TextEditingController();
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    bool obscureOld = true;
    bool obscureNew = true;
    bool obscureConfirm = true;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return Dialog(
              backgroundColor: AppColors.cardBackground,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16.0),
                side: const BorderSide(color: AppColors.cardBorder),
              ),
              child: Container(
                width: 400,
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                Icons.lock_reset_rounded,
                                color: AppColors.primaryButton,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'Alterar Senha',
                              style: GoogleFonts.sora(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textWhite,
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.close_rounded,
                            color: AppColors.textGray,
                            size: 20,
                          ),
                          onPressed: () => Navigator.pop(dialogContext),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text('Senha Atual', style: AppTextStyles.fieldLabel),
                    const SizedBox(height: 6),
                    AppTextField(
                      controller: oldPasswordController,
                      obscureText: obscureOld,
                      placeholder: '••••••••',
                      suffixIcon: IconButton(
                        icon: Icon(
                          obscureOld
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 18,
                          color: AppColors.textGray,
                        ),
                        onPressed: () {
                          setDialogState(() => obscureOld = !obscureOld);
                        },
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text('Nova Senha', style: AppTextStyles.fieldLabel),
                    const SizedBox(height: 6),
                    AppTextField(
                      controller: newPasswordController,
                      obscureText: obscureNew,
                      placeholder: '••••••••',
                      suffixIcon: IconButton(
                        icon: Icon(
                          obscureNew
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 18,
                          color: AppColors.textGray,
                        ),
                        onPressed: () {
                          setDialogState(() => obscureNew = !obscureNew);
                        },
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Confirmar Nova Senha',
                      style: AppTextStyles.fieldLabel,
                    ),
                    const SizedBox(height: 6),
                    AppTextField(
                      controller: confirmPasswordController,
                      obscureText: obscureConfirm,
                      placeholder: '••••••••',
                      suffixIcon: IconButton(
                        icon: Icon(
                          obscureConfirm
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 18,
                          color: AppColors.textGray,
                        ),
                        onPressed: () {
                          setDialogState(
                            () => obscureConfirm = !obscureConfirm,
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: Text(
                            'Cancelar',
                            style: GoogleFonts.inter(
                              color: AppColors.textGray,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: () async {
                            final currentPassword = oldPasswordController.text;
                            final newPassword = newPasswordController.text;
                            if (newPassword.length < 8 ||
                                newPassword != confirmPasswordController.text) {
                              showBackendMessage(
                                'A nova senha deve ter 8 caracteres e coincidir com a confirmação.',
                              );
                              return;
                            }
                            await runBackendAction((repository) async {
                              await repository.changePassword(
                                currentPassword: currentPassword,
                                newPassword: newPassword,
                              );
                              if (!dialogContext.mounted) return;
                              Navigator.pop(dialogContext);
                              showBackendSuccess(
                                'Senha atualizada com sucesso.',
                              );
                            });
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryButton,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(6.0),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                          ),
                          child: Text(
                            'Atualizar Senha',
                            style: GoogleFonts.inter(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showLogoutConfirmation() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.0),
          side: const BorderSide(color: AppColors.cardBorder),
        ),
        title: Row(
          children: [
            const Icon(Icons.logout_rounded, color: AppColors.error, size: 22),
            const SizedBox(width: 10),
            Text(
              'Sair da Conta',
              style: GoogleFonts.sora(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.textWhite,
              ),
            ),
          ],
        ),
        content: Text(
          'Tem certeza de que deseja encerrar sua sessão no OnSupport?',
          style: GoogleFonts.inter(fontSize: 14, color: AppColors.textGray),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Cancelar',
              style: GoogleFonts.inter(
                color: AppColors.textGray,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              runBackendAction((repository) async {
                await repository.signOut();
                if (!mounted) return;
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (context) => const LoginScreen()),
                  (route) => false,
                );
              });
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0x33FFB4AB),
              foregroundColor: AppColors.error,
              elevation: 0,
              side: const BorderSide(color: Color(0x66FFB4AB)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(6.0),
              ),
            ),
            child: Text(
              'Sim, Sair',
              style: GoogleFonts.inter(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  String get _roleLabel => switch (_profile?['papel']) {
    'super_admin' => 'Super-admin',
    'tecnico' => 'Técnico de Suporte',
    _ => 'Requerente',
  };

  List<String> get _supportAreaNames {
    final relations = _profile?['tecnicos_areas'] as List<dynamic>? ?? const [];
    return relations
        .whereType<Map>()
        .map((relation) {
          final area = relation['areas_suporte'];
          if (area is Map && area['nome'] is String) {
            return area['nome'] as String;
          }
          return relation['area_codigo'];
        })
        .whereType<String>()
        .toList(growable: false);
  }

  String get _shortId {
    final id = _profile?['id'] as String?;
    return id == null ? '--------' : id.substring(0, 8).toUpperCase();
  }

  String get _initials {
    final name = _nameController.text.trim();
    if (name.isEmpty) return '?';
    return name
        .split(' ')
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 768;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: _buildTopAppBar(),
      bottomNavigationBar: AppBottomNavBar(
        currentIndex: _currentNavIndex,
        showCompanyTab: widget.isAdmin,
        showQueueTab: widget.canAccessQueue,
        onTap: (index) {
          if (index == _currentNavIndex) return;
          if (index == 0) {
            Navigator.popUntil(context, (route) => route.isFirst);
          } else if (index == 1) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => TicketsScreen(
                  isAdmin: widget.isAdmin,
                  canAccessQueue: widget.canAccessQueue,
                ),
              ),
            );
          } else if (index == 2 && widget.canAccessQueue) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => TicketsScreen(
                  isAdmin: widget.isAdmin,
                  canAccessQueue: true,
                  queueMode: true,
                ),
              ),
            );
          } else if (index == 4 && widget.isAdmin) {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const CompanySettingsScreen()),
            );
          }
        },
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: isDesktop
                ? AppSpacing.marginDesktop
                : AppSpacing.marginMobile,
            vertical: 24.0,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 860),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_isLoading) ...[
                    const LinearProgressIndicator(),
                    const SizedBox(height: 20),
                  ],
                  if (_loadError != null) ...[
                    Text(_loadError!, style: AppTextStyles.screenSubtitle),
                    TextButton(
                      onPressed: BackendConfig.isConfigured
                          ? _loadProfile
                          : null,
                      child: const Text('TENTAR NOVAMENTE'),
                    ),
                    const SizedBox(height: 12),
                  ],
                  // 1. Seção de Cabeçalho do Perfil (Avatar + Nome + Badges)
                  _buildProfileHeader(),
                  const SizedBox(height: 32),

                  // 2. Bento Grid Layout (Desktop: 2 colunas / Mobile: 1 coluna)
                  if (isDesktop)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Coluna Esquerda: Informações Pessoais
                        Expanded(flex: 7, child: _buildPersonalInfoCard()),
                        const SizedBox(width: 24),
                        // Coluna Direita: Segurança & Preferências
                        Expanded(
                          flex: 5,
                          child: Column(
                            children: [
                              _buildSecurityCard(),
                              const SizedBox(height: 24),
                              _buildPreferencesCard(),
                            ],
                          ),
                        ),
                      ],
                    )
                  else
                    Column(
                      children: [
                        _buildPersonalInfoCard(),
                        const SizedBox(height: 20),
                        _buildSecurityCard(),
                        const SizedBox(height: 20),
                        _buildPreferencesCard(),
                      ],
                    ),

                  const SizedBox(height: 36),

                  // 3. Botão Sair da Conta (Logout)
                  _buildLogoutButton(),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Barra superior da tela de Perfil
  PreferredSizeWidget _buildTopAppBar() {
    return AppBar(
      backgroundColor: AppColors.surface.withValues(alpha: 0.9),
      elevation: 0,
      centerTitle: false,
      title: Text(
        'Perfil',
        style: GoogleFonts.sora(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: AppColors.brandTitle,
          letterSpacing: -0.3,
        ),
      ),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1.0),
        child: Container(color: const Color(0x1AFFFFFF), height: 1.0),
      ),
    );
  }

  /// Cabeçalho do Perfil: Foto com Glow, Nome e Tags (Role + ID)
  Widget _buildProfileHeader() {
    return Column(
      children: [
        // Foto com borda neon e glow
        Container(
          width: 120,
          height: 120,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24.0),
            border: Border.all(color: AppColors.primaryButton, width: 2.0),
            boxShadow: const [
              BoxShadow(
                color: Color(0x4D0066FF),
                blurRadius: 24,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Container(
            alignment: Alignment.center,
            color: AppColors.surfaceContainer,
            child: Text(
              _initials,
              style: GoogleFonts.sora(
                fontSize: 36,
                fontWeight: FontWeight.w700,
                color: AppColors.brandTitle,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Nome do Usuário
        Text(
          _nameController.text.isEmpty
              ? 'Carregando perfil...'
              : _nameController.text,
          style: GoogleFonts.sora(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: AppColors.textWhite,
          ),
        ),
        const SizedBox(height: 10),

        // Badges: Papel e ID
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 8,
          children: [
            // Badge de Role (com glow verde/lima fluorescente)
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 12.0,
                vertical: 5.0,
              ),
              decoration: BoxDecoration(
                color: const Color(0x26C3F400),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0x66C3F400), width: 1.0),
                boxShadow: const [
                  BoxShadow(color: Color(0x26C3F400), blurRadius: 8),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.shield_outlined,
                    size: 14,
                    color: Color(0xFFC3F400),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _roleLabel,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFFC3F400),
                    ),
                  ),
                ],
              ),
            ),
            if (_profile?['papel'] == 'tecnico')
              ..._supportAreaNames.map(
                (area) => Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12.0,
                    vertical: 5.0,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0x2674D7FF),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: const Color(0x6674D7FF),
                      width: 1.0,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.category_outlined,
                        size: 14,
                        color: Color(0xFF74D7FF),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        area,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF74D7FF),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // Badge de ID
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 12.0,
                vertical: 5.0,
              ),
              decoration: BoxDecoration(
                color: AppColors.surfaceContainer,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.cardBorder, width: 1.0),
              ),
              child: Text(
                'ID: $_shortId',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textLabel,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Card 1: Informações Pessoais
  Widget _buildPersonalInfoCard() {
    return Container(
      padding: const EdgeInsets.all(22.0),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(color: AppColors.cardBorder, width: 1.0),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 16,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Cabeçalho da Seção
          Row(
            children: [
              const Icon(
                Icons.person_outline_rounded,
                color: AppColors.primaryButton,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                'Informações Pessoais',
                style: GoogleFonts.sora(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textWhite,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Divider(color: Color(0x1AFFFFFF), height: 1),
          const SizedBox(height: 20),

          // Campo 1: Nome Completo
          Text(
            'NOME COMPLETO',
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.brandTitle,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 6),
          AppTextField(
            controller: _nameController,
            placeholder: 'Seu nome completo',
            prefixIcon: const Icon(
              Icons.badge_outlined,
              size: 18,
              color: AppColors.textGray,
            ),
          ),
          const SizedBox(height: 18),

          // Campo 2: E-mail Corporativo
          Text(
            'E-MAIL CORPORATIVO',
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.brandTitle,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 6),
          AppTextField(
            controller: _emailController,
            readOnly: true,
            keyboardType: TextInputType.emailAddress,
            placeholder: 'usuario@empresa.com',
            prefixIcon: const Icon(
              Icons.mail_outline_rounded,
              size: 18,
              color: AppColors.textGray,
            ),
          ),
          const SizedBox(height: 18),

          // Campo 3: Telefone (Suporte)
          Text(
            'TELEFONE (SUPORTE)',
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.brandTitle,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 6),
          AppTextField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            placeholder: '+55 (11) 98765-4321',
            prefixIcon: const Icon(
              Icons.phone_outlined,
              size: 18,
              color: AppColors.textGray,
            ),
          ),
          const SizedBox(height: 24),

          // Botão Salvar Alterações
          Align(
            alignment: Alignment.centerRight,
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _handleSave,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryButton,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24.0,
                    vertical: 14.0,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8.0),
                  ),
                  elevation: 4,
                  shadowColor: const Color(0x660066FF),
                ),
                child: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        'Salvar Perfil e Preferências',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Card 2: Segurança (Alterar Senha)
  Widget _buildSecurityCard() {
    return Container(
      padding: const EdgeInsets.all(22.0),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(color: AppColors.cardBorder, width: 1.0),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 16,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.security_rounded,
                color: AppColors.primaryButton,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                'Segurança',
                style: GoogleFonts.sora(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textWhite,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Divider(color: Color(0x1AFFFFFF), height: 1),
          const SizedBox(height: 16),

          // Botão/Card de Alterar Senha
          InkWell(
            onTap: _showChangePasswordDialog,
            borderRadius: BorderRadius.circular(10.0),
            child: Container(
              padding: const EdgeInsets.all(14.0),
              decoration: BoxDecoration(
                color: AppColors.surfaceContainer,
                borderRadius: BorderRadius.circular(10.0),
                border: Border.all(color: AppColors.inputBorder, width: 1.0),
              ),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Icon(
                      Icons.key_rounded,
                      size: 18,
                      color: AppColors.brandTitle,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Alterar Senha',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textWhite,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Use sua senha atual para definir uma nova',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: AppColors.textGray,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textGray,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Card 3: Preferências (Notificações Push e E-mails)
  Widget _buildPreferencesCard() {
    return Container(
      padding: const EdgeInsets.all(22.0),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(color: AppColors.cardBorder, width: 1.0),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 16,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.tune_rounded,
                color: AppColors.primaryButton,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                'Preferências',
                style: GoogleFonts.sora(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textWhite,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Divider(color: Color(0x1AFFFFFF), height: 1),
          const SizedBox(height: 12),

          // Alternador: Notificações Push
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Notificações Push',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textWhite,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Alertas de tickets urgentes',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: AppColors.textGray,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: _pushNotifications,
                activeThumbColor: Colors.white,
                activeTrackColor: AppColors.primaryButton,
                inactiveThumbColor: AppColors.textGray,
                inactiveTrackColor: AppColors.surfaceContainer,
                trackOutlineColor: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.selected)
                      ? AppColors.primaryButton
                      : AppColors.inputBorder,
                ),
                onChanged: (val) {
                  setState(() => _pushNotifications = val);
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(color: Color(0x14FFFFFF), height: 1),
          const SizedBox(height: 12),

          // Alternador: E-mails do Sistema
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'E-mails do Sistema',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textWhite,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Resumo diário de chamados',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: AppColors.textGray,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: _systemEmails,
                activeThumbColor: Colors.white,
                activeTrackColor: AppColors.primaryButton,
                inactiveThumbColor: AppColors.textGray,
                inactiveTrackColor: AppColors.surfaceContainer,
                trackOutlineColor: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.selected)
                      ? AppColors.primaryButton
                      : AppColors.inputBorder,
                ),
                onChanged: (val) {
                  setState(() => _systemEmails = val);
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Botão de Logout: Sair da Conta
  Widget _buildLogoutButton() {
    return Center(
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: InkWell(
          onTap: _showLogoutConfirmation,
          borderRadius: BorderRadius.circular(12.0),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 28.0,
              vertical: 14.0,
            ),
            decoration: BoxDecoration(
              color: const Color(0x1AFFB4AB),
              borderRadius: BorderRadius.circular(12.0),
              border: Border.all(color: const Color(0x4DFFB4AB), width: 1.0),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.logout_rounded,
                  color: AppColors.error,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Text(
                  'Sair da Conta',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.error,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
