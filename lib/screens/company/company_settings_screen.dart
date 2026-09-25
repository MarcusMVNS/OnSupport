import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend_action.dart';
import '../../core/backend/backend_config.dart';
import '../../core/backend/onsupport_repository.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_text_styles.dart';
import '../../widgets/app_notification.dart';
import '../../widgets/app_top_bar.dart';
import '../../widgets/app_bottom_nav_bar.dart';
import '../users/user_management_screen.dart';
import '../profile/profile_screen.dart';
import '../tickets/tickets_screen.dart';

/// Tela de Configurações da Empresa (Super-Admin) do OnSupport.
class CompanySettingsScreen extends StatefulWidget {
  const CompanySettingsScreen({super.key});

  @override
  State<CompanySettingsScreen> createState() => _CompanySettingsScreenState();
}

class _CompanySettingsScreenState extends State<CompanySettingsScreen>
    with BackendAction<CompanySettingsScreen> {
  bool _copied = false;
  bool _loading = BackendConfig.isConfigured;
  String? _loadError;
  Map<String, dynamic>? _company;
  final int _currentNavIndex = 4; // Aba "Empresa" selecionada por padrão

  @override
  void initState() {
    super.initState();
    if (BackendConfig.isConfigured) {
      _loadCompany();
    } else {
      _loadError = 'Configure o Supabase para carregar a empresa.';
    }
  }

  Future<void> _loadCompany() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final company = await OnSupportRepository(Supabase.instance.client)
          .companyOverview();
      if (mounted) setState(() => _company = company);
    } catch (_) {
      if (mounted) {
        setState(() => _loadError = 'Não foi possível carregar a empresa.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _copyCompanyCode() {
    final code = _company?['codigo'] as String?;
    if (code == null) return;
    Clipboard.setData(ClipboardData(text: code));
    setState(() {
      _copied = true;
    });

    AppNotification.info(context, 'Código $code copiado.');

    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() {
          _copied = false;
        });
      }
    });
  }

  Future<void> _showEditCompanyDialog() async {
    if (_company == null) return;
    final nameController = TextEditingController(
      text: _company!['nome'] as String? ?? '',
    );
    final descriptionController = TextEditingController(
      text: _company!['descricao'] as String? ?? '',
    );
    final emailController = TextEditingController(
      text: _company!['email_corporativo'] as String? ?? '',
    );
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: const Text('Editar empresa'),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                maxLength: 120,
                decoration: const InputDecoration(labelText: 'Nome da empresa'),
              ),
              TextField(
                controller: descriptionController,
                maxLength: 500,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Descrição'),
              ),
              TextField(
                controller: emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'E-mail corporativo',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('CANCELAR'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (nameController.text.trim().length < 2 ||
                  !emailController.text.contains('@')) {
                showBackendMessage('Informe nome e e-mail válidos.');
                return;
              }
              await runBackendAction((repository) async {
                await repository.updateCompany(
                  name: nameController.text,
                  description: descriptionController.text,
                  corporateEmail: emailController.text,
                );
                if (!dialogContext.mounted) return;
                Navigator.pop(dialogContext);
                await _loadCompany();
                if (mounted) {
                  showBackendSuccess('Configurações da empresa atualizadas.');
                }
              });
            },
            child: const Text('SALVAR'),
          ),
        ],
      ),
    );
    nameController.dispose();
    descriptionController.dispose();
    emailController.dispose();
  }

  String get _creationDate {
    final value = _company?['criado_em'] as String?;
    final date = value == null ? null : DateTime.tryParse(value)?.toLocal();
    if (date == null) return '—';
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const AppTopBar(),
      bottomNavigationBar: AppBottomNavBar(
        showCompanyTab: true,
        showQueueTab: true,
        currentIndex: _currentNavIndex,
        onTap: (index) {
          if (index == _currentNavIndex) return;
          if (index == 0) {
            Navigator.popUntil(context, (route) => route.isFirst);
          } else if (index == 1 || index == 2) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => TicketsScreen(
                  isAdmin: true,
                  canAccessQueue: true,
                  queueMode: index == 2,
                ),
              ),
            );
          } else if (index == 3) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    const ProfileScreen(isAdmin: true, canAccessQueue: true),
              ),
            );
          }
        },
      ),
      body: Stack(
        children: [
          // Efeito de iluminação radial de fundo
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 350,
            child: IgnorePointer(
              child: Container(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0.0, -0.6),
                    radius: 1.0,
                    colors: [
                      AppColors.primaryButton.withValues(alpha: 0.08),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Conteúdo principal
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: 16.0,
                vertical: 20.0,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1000),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_loading) ...[
                        const LinearProgressIndicator(),
                        const SizedBox(height: 20),
                      ],
                      if (_loadError != null) ...[
                        Text(_loadError!, style: AppTextStyles.screenSubtitle),
                        TextButton(
                          onPressed: BackendConfig.isConfigured
                              ? _loadCompany
                              : null,
                          child: const Text('TENTAR NOVAMENTE'),
                        ),
                        const SizedBox(height: 12),
                      ],
                      // Cabeçalho da Página
                      _buildPageHeader(),
                      const SizedBox(height: 24),

                      // Layout em Bento Grid / Colunas
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final isDesktop = constraints.maxWidth >= 840;

                          if (isDesktop) {
                            return Column(
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      flex: 7,
                                      child: _buildIdentityCard(),
                                    ),
                                    const SizedBox(width: 20),
                                    Expanded(
                                      flex: 5,
                                      child: _buildQuickStatsCard(),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 20),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: _buildContactInfoCard()),
                                    const SizedBox(width: 20),
                                    Expanded(child: _buildSecurityAccessCard()),
                                  ],
                                ),
                              ],
                            );
                          }

                          // Layout Mobile (Pilha vertical de cards)
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildIdentityCard(),
                              const SizedBox(height: 16),
                              _buildQuickStatsCard(),
                              const SizedBox(height: 16),
                              _buildContactInfoCard(),
                              const SizedBox(height: 16),
                              _buildSecurityAccessCard(),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 32),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Cabeçalho da Página (Título, badge Super-Admin e botão Editar Perfil)
  Widget _buildPageHeader() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < 600;

        final infoColumn = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.business_rounded,
                  size: 16,
                  color: AppColors.brandTitle,
                ),
                const SizedBox(width: 6),
                Text('SUPER-ADMIN', style: AppTextStyles.sectionHeader),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Configurações da Empresa',
              style: AppTextStyles.screenTitle.copyWith(fontSize: 26),
            ),
            const SizedBox(height: 4),
            Text(
              'Gerencie os dados centrais e visualize as métricas da sua organização.',
              style: AppTextStyles.screenSubtitle,
            ),
          ],
        );

        final editButton = MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: _company == null ? null : _showEditCompanyDialog,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.primaryButton,
                borderRadius: BorderRadius.circular(999),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primaryButton.withValues(alpha: 0.3),
                    blurRadius: 15,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.edit_outlined, size: 16, color: Colors.white),
                  SizedBox(width: 8),
                  Text(
                    'Editar Empresa',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );

        if (isMobile) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [infoColumn, const SizedBox(height: 16), editButton],
          );
        }

        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: infoColumn),
            editButton,
          ],
        );
      },
    );
  }

  /// Card 1: Identidade da Empresa (Logo, Nome, Slogan e Código com botão de cópia)
  Widget _buildIdentityCard() {
    return Container(
      padding: const EdgeInsets.all(24.0),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Logo da Empresa
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: const Color(0xFF1B1E23),
                  borderRadius: BorderRadius.circular(16.0),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.1),
                    width: 1.0,
                  ),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF22262E), Color(0xFF131518)],
                  ),
                ),
                child: const Center(
                  child: Icon(
                    Icons.cloud_circle_rounded,
                    size: 40,
                    color: AppColors.brandTitle,
                  ),
                ),
              ),
              const SizedBox(width: 16),

              // Nome e Descrição
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _company?['nome'] as String? ?? 'Carregando empresa...',
                      style: AppTextStyles.screenTitle.copyWith(fontSize: 20),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      (_company?['descricao'] as String?)?.isNotEmpty == true
                          ? _company!['descricao'] as String
                          : 'Organização cadastrada no OnSupport',
                      style: AppTextStyles.screenSubtitle,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Bloco do Código da Empresa
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 14.0,
              vertical: 10.0,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFF0C0E11),
              borderRadius: BorderRadius.circular(8.0),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.08),
                width: 1.0,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Código da Empresa',
                      style: AppTextStyles.fieldLabel.copyWith(
                        fontSize: 11,
                        color: AppColors.textGray,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _company?['codigo'] as String? ?? '—',
                      style: AppTextStyles.brandLogo.copyWith(
                        fontSize: 15,
                        letterSpacing: 1.5,
                        color: AppColors.brandTitle,
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 16),
                Container(
                  width: 1,
                  height: 28,
                  color: Colors.white.withValues(alpha: 0.1),
                ),
                const SizedBox(width: 6),
                IconButton(
                  onPressed: _copyCompanyCode,
                  icon: Icon(
                    _copied
                        ? Icons.check_circle_rounded
                        : Icons.content_copy_rounded,
                    size: 18,
                    color: _copied
                        ? AppColors.primaryButton
                        : AppColors.textGray,
                  ),
                  tooltip: 'Copiar Código',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Card 2: Estatísticas da Rede (Métricas rápidas)
  Widget _buildQuickStatsCard() {
    return Container(
      padding: const EdgeInsets.all(24.0),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Estatísticas da Rede',
            style: AppTextStyles.screenTitle.copyWith(fontSize: 18),
          ),
          const SizedBox(height: 18),

          // Métrica 1: Usuários Vinculados
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Usuários Vinculados',
                    style: AppTextStyles.fieldLabel.copyWith(
                      fontSize: 12,
                      color: AppColors.textGray,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${_company?['total_usuarios'] ?? 0}',
                    style: AppTextStyles.screenTitle.copyWith(
                      fontSize: 24,
                      color: AppColors.brandTitle,
                    ),
                  ),
                ],
              ),
              const Icon(
                Icons.group_outlined,
                size: 22,
                color: AppColors.textGray,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Divider(color: Colors.white.withValues(alpha: 0.06), height: 1),
          const SizedBox(height: 14),

          // Métrica 2: Chamados Ativos (Global)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Chamados Ativos (Global)',
                    style: AppTextStyles.fieldLabel.copyWith(
                      fontSize: 12,
                      color: AppColors.textGray,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${_company?['chamados_ativos'] ?? 0}',
                    style: AppTextStyles.screenTitle.copyWith(
                      fontSize: 24,
                      color: AppColors.textWhite,
                    ),
                  ),
                ],
              ),
              const Icon(
                Icons.confirmation_number_outlined,
                size: 22,
                color: AppColors.textGray,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Divider(color: Colors.white.withValues(alpha: 0.06), height: 1),
          const SizedBox(height: 12),
          Text(
            'Métricas atualizadas diretamente da organização.',
            style: AppTextStyles.screenSubtitle.copyWith(fontSize: 12),
          ),
        ],
      ),
    );
  }

  /// Card 3: Informações de Contato (E-mail corporativo, Data de criação, Status)
  Widget _buildContactInfoCard() {
    return Container(
      padding: const EdgeInsets.all(24.0),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.info_outline_rounded,
                size: 18,
                color: AppColors.brandTitle,
              ),
              const SizedBox(width: 8),
              Text(
                'Informações de Contato',
                style: AppTextStyles.screenTitle.copyWith(fontSize: 18),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // E-mail de Contato Principal
          Text('E-mail de Contato Principal', style: AppTextStyles.fieldLabel),
          const SizedBox(height: 6),
          _buildReadonlyField(
            text: _company?['email_corporativo'] as String? ?? '—',
          ),
          const SizedBox(height: 14),

          // Data de Fundação / Cadastro
          Text('Data de Fundação / Cadastro', style: AppTextStyles.fieldLabel),
          const SizedBox(height: 6),
          _buildReadonlyField(
            text: _creationDate,
            icon: Icons.calendar_today_outlined,
          ),
          const SizedBox(height: 14),

          // Status da Conta
          Text('Status da Conta', style: AppTextStyles.fieldLabel),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 14.0,
              vertical: 12.0,
            ),
            decoration: BoxDecoration(
              color: AppColors.inputBackground,
              borderRadius: BorderRadius.circular(6.0),
              border: Border.all(color: AppColors.inputBorder, width: 1.0),
            ),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0xFFC3F400),
                    boxShadow: [
                      BoxShadow(
                        color: Color(0x99C3F400),
                        blurRadius: 10,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                const Text(
                  'ATIVA',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                    color: Color(0xFFC3F400),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Card 4: Segurança & Acesso (Gerenciamento de IPs e Permissões)
  Widget _buildSecurityAccessCard() {
    return Container(
      padding: const EdgeInsets.all(24.0),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.shield_outlined,
                size: 18,
                color: AppColors.brandTitle,
              ),
              const SizedBox(width: 8),
              Text(
                'Segurança & Acesso',
                style: AppTextStyles.screenTitle.copyWith(fontSize: 18),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Gerencie permissões, aprove novos membros e controle as políticas de acesso dos agentes da sua organização.',
            style: AppTextStyles.screenSubtitle.copyWith(height: 1.45),
          ),
          const SizedBox(height: 24),

          // Botão: Gestão de Usuários
          MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const UserManagementScreen(),
                  ),
                );
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16.0,
                  vertical: 14.0,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF1B1E23),
                  borderRadius: BorderRadius.circular(8.0),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                    width: 1.0,
                  ),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.manage_accounts_outlined,
                          size: 18,
                          color: AppColors.textGray,
                        ),
                        SizedBox(width: 10),
                        Text(
                          'Gestão de Usuários',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textWhite,
                          ),
                        ),
                      ],
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: AppColors.textGray,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Estilo padrão dos cards com borda e sombra
  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: AppColors.cardBackground,
      borderRadius: BorderRadius.circular(16.0),
      border: Border.all(color: AppColors.cardBorder, width: 1.0),
      boxShadow: const [
        BoxShadow(
          color: Color(0x66000000),
          blurRadius: 24,
          offset: Offset(0, 8),
        ),
      ],
    );
  }

  /// Campo estático somente leitura
  Widget _buildReadonlyField({required String text, IconData? icon}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 12.0),
      decoration: BoxDecoration(
        color: AppColors.inputBackground,
        borderRadius: BorderRadius.circular(6.0),
        border: Border.all(color: AppColors.inputBorder, width: 1.0),
      ),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: AppColors.textGray),
            const SizedBox(width: 8),
          ],
          Text(text, style: AppTextStyles.inputText.copyWith(fontSize: 14)),
        ],
      ),
    );
  }
}
