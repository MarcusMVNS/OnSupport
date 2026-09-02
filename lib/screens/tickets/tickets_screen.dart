import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/constants/app_text_styles.dart';
import '../../widgets/app_bottom_nav_bar.dart';
import '../profile/profile_screen.dart';
import '../company/company_settings_screen.dart';
import 'ai_chat_ticket_screen.dart';
import 'ticket_detail_screen.dart';

/// Status possíveis para um chamado.
enum TicketStatus {
  inAnalysis,
  open,
  inProgress,
  resolved,
}

/// Modelo de dados representativo de um Chamado.
class TicketItem {
  final String id;
  final String title;
  final String description;
  final TicketStatus status;
  final String timeText;
  final bool isCriticalSla;

  TicketItem({
    required this.id,
    required this.title,
    required this.description,
    required this.status,
    required this.timeText,
    this.isCriticalSla = false,
  });
}

/// Tela de Gestão e Criação de Chamados (Tickets) do OnSupport.
class TicketsScreen extends StatefulWidget {
  final bool isAdmin;

  const TicketsScreen({
    super.key,
    this.isAdmin = false,
  });

  @override
  State<TicketsScreen> createState() => _TicketsScreenState();
}

class _TicketsScreenState extends State<TicketsScreen> {
  int _currentNavIndex = 1; // Aba "Tickets"
  int _selectedTab = 0; // 0 = Ativos, 1 = Resolvidos

  late List<TicketItem> _tickets;

  @override
  void initState() {
    super.initState();
    _tickets = [
      TicketItem(
        id: '#TK-8892',
        title: 'Meu computador não liga',
        description:
            'O equipamento não apresenta sinal de energia mesmo conectado à tomada.',
        status: TicketStatus.inAnalysis,
        timeText: 'Atualizado há 15m',
      ),
      TicketItem(
        id: '#TK-8901',
        title: 'Erro ao emitir Nota Fiscal',
        description:
            'O sistema ERP está retornando um erro de comunicação com a SEFAZ ao tentar finalizar a venda.',
        status: TicketStatus.open,
        timeText: 'SLA Crítico',
        isCriticalSla: true,
      ),
      TicketItem(
        id: '#TK-8875',
        title: 'Lentidão no Sistema ERP',
        description:
            'O carregamento das telas de estoque está demorando muito mais que o normal hoje.',
        status: TicketStatus.inProgress,
        timeText: 'Atualizado há 2h',
      ),
      TicketItem(
        id: '#TK-8850',
        title: 'Mouse parou de funcionar',
        description:
            'O periférico não responde, já testei em outras portas USB e o problema persiste.',
        status: TicketStatus.resolved,
        timeText: 'Fechado ontem',
      ),
    ];
  }

