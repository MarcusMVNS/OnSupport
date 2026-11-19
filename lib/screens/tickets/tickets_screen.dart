import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend_config.dart';
import '../../core/backend/onsupport_repository.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/constants/support_areas.dart';
import '../../core/models/queue_filter.dart';
import '../../core/models/ticket_status.dart';
import '../../core/theme/app_palette.dart';
import '../../widgets/app_bottom_nav_bar.dart';
import '../company/company_settings_screen.dart';
import '../profile/profile_screen.dart';
import '../projects/projects_screen.dart';
import 'ai_chat_ticket_screen.dart';
import 'ticket_detail_screen.dart';

/// Modelo de dados representativo de um Chamado.
class TicketItem {
  final String id;
  final String title;
  final String description;
  final String category;
  final TicketStatus status;
  final String timeText;
  final String? requesterName;
  final String? requesterDepartment;
  final bool isCriticalSla;

  TicketItem({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.status,
    required this.timeText,
    this.requesterName,
    this.requesterDepartment,
    this.isCriticalSla = false,
  });

  String get displayId => '#${id.substring(0, 8).toUpperCase()}';
}

/// Tela de Gestão e Criação de Chamados (Tickets) do OnSupport.
class TicketsScreen extends StatefulWidget {
  final bool isAdmin;
  final bool canAccessQueue;
  final bool queueMode;
  final QueueFilter? initialQueueFilter;

  const TicketsScreen({
    super.key,
    this.isAdmin = false,
    this.canAccessQueue = false,
    this.queueMode = false,
    this.initialQueueFilter,
  });

  @override
  State<TicketsScreen> createState() => _TicketsScreenState();
}

class _TicketsScreenState extends State<TicketsScreen> {
  int get _currentNavIndex => widget.queueMode ? 2 : 1;
  int _selectedTab = 0; // 0 = Ativos, 1 = Encerrados
  late QueueFilter _queueFilter;

  List<TicketItem> _tickets = [];
  bool _loading = BackendConfig.isConfigured;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _queueFilter = widget.initialQueueFilter ?? QueueFilter.allActive;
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
          ? await _repository.listQueue(filter: _queueFilter)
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

  List<QueueFilter> get _queueFilters => [
    QueueFilter.allActive,
    QueueFilter.assignedToMe,
    QueueFilter.awaitingAssignment,
    QueueFilter.closedByMe,
  ];

  Future<void> _selectQueueFilter(QueueFilter filter) async {
    if (_queueFilter == filter || _loading) return;
    setState(() => _queueFilter = filter);
    await _loadTickets();
  }

