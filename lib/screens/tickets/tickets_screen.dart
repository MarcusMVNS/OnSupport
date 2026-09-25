import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend_config.dart';
import '../../core/backend/onsupport_repository.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/constants/support_areas.dart';
import '../../widgets/app_bottom_nav_bar.dart';
import '../profile/profile_screen.dart';
import '../company/company_settings_screen.dart';
import 'ai_chat_ticket_screen.dart';
import 'ticket_detail_screen.dart';

/// Status possíveis para um chamado.
enum TicketStatus { inAnalysis, open, inProgress, awaitingApproval, resolved }

/// Modelo de dados representativo de um Chamado.
class TicketItem {
  final String id;
  final String title;
  final String description;
  final String category;
  final TicketStatus status;
  final String timeText;
  final bool isCriticalSla;

  TicketItem({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.status,
    required this.timeText,
    this.isCriticalSla = false,
  });

  String get displayId => '#${id.substring(0, 8).toUpperCase()}';
}

/// Tela de Gestão e Criação de Chamados (Tickets) do OnSupport.
class TicketsScreen extends StatefulWidget {
  final bool isAdmin;
  final bool canAccessQueue;
  final bool queueMode;

  const TicketsScreen({
    super.key,
    this.isAdmin = false,
    this.canAccessQueue = false,
    this.queueMode = false,
  });

  @override
  State<TicketsScreen> createState() => _TicketsScreenState();
}

class _TicketsScreenState extends State<TicketsScreen> {
  int get _currentNavIndex => widget.queueMode ? 2 : 1;
  int _selectedTab = 0; // 0 = Ativos, 1 = Resolvidos

