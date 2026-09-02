import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_text_styles.dart';
import '../../widgets/app_top_bar.dart';
import '../../widgets/app_bottom_nav_bar.dart';
import '../users/user_management_screen.dart';

/// Tela de Configurações da Empresa (Super-Admin) do OnSupport.
class CompanySettingsScreen extends StatefulWidget {
  const CompanySettingsScreen({super.key});

  @override
  State<CompanySettingsScreen> createState() => _CompanySettingsScreenState();
}

class _CompanySettingsScreenState extends State<CompanySettingsScreen> {
  bool _copied = false;
  int _currentNavIndex = 4; // Aba "Empresa" selecionada por padrão

  void _copyCompanyCode() {
    Clipboard.setData(const ClipboardData(text: 'ORG-8842-X'));
    setState(() {
      _copied = true;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: AppColors.primaryButton, size: 20),
            SizedBox(width: 8),
            Text('Código ORG-8842-X copiado para a área de transferência!'),
          ],
        ),
        backgroundColor: AppColors.cardBackground,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8.0),
          side: const BorderSide(color: AppColors.cardBorder),
        ),
      ),
    );

    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() {
          _copied = false;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const AppTopBar(),
      bottomNavigationBar: AppBottomNavBar(
        showCompanyTab: true,
        currentIndex: _currentNavIndex,
        onTap: (index) {
          setState(() {
            _currentNavIndex = index;
          });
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
                Text(
                  'SUPER-ADMIN',
                  style: AppTextStyles.sectionHeader,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Configurações da Empresa',
              style: AppTextStyles.screenTitle.copyWith(
                fontSize: 26,
              ),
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
            onTap: () {},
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
                    'Editar Perfil',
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
            children: [
              infoColumn,
              const SizedBox(height: 16),
              editButton,
            ],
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
                    colors: [
                      Color(0xFF22262E),
                      Color(0xFF131518),
                    ],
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
                      'Nova Corp Technologies',
                      style: AppTextStyles.screenTitle.copyWith(
                        fontSize: 20,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Plataforma Global de Soluções Cloud',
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
            padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 10.0),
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
                      'ORG-8842-X',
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
                    '1,204',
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
                    '342',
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

          // Link de ação
          GestureDetector(
            onTap: () {},
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Ver relatório completo',
                  style: AppTextStyles.linkText.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Icon(
                  Icons.arrow_forward_rounded,
                  size: 16,
                  color: AppColors.linkColor,
                ),
              ],
            ),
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
          _buildReadonlyField(text: 'admin@novacorp.com'),
          const SizedBox(height: 14),

          // Data de Fundação / Cadastro
          Text('Data de Fundação / Cadastro', style: AppTextStyles.fieldLabel),
          const SizedBox(height: 6),
          _buildReadonlyField(
            text: '15 de Outubro, 2023',
            icon: Icons.calendar_today_outlined,
          ),
          const SizedBox(height: 14),

          // Status da Conta
          Text('Status da Conta', style: AppTextStyles.fieldLabel),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 12.0),
            decoration: BoxDecoration(
              color: AppColors.inputBackground,
              borderRadius: BorderRadius.circular(6.0),
              border: Border.all(
                color: AppColors.inputBorder,
                width: 1.0,
              ),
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
                  'ATIVA & VERIFICADA',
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
            style: AppTextStyles.screenSubtitle.copyWith(
              height: 1.45,
            ),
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
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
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
      border: Border.all(
        color: AppColors.cardBorder,
        width: 1.0,
      ),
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
        border: Border.all(
          color: AppColors.inputBorder,
          width: 1.0,
        ),
      ),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: AppColors.textGray),
            const SizedBox(width: 8),
          ],
          Text(
            text,
            style: AppTextStyles.inputText.copyWith(fontSize: 14),
          ),
        ],
      ),
    );
  }
}