  TicketItem _ticketFromRow(Map<String, dynamic> row) {
    final createdAt = DateTime.tryParse(row['criado_em'] as String? ?? '');
    return TicketItem(
      id: row['id'] as String,
      title: row['titulo'] as String,
      description: row['descricao'] as String,
      category: row['categoria'] as String? ?? 'outro_ti',
      status: TicketStatus.fromDatabase(row['estado']),
      timeText: _relativeTime(createdAt),
      requesterName: row['requerente_nome'] as String?,
      requesterDepartment: row['requerente_departamento'] as String?,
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
    } else if (index == 5 && widget.canAccessQueue) {
      Navigator.pushReplacement<void, void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ProjectsScreen(
            isAdmin: widget.isAdmin,
            canAccessQueue: widget.canAccessQueue,
          ),
        ),
      );
    }
  }

  Future<void> _showTicketDetails(TicketItem ticket) async {
    await Navigator.push<void>(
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
    if (mounted && widget.queueMode) await _loadTickets();
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 768;

    // Filtra tickets conforme a aba selecionada
    final filteredTickets = widget.queueMode
        ? _tickets
        : _selectedTab == 0
        ? _tickets.where((t) => !t.status.isClosed).toList()
        : _tickets.where((t) => t.status.isClosed).toList();

    final navigation = AppBottomNavBar(
      currentIndex: _currentNavIndex,
      showCompanyTab: widget.isAdmin,
      showQueueTab: widget.canAccessQueue,
      showProjectsTab: widget.canAccessQueue,
      onTap: _handleNavTap,
    );
    return Scaffold(
      backgroundColor: context.appPalette.background,
      appBar: _buildTopAppBar(),
      bottomNavigationBar: navigation,
      floatingActionButton: isDesktop || widget.queueMode
          ? null
          : FloatingActionButton(
              onPressed: _openAiTriage,
              backgroundColor: context.appPalette.primary,
              foregroundColor: Colors.white,
              elevation: 8,
              shape: const CircleBorder(),
              child: Icon(Icons.add_rounded, size: 30),
            ),
      body: AppBottomNavBar.frame(
        context,
        navigation,
        SafeArea(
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

                    // 2. Abas de Filtro (Ativos / Encerrados)
                    if (widget.queueMode) ...[
                      _buildQueueFilters(),
                      const SizedBox(height: 20),
                    ] else ...[
                      _buildFilterTabs(),
                      const SizedBox(height: 20),
                    ],

                    // 3. Grid / Lista de Chamados
                    if (_loading)
                      Center(child: CircularProgressIndicator())
                    else if (_loadError != null)
                      _buildLoadError()
                    else if (filteredTickets.isEmpty)
                      _buildEmptyState()
                    else if (isDesktop)
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 16,
                          mainAxisSpacing: 16,
                          mainAxisExtent: widget.queueMode ? 286 : 220,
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
      ),
    );
  }

  /// TopAppBar com logotipo e avatar de acesso rápido
  PreferredSizeWidget _buildTopAppBar() {
    return AppBar(
      backgroundColor: context.appPalette.surface.withValues(alpha: 0.85),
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
                color: context.appPalette.brandTitle.withValues(alpha: 0.35),
                width: 1.0,
              ),
              gradient: const RadialGradient(
                colors: [Color(0xFF0066FF), Color(0xFF001849)],
              ),
              boxShadow: const [
                BoxShadow(color: Color(0x4D0066FF), blurRadius: 8),
              ],
            ),
            child: Center(
              child: Icon(
                Icons.terminal_rounded,
                size: 18,
                color: context.appPalette.brandTitle,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            'OnSupport',
            style: context.appTextStyles.brandLogo.copyWith(fontSize: 22),
          ),
        ],
      ),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1.0),
        child: Container(color: context.appPalette.cardBorder, height: 1.0),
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
                  color: context.appPalette.textPrimary,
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
                  color: context.appPalette.textSecondary,
                ),
              ),
            ],
          ),
        ),
        if (isDesktop && !widget.queueMode)
          ElevatedButton.icon(
            onPressed: _openAiTriage,
            icon: Icon(Icons.add_rounded, size: 18),
            label: Text(
              'Novo Chamado',
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: context.appPalette.primary,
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

  Widget _buildQueueFilters() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.appPalette.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.appPalette.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Organizar fila', style: context.appTextStyles.fieldLabel),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _queueFilters
                  .map(
                    (filter) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        selected: _queueFilter == filter,
                        onSelected: _loading
                            ? null
                            : (_) => _selectQueueFilter(filter),
                        showCheckmark: false,
                        avatar: Icon(
                          _queueFilterIcon(filter),
                          size: 17,
                          color: _queueFilter == filter
                              ? Colors.white
                              : context.appPalette.textSecondary,
                        ),
                        label: Text(filter.label),
                        labelStyle: GoogleFonts.inter(
                          color: _queueFilter == filter
                              ? Colors.white
                              : context.appPalette.textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                        selectedColor: context.appPalette.primary,
                        backgroundColor: context.appPalette.surfaceContainer,
                        side: BorderSide(
                          color: _queueFilter == filter
                              ? context.appPalette.primary
                              : context.appPalette.cardBorder,
                        ),
                      ),
                    ),
                  )
                  .toList(growable: false),
            ),
          ),
          const SizedBox(height: 10),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child: Text(
              _queueFilter.description,
              key: ValueKey(_queueFilter),
              style: context.appTextStyles.screenSubtitle.copyWith(
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  IconData _queueFilterIcon(QueueFilter filter) => switch (filter) {
    QueueFilter.allActive => Icons.view_list_outlined,
    QueueFilter.assignedToMe => Icons.assignment_ind_outlined,
    QueueFilter.awaitingAssignment => Icons.move_to_inbox_outlined,
    QueueFilter.closedByMe => Icons.task_alt_rounded,
  };

  /// Abas de Filtro: Ativos | Encerrados
  Widget _buildFilterTabs() {
    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: context.appPalette.cardBorder, width: 1.0),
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
                        ? context.appPalette.brandTitle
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
                      ? context.appPalette.brandTitle
                      : context.appPalette.textSecondary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),

          // Aba Encerrados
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
                        ? context.appPalette.brandTitle
                        : Colors.transparent,
                    width: 2.0,
                  ),
                ),
              ),
              child: Text(
                'Encerrados',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: _selectedTab == 1
                      ? FontWeight.w700
                      : FontWeight.w500,
                  color: _selectedTab == 1
                      ? context.appPalette.brandTitle
                      : context.appPalette.textSecondary,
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
      case TicketStatus.newTicket:
        indicatorColor = ticket.isCriticalSla
            ? context.appPalette.error
            : context.appPalette.primary;
        break;
      case TicketStatus.inProgress:
        indicatorColor = context.appPalette.primary;
        break;
      case TicketStatus.solved:
        indicatorColor = const Color(0xFFFFD166);
        break;
      case TicketStatus.closed:
        indicatorColor = context.appPalette.textSecondary.withValues(
          alpha: 0.45,
        );
        break;
    }

    final isClosed = ticket.status.isClosed;

    return GestureDetector(
      onTap: () => _showTicketDetails(ticket),
      child: Container(
        decoration: BoxDecoration(
          color: context.appPalette.surfaceContainerLow,
          borderRadius: BorderRadius.circular(14.0),
          border: Border.all(color: context.appPalette.cardBorder, width: 1.0),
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
                                color: context.appPalette.textSecondary,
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
                            color: context.appPalette.brandTitle,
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
                            color: isClosed
                                ? context.appPalette.textPrimary.withValues(
                                    alpha: 0.6,
                                  )
                                : context.appPalette.textPrimary,
                            decoration: isClosed
                                ? TextDecoration.lineThrough
                                : null,
                            decorationColor: context.appPalette.textSecondary,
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
                            color: context.appPalette.textSecondary,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (widget.queueMode) ...[
                          const SizedBox(height: 10),
                          _buildRequesterDetails(ticket),
                        ],
                      ],
                    ),

                    // Rodapé do Card: SLA / Tempo + Botão "Ver chamado"
                    Container(
                      padding: const EdgeInsets.only(top: 12.0),
                      decoration: BoxDecoration(
                        border: Border(
                          top: BorderSide(
                            color: context.appPalette.cardBorder,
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
                                    : (isClosed
                                          ? Icons.check_circle_rounded
                                          : Icons.schedule_rounded),
                                size: 15,
                                color: ticket.isCriticalSla
                                    ? context.appPalette.error
                                    : (isClosed
                                          ? context.appPalette.success
                                          : context.appPalette.textSecondary),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                ticket.timeText,
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: ticket.isCriticalSla
                                      ? context.appPalette.error
                                      : (isClosed
                                            ? context.appPalette.success
                                            : context.appPalette.textSecondary),
                                ),
                              ),
                            ],
                          ),
                          MouseRegion(
                            cursor: SystemMouseCursors.click,
                            child: ElevatedButton(
                              onPressed: () => _showTicketDetails(ticket),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: context.appPalette.primary,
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

  Widget _buildRequesterDetails(TicketItem ticket) {
    final name = ticket.requesterName?.trim();
    final department = ticket.requesterDepartment?.trim();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: context.appPalette.surfaceContainer,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: context.appPalette.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.person_outline_rounded,
                size: 15,
                color: context.appPalette.brandTitle,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  name == null || name.isEmpty ? 'Usuário não informado' : name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.appTextStyles.fieldLabel.copyWith(
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              Icon(
                Icons.apartment_rounded,
                size: 15,
                color: context.appPalette.textSecondary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  department == null || department.isEmpty
                      ? 'Departamento não informado'
                      : department,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: context.appPalette.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ],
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
      case TicketStatus.newTicket:
        text = context.appPalette.error;
        bg = text.withValues(alpha: 0.12);
        border = text.withValues(alpha: 0.3);
        label = status.label;
        break;
      case TicketStatus.inProgress:
        text = context.appPalette.primary;
        bg = text.withValues(alpha: 0.12);
        border = text.withValues(alpha: 0.3);
        label = status.label;
        break;
      case TicketStatus.solved:
        bg = const Color(0x26FFD166);
        border = const Color(0x4DFFD166);
        text = const Color(0xFFFFD166);
        label = status.label;
        break;
      case TicketStatus.closed:
        text = context.appPalette.textSecondary;
        bg = text.withValues(alpha: 0.1);
        border = text.withValues(alpha: 0.2);
        label = status.label;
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
          if (!status.isClosed) ...[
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
        color: context.appPalette.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.appPalette.cardBorder),
      ),
      child: Column(
        children: [
          Icon(
            Icons.cloud_off_rounded,
            size: 42,
            color: context.appPalette.textSecondary,
          ),
          const SizedBox(height: 12),
          Text(_loadError!, style: context.appTextStyles.screenSubtitle),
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
    final (icon, message) = widget.queueMode
        ? switch (_queueFilter) {
            QueueFilter.allActive => (
              Icons.inbox_outlined,
              'Nenhum chamado ativo na fila da empresa.',
            ),
            QueueFilter.assignedToMe => (
              Icons.assignment_ind_outlined,
              'Você não possui atendimentos ativos atribuídos.',
            ),
            QueueFilter.awaitingAssignment => (
              Icons.task_alt_rounded,
              'Todos os chamados novos já possuem responsável.',
            ),
            QueueFilter.closedByMe => (
              Icons.fact_check_outlined,
              'Nenhuma solução sua foi aprovada até o momento.',
            ),
          }
        : _selectedTab == 0
        ? (Icons.inbox_rounded, 'Nenhum chamado ativo no momento.')
        : (
            Icons.check_circle_outline_rounded,
            'Nenhum chamado encerrado encontrado.',
          );

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 48.0, horizontal: 24.0),
      decoration: BoxDecoration(
        color: context.appPalette.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(color: context.appPalette.cardBorder),
      ),
      child: Column(
        children: [
          Icon(icon, size: 48, color: context.appPalette.textSecondary),
          const SizedBox(height: 12),
          Text(
            message,
            style: GoogleFonts.inter(
              fontSize: 14,
              color: context.appPalette.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