  List<TicketItem> _tickets = [];
  bool _loading = BackendConfig.isConfigured;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    if (BackendConfig.isConfigured) {
      _loadTickets();
    } else {
      _loadError = 'Configure o Supabase para carregar os chamados.';
    }
  }

  OnSupportRepository get _repository =>
      OnSupportRepository(Supabase.instance.client);

  Future<void> _loadTickets() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final rows = widget.queueMode
          ? await _repository.listQueue()
          : await _repository.listOwnTickets();
      if (mounted) {
        setState(() => _tickets = rows.map(_ticketFromRow).toList());
      }
    } catch (_) {
      if (mounted) {
        setState(() => _loadError = 'Não foi possível carregar os chamados.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  TicketItem _ticketFromRow(Map<String, dynamic> row) {
    final createdAt = DateTime.tryParse(row['criado_em'] as String? ?? '');
    return TicketItem(
      id: row['id'] as String,
      title: row['titulo'] as String,
      description: row['descricao'] as String,
      category: row['categoria'] as String? ?? 'outro_ti',
      status: switch (row['estado']) {
        'em_analise' => TicketStatus.inAnalysis,
        'em_andamento' => TicketStatus.inProgress,
        'aguardando_aprovacao' => TicketStatus.awaitingApproval,
        'resolvido' => TicketStatus.resolved,
        _ => TicketStatus.open,
      },
      timeText: _relativeTime(createdAt),
    );
  }

  String _relativeTime(DateTime? date) {
    if (date == null) return 'Agora';
    final difference = DateTime.now().difference(date.toLocal());
    if (difference.inMinutes < 1) return 'Agora';
    if (difference.inHours < 1) return 'Há ${difference.inMinutes} min';
    if (difference.inDays < 1) return 'Há ${difference.inHours} h';
    return 'Há ${difference.inDays} d';
  }

  Future<void> _openAiTriage() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => AiChatTicketScreen(
          isAdmin: widget.isAdmin,
          canAccessQueue: widget.canAccessQueue,
        ),
      ),
    );
    if (mounted) await _loadTickets();
  }

  void _handleNavTap(int index) {
    if (index == _currentNavIndex) return;

    if (index == 0) {
      Navigator.popUntil(context, (route) => route.isFirst);
    } else if (index == 1) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => TicketsScreen(
            isAdmin: widget.isAdmin,
            canAccessQueue: widget.canAccessQueue,
          ),
        ),
      );
    } else if (index == 2 && widget.canAccessQueue) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => TicketsScreen(
            isAdmin: widget.isAdmin,
            canAccessQueue: true,
            queueMode: true,
          ),
        ),
      );
    } else if (index == 3) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ProfileScreen(
            isAdmin: widget.isAdmin,
            canAccessQueue: widget.canAccessQueue,
          ),
        ),
      );
    } else if (index == 4 && widget.isAdmin) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const CompanySettingsScreen()),
      );
    }
  }

  void _showTicketDetails(TicketItem ticket) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => TicketDetailScreen(
          ticketId: ticket.id,
          isAdmin: widget.isAdmin,
          canAccessQueue: widget.canAccessQueue,
          openedFromQueue: widget.queueMode,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 768;

    // Filtra tickets conforme a aba selecionada
    final filteredTickets = widget.queueMode || _selectedTab == 0
        ? _tickets.where((t) => t.status != TicketStatus.resolved).toList()
        : _tickets.where((t) => t.status == TicketStatus.resolved).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: _buildTopAppBar(),
      bottomNavigationBar: AppBottomNavBar(
        currentIndex: _currentNavIndex,
        showCompanyTab: widget.isAdmin,
        showQueueTab: widget.canAccessQueue,
        onTap: _handleNavTap,
      ),
      floatingActionButton: isDesktop || widget.queueMode
          ? null
          : FloatingActionButton(
              onPressed: _openAiTriage,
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
                  if (!widget.queueMode) ...[
                    _buildFilterTabs(),
                    const SizedBox(height: 20),
                  ],

                  // 3. Grid / Lista de Chamados
                  if (_loading)
                    const Center(child: CircularProgressIndicator())
                  else if (_loadError != null)
                    _buildLoadError()
                  else if (filteredTickets.isEmpty)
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
                colors: [Color(0xFF0066FF), Color(0xFF001849)],
              ),
              boxShadow: const [
                BoxShadow(color: Color(0x4D0066FF), blurRadius: 8),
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
            style: AppTextStyles.brandLogo.copyWith(fontSize: 22),
          ),
        ],
      ),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1.0),
        child: Container(color: const Color(0x1AFFFFFF), height: 1.0),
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
                widget.queueMode ? 'Fila de Atendimento' : 'Tickets',
                style: GoogleFonts.sora(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textWhite,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                widget.queueMode
                    ? 'Chamados da empresa aguardando análise e tratativa.'
                    : 'Abra e acompanhe os chamados criados por você.',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: AppColors.textGray,
                ),
              ),
            ],
          ),
        ),
        if (isDesktop && !widget.queueMode)
          ElevatedButton.icon(
            onPressed: _openAiTriage,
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
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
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
              padding: const EdgeInsets.symmetric(
                horizontal: 16.0,
                vertical: 10.0,
              ),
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
                  fontWeight: _selectedTab == 0
                      ? FontWeight.w700
                      : FontWeight.w500,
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
              padding: const EdgeInsets.symmetric(
                horizontal: 16.0,
                vertical: 10.0,
              ),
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
                  fontWeight: _selectedTab == 1
                      ? FontWeight.w700
                      : FontWeight.w500,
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
        indicatorColor = ticket.isCriticalSla
            ? AppColors.error
            : AppColors.primaryButton;
        break;
      case TicketStatus.inProgress:
        indicatorColor = AppColors.primaryButton;
        break;
      case TicketStatus.awaitingApproval:
        indicatorColor = const Color(0xFFFFD166);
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
          border: Border.all(color: AppColors.cardBorder, width: 1.0),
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
                child: Container(color: indicatorColor),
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
                              ticket.displayId,
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textGray,
                              ),
                            ),
                            _buildStatusBadge(ticket.status),
                          ],
                        ),
                        const SizedBox(height: 7),
                        Text(
                          SupportAreas.label(ticket.category).toUpperCase(),
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: AppColors.brandTitle,
                            letterSpacing: 0.6,
                          ),
                        ),
                        const SizedBox(height: 6),

                        // Título do Chamado
                        Text(
                          ticket.title,
                          style: GoogleFonts.sora(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: isResolved
                                ? AppColors.textWhite.withValues(alpha: 0.6)
                                : AppColors.textWhite,
                            decoration: isResolved
                                ? TextDecoration.lineThrough
                                : null,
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
                          top: BorderSide(color: Color(0x0FFFFFFF), width: 1.0),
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
      case TicketStatus.awaitingApproval:
        bg = const Color(0x26FFD166);
        border = const Color(0x4DFFD166);
        text = const Color(0xFFFFD166);
        label = 'Aguardando aprovação';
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
              decoration: BoxDecoration(shape: BoxShape.circle, color: text),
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

  Widget _buildLoadError() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.cloud_off_rounded,
            size: 42,
            color: AppColors.textGray,
          ),
          const SizedBox(height: 12),
          Text(_loadError!, style: AppTextStyles.screenSubtitle),
          const SizedBox(height: 10),
          TextButton(
            onPressed: BackendConfig.isConfigured ? _loadTickets : null,
            child: const Text('TENTAR NOVAMENTE'),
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
            style: GoogleFonts.inter(fontSize: 14, color: AppColors.textGray),
          ),
        ],
      ),
    );
  }
}
