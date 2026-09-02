import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/constants/app_text_styles.dart';
import '../../widgets/app_bottom_nav_bar.dart';
import '../profile/profile_screen.dart';
import '../company/company_settings_screen.dart';
import '../tickets/tickets_screen.dart';
import '../tickets/ai_chat_ticket_screen.dart';

/// Tipo de papel do usuário no sistema.
enum UserRole {
  requester,
  technician,
  admin,
}

/// Tela de Dashboard Principal do OnSupport.
class DashboardScreen extends StatefulWidget {
  final UserRole userRole;
  final String userName;

  const DashboardScreen({
    super.key,
    this.userRole = UserRole.requester,
    this.userName = 'Carlos',
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _currentNavIndex = 0;

  void _handleNavTap(int index) {
    if (index == _currentNavIndex) return;

    if (index == 1) {
      // Navegar para a tela de Chamados/Tickets
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => TicketsScreen(
            isAdmin: widget.userRole == UserRole.admin,
          ),
        ),
      ).then((_) {
        if (mounted) {
          setState(() {
            _currentNavIndex = 0;
          });
        }
      });
    } else if (index == 3) {
      // Navegar para a tela de Perfil
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ProfileScreen(
            isAdmin: widget.userRole == UserRole.admin,
          ),
        ),
      ).then((_) {
        if (mounted) {
          setState(() {
            _currentNavIndex = 0;
          });
        }
      });
    } else if (index == 4 && widget.userRole == UserRole.admin) {
      // Navegar para Configurações da Empresa (Admin)
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const CompanySettingsScreen(),
        ),
      ).then((_) {
        if (mounted) {
          setState(() {
            _currentNavIndex = 0;
          });
        }
      });
    } else {
      setState(() {
        _currentNavIndex = index;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 768;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: _buildTopAppBar(),
      bottomNavigationBar: AppBottomNavBar(
        currentIndex: _currentNavIndex,
        showCompanyTab: widget.userRole == UserRole.admin,
        onTap: _handleNavTap,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: isDesktop
                ? AppSpacing.marginDesktop
                : AppSpacing.marginMobile,
            vertical: 20.0,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 860),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Saudação / Seção de Boas-Vindas
                  _buildWelcomeSection(),
                  const SizedBox(height: 20),

                  // 2. Card de Ação Rápida Hero ("Abrir Novo Chamado")
                  _buildHeroActionCard(),
                  const SizedBox(height: 20),

                  // 3. Grid de Resumo de Chamados (Bento Grid)
                  _buildSummaryGrid(isDesktop),
                  const SizedBox(height: 24),

                  // 4. Lista de Atividade Recente
                  _buildRecentActivitySection(),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// TopAppBar com logotipo e avatar de acesso rápido
  PreferredSizeWidget _buildTopAppBar() {
    return AppBar(
      backgroundColor: AppColors.surface.withValues(alpha: 0.85),
      elevation: 0,
      centerTitle: false,
      title: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.2),
                width: 1.0,
              ),
              gradient: const RadialGradient(
                colors: [
                  Color(0xFF0066FF),
                  Color(0xFF001849),
                ],
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x4D0066FF),
                  blurRadius: 8,
                ),
              ],
            ),
            child: const Center(
              child: Icon(
                Icons.support_agent_rounded,
                size: 18,
                color: AppColors.brandTitle,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            'OnSupport',
            style: AppTextStyles.brandLogo.copyWith(
              fontSize: 22,
            ),
          ),
        ],
      ),
      actions: [
        // Avatar do Usuário (clicável para ir ao Perfil)
        GestureDetector(
          onTap: () => _handleNavTap(3),
          child: Container(
            margin: const EdgeInsets.only(right: 16.0),
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.primaryButton.withValues(alpha: 0.6),
                width: 1.5,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x330066FF),
                  blurRadius: 8,
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18.0),
              child: Image.network(
                'https://lh3.googleusercontent.com/aida-public/AB6AXuB6HVvlEGcMJpOot0ZRJWPnduxFBuzlXnQWDO2dbiWML_h4iRHmdia7uB_UuxERXdhBmo0yVKJfJLs9i9FwwEQi3wbUmbiJfHfUjpAnvrMCpu0nFr1XXWIUy2p5PSgnOA_NbjbK2jU13RC-bpiNCmvMHPHYd1gvsAZbgWGa5QiFv6QPzwZLzFtxvOCQlkM6aXh6yLMhV6BwSbQK5XGpRYoBDvj5-S-Ro2804lQNyC21Oxw3P9h9ktSjPA',
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    color: AppColors.surfaceContainer,
                    child: const Icon(
                      Icons.person_rounded,
                      size: 20,
                      color: AppColors.brandTitle,
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1.0),
        child: Container(
          color: const Color(0x1AFFFFFF),
          height: 1.0,
        ),
      ),
    );
  }

  /// 1. Seção de Boas-Vindas
  Widget _buildWelcomeSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Olá, ${widget.userName}!',
          style: GoogleFonts.sora(
            fontSize: 26,
            fontWeight: FontWeight.w700,
            color: AppColors.textWhite,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Bem-vindo ao seu centro de suporte.',
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w400,
            color: AppColors.textGray,
          ),
        ),
      ],
    );
  }

  /// 2. Card de Ação Rápida Hero ("Abrir Novo Chamado")
  Widget _buildHeroActionCard() {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => AiChatTicketScreen(
                isAdmin: widget.userRole == UserRole.admin,
              ),
            ),
          );
        },
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 22.0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16.0),
            gradient: const LinearGradient(
              colors: [
                Color(0xFF0066FF),
                Color(0xFF0054D6),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.2),
              width: 1.0,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x4D0066FF),
                blurRadius: 24,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Abrir Novo Chamado',
                      style: GoogleFonts.sora(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Descreva seu problema ou use nossa IA assistente.',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        color: const Color(0xFFDAE1FF),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              // Ícone com brilho e efeito glass
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.15),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.3),
                    width: 1.0,
                  ),
                ),
                child: const Center(
                  child: Icon(
                    Icons.auto_awesome,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 3. Grid de Resumo de Chamados (Bento Grid)
  Widget _buildSummaryGrid(bool isDesktop) {
    if (isDesktop) {
      return Row(
        children: [
          // Card 1: Abertos
          Expanded(
            child: _buildCardAbertos(),
          ),
          const SizedBox(width: 16),
          // Card 2: Em Atendimento
          Expanded(
            child: _buildCardAtivo(),
          ),
          const SizedBox(width: 16),
          // Card 3: Resolvidos
          Expanded(
            child: _buildCardResolvidos(),
          ),
        ],
      );
    }

    return Column(
      children: [
        // Card 1: Abertos (largura total)
        _buildCardAbertos(),
        const SizedBox(height: 14),
        // Cards 2 e 3 (em linha 2 colunas)
        Row(
          children: [
            Expanded(child: _buildCardAtivo()),
            const SizedBox(width: 14),
            Expanded(child: _buildCardResolvidos()),
          ],
        ),
      ],
    );
  }

  /// Card: Meus Chamados Abertos
  Widget _buildCardAbertos() {
    return Container(
      height: 135,
      padding: const EdgeInsets.all(18.0),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(
          color: AppColors.cardBorder,
          width: 1.0,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Brilho decorativo no canto inferior direito
          Positioned(
            right: -20,
            bottom: -20,
            child: Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primaryButton.withValues(alpha: 0.12),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'ABERTOS',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textGray,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const Icon(
                    Icons.folder_open_rounded,
                    color: AppColors.brandTitle,
                    size: 20,
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '3',
                    style: GoogleFonts.sora(
                      fontSize: 34,
                      fontWeight: FontWeight.w700,
                      color: AppColors.brandTitle,
                      height: 1.0,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Meus Chamados Abertos',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                      color: AppColors.textGray,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Card: Em Atendimento (Ativo)
  Widget _buildCardAtivo() {
    return Container(
      height: 135,
      padding: const EdgeInsets.all(18.0),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(
          color: AppColors.cardBorder,
          width: 1.0,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'ATIVO',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textGray,
                  letterSpacing: 1.0,
                ),
              ),
              // Ponto pulsante vermelho de status ativo
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFFFFB4AB),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x99FFB4AB),
                      blurRadius: 6,
                    ),
                  ],
                ),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '1',
                style: GoogleFonts.sora(
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textWhite,
                  height: 1.0,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Em Atendimento',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: AppColors.textGray,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Card: Resolvidos no Mês
  Widget _buildCardResolvidos() {
    return Container(
      height: 135,
      padding: const EdgeInsets.all(18.0),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(
          color: AppColors.cardBorder,
          width: 1.0,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'MÊS',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textGray,
                  letterSpacing: 1.0,
                ),
              ),
              const Icon(
                Icons.check_circle_rounded,
                color: Color(0xFFC3F400),
                size: 20,
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '12',
                style: GoogleFonts.sora(
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textWhite,
                  height: 1.0,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Resolvidos este mês',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: AppColors.textGray,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 4. Lista de Atividade Recente
  Widget _buildRecentActivitySection() {
    return Container(
      padding: const EdgeInsets.all(20.0),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(
          color: AppColors.cardBorder,
          width: 1.0,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 16,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Cabeçalho da Lista
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Atividade Recente',
                style: GoogleFonts.sora(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textWhite,
                ),
              ),
              TextButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => TicketsScreen(
                        isAdmin: widget.userRole == UserRole.admin,
                      ),
                    ),
                  );
                },
                child: Text(
                  'VER TODOS',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.brandTitle,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Item 1: Internet lenta
          _buildActivityItem(
            title: 'Internet lenta',
            time: '10:42',
            statusText: 'Técnico em deslocamento',
            statusIcon: Icons.directions_car_rounded,
            iconColor: const Color(0xFFFFB59D),
          ),
          const Divider(color: Color(0x1AFFFFFF), height: 24),

          // Item 2: PC não liga
          _buildActivityItem(
            title: 'PC não liga',
            time: 'Ontem',
            statusText: 'Solução IA proposta aguardando teste',
            statusIcon: Icons.smart_toy_outlined,
            iconColor: AppColors.brandTitle,
          ),
          const Divider(color: Color(0x1AFFFFFF), height: 24),

          // Item 3: Acesso ao VPN negado (Resolvido)
          _buildActivityItem(
            title: 'Acesso ao VPN negado',
            time: '12 Out',
            statusText: 'Resolvido: Permissões atualizadas',
            statusIcon: Icons.check_circle_rounded,
            iconColor: const Color(0xFFC3F400),
            isResolved: true,
          ),
        ],
      ),
    );
  }

  /// Item individual da lista de atividades recentes
  Widget _buildActivityItem({
    required String title,
    required String time,
    required String statusText,
    required IconData statusIcon,
    required Color iconColor,
    bool isResolved = false,
  }) {
    return InkWell(
      onTap: () {},
      borderRadius: BorderRadius.circular(8.0),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  title,
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: isResolved
                        ? AppColors.textWhite.withValues(alpha: 0.7)
                        : AppColors.textWhite,
                    decoration:
                        isResolved ? TextDecoration.lineThrough : null,
                    decorationColor: Colors.white24,
                  ),
                ),
                Text(
                  time,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textGray,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(
                  statusIcon,
                  size: 16,
                  color: iconColor,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    statusText,
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                      color: AppColors.textGray,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