  void _handleNavTap(int index) {
    if (index == _currentNavIndex) return;

    if (index == 0) {
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      }
    } else if (index == 3) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ProfileScreen(isAdmin: widget.isAdmin),
        ),
      ).then((_) {
        if (mounted) setState(() => _currentNavIndex = 1);
      });
    } else if (index == 4 && widget.isAdmin) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const CompanySettingsScreen(),
        ),
      ).then((_) {
        if (mounted) setState(() => _currentNavIndex = 1);
      });
    } else {
      setState(() => _currentNavIndex = index);
    }
  }

  void _showTicketDetails(TicketItem ticket) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => TicketDetailScreen(
          ticketId: ticket.id,
          ticketTitle: ticket.title,
          ticketDescription: ticket.description,
          isCritical: ticket.isCriticalSla,
          isAdmin: widget.isAdmin,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 768;

    // Filtra tickets conforme a aba selecionada
    final filteredTickets = _selectedTab == 0
        ? _tickets.where((t) => t.status != TicketStatus.resolved).toList()
        : _tickets.where((t) => t.status == TicketStatus.resolved).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: _buildTopAppBar(),
      bottomNavigationBar: AppBottomNavBar(
        currentIndex: _currentNavIndex,
        showCompanyTab: widget.isAdmin,
        onTap: _handleNavTap,
      ),
      floatingActionButton: isDesktop
          ? null
          : FloatingActionButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => AiChatTicketScreen(
                      isAdmin: widget.isAdmin,
                    ),
                  ),
                );
              },
              backgroundColor: AppColors.primaryButton,
              foregroundColor: Colors.white,
              elevation: 8,
              shape: const CircleBorder(),
              child: const Icon(Icons.add_rounded, size: 30),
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
              constraints: const BoxConstraints(maxWidth: 960),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Cabeçalho da Tela (Título + Subtítulo + Botão Desktop)
                  _buildHeaderSection(isDesktop),
                  const SizedBox(height: 18),

                  // 2. Abas de Filtro (Ativos / Resolvidos)
                  _buildFilterTabs(),
                  const SizedBox(height: 20),

                  // 3. Grid / Lista de Chamados
                  if (filteredTickets.isEmpty)
                    _buildEmptyState()
                  else if (isDesktop)
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                        mainAxisExtent: 220,
                      ),
                      itemCount: filteredTickets.length,
                      itemBuilder: (context, index) {
                        return _buildTicketCard(filteredTickets[index]);
                      },
                    )
                  else
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: filteredTickets.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 14),
                      itemBuilder: (context, index) {
                        return _buildTicketCard(filteredTickets[index]);
                      },
                    ),

                  const SizedBox(height: 40),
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
                Icons.terminal_rounded,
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
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18.0),
              child: Image.network(
                'https://lh3.googleusercontent.com/aida-public/AB6AXuB6Rk3Jz7ALvXfqOeyuayqIHdPI-lEZRmSb-QzyPEsPFXevhfX06K3xaurudWuuiSBlP-C82knS1I8UI72HONOfb1XO20RS-wV1PQG_18mHnMh_fiXw14WsFUcKEFQEkA_TgdkxXFC1KGwgBAoovk958Wi7jFYWzAINj6e-r9-RbgEQbq-Y_v9zSzvdg4e0_QWrhFbfNmlC0mg-CikGB5PwJ63OMER1GDlQUZ66yJgA6P1FyYb1o1yEUA',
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

  /// Cabeçalho da Tela: Título + Subtítulo + Botão de Ação
  Widget _buildHeaderSection(bool isDesktop) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tickets',
                style: GoogleFonts.sora(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textWhite,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Gerencie e acompanhe o status dos seus chamados.',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: AppColors.textGray,
                ),
              ),
            ],
          ),
        ),
        if (isDesktop)
          ElevatedButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => AiChatTicketScreen(
                    isAdmin: widget.isAdmin,
                  ),
                ),
              );
            },
            icon: const Icon(Icons.add_rounded, size: 18),
            label: Text(
              'Novo Chamado',
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryButton,
              foregroundColor: Colors.white,
              padding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8.0),
              ),
              elevation: 4,
              shadowColor: const Color(0x660066FF),
            ),
          ),
      ],
    );
  }

  /// Abas de Filtro: Ativos | Resolvidos
  Widget _buildFilterTabs() {
    return Container(
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Color(0x1AFFFFFF), width: 1.0),
        ),
      ),
      child: Row(
        children: [
          // Aba Ativos
          GestureDetector(
            onTap: () => setState(() => _selectedTab = 0),
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: _selectedTab == 0
                        ? AppColors.brandTitle
                        : Colors.transparent,
                    width: 2.0,
                  ),
                ),
              ),
              child: Text(
                'Ativos',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight:
                      _selectedTab == 0 ? FontWeight.w700 : FontWeight.w500,
                  color: _selectedTab == 0
                      ? AppColors.brandTitle
                      : AppColors.textGray,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),

          // Aba Resolvidos
          GestureDetector(
            onTap: () => setState(() => _selectedTab = 1),
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: _selectedTab == 1
                        ? AppColors.brandTitle
                        : Colors.transparent,
                    width: 2.0,
                  ),
                ),
              ),
              child: Text(
                'Resolvidos',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight:
                      _selectedTab == 1 ? FontWeight.w700 : FontWeight.w500,
                  color: _selectedTab == 1
                      ? AppColors.brandTitle
                      : AppColors.textGray,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Card Individual de Chamado
  Widget _buildTicketCard(TicketItem ticket) {
    Color indicatorColor;
    switch (ticket.status) {
      case TicketStatus.inAnalysis:
        indicatorColor = const Color(0xFFC3F400);
        break;
      case TicketStatus.open:
        indicatorColor =
            ticket.isCriticalSla ? AppColors.error : AppColors.primaryButton;
        break;
      case TicketStatus.inProgress:
        indicatorColor = AppColors.primaryButton;
        break;
      case TicketStatus.resolved:
        indicatorColor = const Color(0x33FFFFFF);
        break;
    }

    final isResolved = ticket.status == TicketStatus.resolved;

    return GestureDetector(
      onTap: () => _showTicketDetails(ticket),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(14.0),
          border: Border.all(
            color: AppColors.cardBorder,
            width: 1.0,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 14,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14.0),
          child: Stack(
            children: [
              // Faixa lateral colorida
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: 3.0,
                child: Container(
                  color: indicatorColor,
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(18.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header do Card: ID + Badge
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            ticket.id,
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textGray,
                            ),
                          ),
                          _buildStatusBadge(ticket.status),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // Título do Chamado
                      Text(
                        ticket.title,
                        style: GoogleFonts.sora(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: isResolved
                              ? AppColors.textWhite.withValues(alpha: 0.6)
                              : AppColors.textWhite,
                          decoration:
                              isResolved ? TextDecoration.lineThrough : null,
                          decorationColor: Colors.white38,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),

                      // Descrição
                      Text(
                        ticket.description,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          height: 1.35,
                          color: AppColors.textGray,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),

                  // Rodapé do Card: SLA / Tempo + Botão "Ver chamado"
                  Container(
                    padding: const EdgeInsets.only(top: 12.0),
                    decoration: const BoxDecoration(
                      border: Border(
                        top: BorderSide(
                          color: Color(0x0FFFFFFF),
                          width: 1.0,
                        ),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(
                              ticket.isCriticalSla
                                  ? Icons.priority_high_rounded
                                  : (isResolved
                                      ? Icons.check_circle_rounded
                                      : Icons.schedule_rounded),
                              size: 15,
                              color: ticket.isCriticalSla
                                  ? AppColors.error
                                  : (isResolved
                                      ? const Color(0xFFC3F400)
                                      : AppColors.textGray),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              ticket.timeText,
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: ticket.isCriticalSla
                                    ? AppColors.error
                                    : (isResolved
                                        ? const Color(0xFFC3F400)
                                        : AppColors.textGray),
                              ),
                            ),
                          ],
                        ),
                        MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: ElevatedButton(
                            onPressed: () => _showTicketDetails(ticket),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryButton,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12.0,
                                vertical: 6.0,
                              ),
                              minimumSize: const Size(0, 30),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(6.0),
                              ),
                              elevation: 0,
                            ),
                            child: Text(
                              'Ver chamado',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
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
          ],
        ),
      ),
    ),
  );
}

  /// Badge de Status com cor e ponto luminoso
  Widget _buildStatusBadge(TicketStatus status) {
    Color bg;
    Color border;
    Color text;
    String label;

    switch (status) {
      case TicketStatus.inAnalysis:
        bg = const Color(0x26C3F400);
        border = const Color(0x4DC3F400);
        text = const Color(0xFFC3F400);
        label = 'Em análise';
        break;
      case TicketStatus.open:
        bg = const Color(0x26FFB4AB);
        border = const Color(0x4DFFB4AB);
        text = const Color(0xFFFFB4AB);
        label = 'Aberto';
        break;
      case TicketStatus.inProgress:
        bg = const Color(0x260066FF);
        border = const Color(0x4D0066FF);
        text = AppColors.brandTitle;
        label = 'Em Progresso';
        break;
      case TicketStatus.resolved:
        bg = const Color(0x1AE2E2E6);
        border = const Color(0x33E2E2E6);
        text = const Color(0xFFE2E2E6);
        label = 'Resolvido';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4.0),
        border: Border.all(color: border, width: 1.0),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (status != TicketStatus.resolved) ...[
            Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: text,
              ),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            label.toUpperCase(),
            style: GoogleFonts.inter(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: text,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }

  /// Estado Vazio
  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 48.0, horizontal: 24.0),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        children: [
          Icon(
            _selectedTab == 0
                ? Icons.inbox_rounded
                : Icons.check_circle_outline_rounded,
            size: 48,
            color: AppColors.textGray,
          ),
          const SizedBox(height: 12),
          Text(
            _selectedTab == 0
                ? 'Nenhum chamado ativo no momento.'
                : 'Nenhum chamado resolvido encontrado.',
            style: GoogleFonts.inter(
              fontSize: 14,
              color: AppColors.textGray,
            ),
          ),
        ],
      ),
    );
  }
}
