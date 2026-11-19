import 'package:flutter/material.dart';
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
import '../../widgets/app_brand.dart';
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
              tooltip: 'Novo chamado',
              onPressed: _openAiTriage,
              child: const Icon(Icons.add_rounded, size: 28),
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
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          mainAxisExtent: widget.queueMode ? 216 : 184,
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
                            const SizedBox(height: 12),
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
    return AppBar(title: const AppBrandTitle());
  }

  /// Cabeçalho da tela: título, subtítulo e ação principal (desktop).
  Widget _buildHeaderSection(bool isDesktop) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  widget.queueMode ? 'Fila de Atendimento' : 'Tickets',
                  style: context.appTextStyles.screenTitle.copyWith(
                    fontSize: AppTypeScale.headingLarge,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                widget.queueMode
                    ? 'Chamados da empresa aguardando análise e tratativa.'
                    : 'Abra e acompanhe os chamados criados por você.',
                style: context.appTextStyles.screenSubtitle,
              ),
            ],
          ),
        ),
        if (isDesktop && !widget.queueMode)
          FilledButton.icon(
            onPressed: _openAiTriage,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Novo chamado'),
          ),
      ],
    );
  }

  Widget _buildQueueFilters() {
    final palette = context.appPalette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: _queueFilters
                .map((filter) {
                  final selected = _queueFilter == filter;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      selected: selected,
                      onSelected: _loading
                          ? null
                          : (_) => _selectQueueFilter(filter),
                      showCheckmark: false,
                      avatar: Icon(
                        _queueFilterIcon(filter),
                        size: 16,
                        color: selected
                            ? palette.brandTitle
                            : palette.textSecondary,
                      ),
                      label: Text(filter.label),
                      labelStyle: AppFonts.sans(
                        color: selected
                            ? palette.brandTitle
                            : palette.textLabel,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                      side: BorderSide(
                        color: selected ? palette.primary : palette.cardBorder,
                      ),
                    ),
                  );
                })
                .toList(growable: false),
          ),
        ),
        const SizedBox(height: 8),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          layoutBuilder: (current, previous) => Stack(
            alignment: Alignment.centerLeft,
            children: [...previous, ?current],
          ),
          child: Text(
            _queueFilter.description,
            key: ValueKey(_queueFilter),
            style: context.appTextStyles.caption,
          ),
        ),
      ],
    );
  }

  IconData _queueFilterIcon(QueueFilter filter) => switch (filter) {
    QueueFilter.allActive => Icons.view_list_outlined,
    QueueFilter.assignedToMe => Icons.assignment_ind_outlined,
    QueueFilter.awaitingAssignment => Icons.move_to_inbox_outlined,
    QueueFilter.closedByMe => Icons.task_alt_rounded,
  };

  /// Abas de filtro: Ativos | Encerrados
  Widget _buildFilterTabs() {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: context.appPalette.cardBorder),
        ),
      ),
      child: Row(
        children: [
          _filterTab('Ativos', 0),
          const SizedBox(width: 4),
          _filterTab('Encerrados', 1),
        ],
      ),
    );
  }

  Widget _filterTab(String label, int index) {
    final palette = context.appPalette;
    final selected = _selectedTab == index;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: () => setState(() => _selectedTab = index),
        borderRadius: AppSpacing.borderRadiusControl,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: selected ? palette.primary : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          child: Text(
            label,
            style: AppFonts.sans(
              fontSize: AppTypeScale.bodySmall,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? palette.textPrimary : palette.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  /// Card individual de chamado.
  Widget _buildTicketCard(TicketItem ticket) {
    final palette = context.appPalette;
    final isClosed = ticket.status.isClosed;
    final timeColor = ticket.isCriticalSla
        ? palette.error
        : (isClosed ? palette.statusClosed : palette.textSecondary);

    return Material(
      color: palette.cardBackground,
      shape: RoundedRectangleBorder(
        borderRadius: AppSpacing.borderRadiusCard,
        side: BorderSide(
          color: ticket.isCriticalSla && !isClosed
              ? palette.error.withValues(alpha: 0.5)
              : palette.cardBorder,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _showTicketDetails(ticket),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(ticket.displayId, style: context.appTextStyles.code),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          SupportAreas.label(ticket.category),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppFonts.sans(
                            fontSize: AppTypeScale.caption,
                            fontWeight: FontWeight.w600,
                            color: palette.brandTitle,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _buildStatusBadge(ticket.status),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    ticket.title,
                    style: AppFonts.sans(
                      fontSize: AppTypeScale.body,
                      fontWeight: FontWeight.w700,
                      color: isClosed
                          ? palette.textPrimary.withValues(alpha: 0.6)
                          : palette.textPrimary,
                      decoration: isClosed ? TextDecoration.lineThrough : null,
                      decorationColor: palette.textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    ticket.description,
                    style: AppFonts.sans(
                      fontSize: AppTypeScale.bodySmall,
                      height: 1.45,
                      color: palette.textSecondary,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (widget.queueMode) ...[
                    const SizedBox(height: 12),
                    _buildRequesterDetails(ticket),
                  ],
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(
                  children: [
                    Icon(
                      ticket.isCriticalSla
                          ? Icons.priority_high_rounded
                          : (isClosed
                                ? Icons.check_circle_rounded
                                : Icons.schedule_rounded),
                      size: 15,
                      color: timeColor,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        ticket.timeText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppFonts.sans(
                          fontSize: AppTypeScale.caption,
                          fontWeight: FontWeight.w500,
                          color: timeColor,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => _showTicketDetails(ticket),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 32),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      child: const Text('Ver chamado'),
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
    final palette = context.appPalette;
    final name = ticket.requesterName?.trim();
    final department = ticket.requesterDepartment?.trim();
    final style = AppFonts.sans(
      fontSize: AppTypeScale.caption,
      color: palette.textLabel,
    );

    return Wrap(
      spacing: 14,
      runSpacing: 4,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.person_outline_rounded,
              size: 15,
              color: palette.textSecondary,
            ),
            const SizedBox(width: 5),
            Text(
              name == null || name.isEmpty ? 'Usuário não informado' : name,
              style: style.copyWith(fontWeight: FontWeight.w600),
            ),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.apartment_rounded,
              size: 15,
              color: palette.textSecondary,
            ),
            const SizedBox(width: 5),
            Text(
              department == null || department.isEmpty
                  ? 'Departamento não informado'
                  : department,
              style: style,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStatusBadge(TicketStatus status) =>
      AppStatusBadge(status: status);

  Widget _statePanel({required IconData icon, required Widget body}) {
    final palette = context.appPalette;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
      decoration: BoxDecoration(
        color: palette.cardBackground,
        borderRadius: AppSpacing.borderRadiusCard,
        border: Border.all(color: palette.cardBorder),
      ),
      child: Column(
        children: [
          Icon(icon, size: 36, color: palette.textSecondary),
          const SizedBox(height: 12),
          body,
        ],
      ),
    );
  }

  Widget _buildLoadError() {
    return _statePanel(
      icon: Icons.cloud_off_rounded,
      body: Column(
        children: [
          Text(
            _loadError!,
            textAlign: TextAlign.center,
            style: context.appTextStyles.screenSubtitle,
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: BackendConfig.isConfigured ? _loadTickets : null,
            child: const Text('Tentar novamente'),
          ),
        ],
      ),
    );
  }

  /// Estado vazio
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

    return _statePanel(
      icon: icon,
      body: Text(
        message,
        textAlign: TextAlign.center,
        style: context.appTextStyles.screenSubtitle,
      ),
    );
  }
}
