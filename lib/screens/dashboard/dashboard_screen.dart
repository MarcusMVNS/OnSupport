import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend_config.dart';
import '../../core/backend/onsupport_repository.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/models/queue_filter.dart';
import '../../core/models/ticket_status.dart';
import '../../core/theme/app_palette.dart';
import '../../widgets/app_bottom_nav_bar.dart';
import '../company/company_settings_screen.dart';
import '../profile/profile_screen.dart';
import '../projects/projects_screen.dart';
import '../tickets/ai_chat_ticket_screen.dart';
import '../tickets/ticket_detail_screen.dart';
import '../tickets/tickets_screen.dart';
import '../users/user_management_screen.dart';

enum UserRole { requester, technician, admin }

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.userRole,
    required this.userName,
  });

  final UserRole userRole;
  final String userName;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  Map<String, dynamic>? _dashboard;
  bool _loading = BackendConfig.isConfigured;
  String? _loadError;
  int _periodDays = 30;

  UserRole get _effectiveRole => switch (_profile['papel']) {
    'super_admin' => UserRole.admin,
    'tecnico' => UserRole.technician,
    'requerente' => UserRole.requester,
    _ => widget.userRole,
  };

  bool get _isAdmin => _effectiveRole == UserRole.admin;
  bool get _canAccessQueue => _effectiveRole != UserRole.requester;

  OnSupportRepository get _repository =>
      OnSupportRepository(Supabase.instance.client);

  Map<String, dynamic> get _profile => Map<String, dynamic>.from(
    _dashboard?['perfil'] as Map? ?? const <String, dynamic>{},
  );

  List<Map<String, dynamic>> _list(String key) {
    final values = _dashboard?[key] as List<dynamic>? ?? const [];
    return values
        .whereType<Map>()
        .map(Map<String, dynamic>.from)
        .toList(growable: false);
  }

  List<Map<String, dynamic>> _statusDistribution() {
    final totals = <String, int>{};
    for (final item in _list('por_estado')) {
      final status = item['estado'];
      if (status is String) {
        totals[status] = (item['total'] as num? ?? 0).toInt();
      }
    }

    return TicketStatus.values
        .map(
          (status) => <String, dynamic>{
            'estado': status.databaseValue,
            'total': totals[status.databaseValue] ?? 0,
          },
        )
        .toList(growable: false);
  }

  @override
  void initState() {
    super.initState();
    if (BackendConfig.isConfigured) {
      _loadDashboard();
    } else {
      _loadError = 'Configure o Supabase para carregar o dashboard.';
    }
  }

  Future<void> _loadDashboard({bool showLoader = true}) async {
    if (showLoader) {
      setState(() {
        _loading = true;
        _loadError = null;
      });
    }
    try {
      final data = await _repository.dashboard(periodDays: _periodDays);
      if (!mounted) return;
      setState(() {
        _dashboard = data;
        _loadError = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _loadError = 'Não foi possível carregar o dashboard.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _selectPeriod(int days) async {
    if (_periodDays == days || _loading) return;
    setState(() => _periodDays = days);
    await _loadDashboard();
  }

  Future<void> _openTickets({
    bool queueMode = false,
    QueueFilter? queueFilter,
  }) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => TicketsScreen(
          isAdmin: _isAdmin,
          canAccessQueue: _canAccessQueue,
          queueMode: queueMode,
          initialQueueFilter: queueFilter,
        ),
      ),
    );
    if (mounted && BackendConfig.isConfigured) {
      await _loadDashboard(showLoader: false);
    }
  }

  Future<void> _openTriage() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => AiChatTicketScreen(
          isAdmin: _isAdmin,
          canAccessQueue: _canAccessQueue,
        ),
      ),
    );
    if (mounted && BackendConfig.isConfigured) {
      await _loadDashboard(showLoader: false);
    }
  }

  Future<void> _openUsers() async {
    if (!_isAdmin) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => const UserManagementScreen()),
    );
    if (mounted && BackendConfig.isConfigured) {
      await _loadDashboard(showLoader: false);
    }
  }

  void _openMetric(String? destination, String metricKey) {
    switch (destination) {
      case 'fila':
        _openTickets(
          queueMode: true,
          queueFilter: switch (metricKey) {
            'atribuidos' => QueueFilter.assignedToMe,
            'encerrados' => QueueFilter.closedByMe,
            _ => QueueFilter.allActive,
          },
        );
      case 'usuarios':
        _openUsers();
      default:
        _openTickets();
    }
  }

  Future<void> _openRecentTicket(Map<String, dynamic> ticket) async {
    final id = ticket['id'];
    if (id is! String) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => TicketDetailScreen(
          ticketId: id,
          isAdmin: _isAdmin,
          canAccessQueue: _canAccessQueue,
          openedFromQueue: _canAccessQueue,
        ),
      ),
    );
    if (mounted && BackendConfig.isConfigured) {
      await _loadDashboard(showLoader: false);
    }
  }

  void _handleNavTap(int index) {
    if (index == 0) return;
    if (index == 1) {
      _openTickets();
    } else if (index == 2 && _canAccessQueue) {
      _openTickets(queueMode: true);
    } else if (index == 3) {
      Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) =>
              ProfileScreen(isAdmin: _isAdmin, canAccessQueue: _canAccessQueue),
        ),
      ).then((_) {
        if (mounted && BackendConfig.isConfigured) {
          _loadDashboard(showLoader: false);
        }
      });
    } else if (index == 4 && _isAdmin) {
      Navigator.push<void>(
        context,
        MaterialPageRoute(builder: (_) => const CompanySettingsScreen()),
      ).then((_) {
        if (mounted && BackendConfig.isConfigured) {
          _loadDashboard(showLoader: false);
        }
      });
    } else if (index == 5 && _canAccessQueue) {
      Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ProjectsScreen(
            isAdmin: _isAdmin,
            canAccessQueue: _canAccessQueue,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final desktop = MediaQuery.sizeOf(context).width > 768;
    final navigation = AppBottomNavBar(
      currentIndex: 0,
      showCompanyTab: _isAdmin,
      showQueueTab: _canAccessQueue,
      showProjectsTab: _canAccessQueue,
      onTap: _handleNavTap,
    );
    return Scaffold(
      backgroundColor: context.appPalette.background,
      appBar: _buildTopAppBar(),
      bottomNavigationBar: navigation,
      body: AppBottomNavBar.frame(
        context,
        navigation,
        SafeArea(
          child: RefreshIndicator(
            onRefresh: () => _loadDashboard(showLoader: false),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.symmetric(
                horizontal: desktop
                    ? AppSpacing.marginDesktop
                    : AppSpacing.marginMobile,
                vertical: 22,
              ),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1120),
                    child: _buildContent(desktop),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(bool desktop) {
    if (_loading && _dashboard == null) {
      return const SizedBox(
        height: 420,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_dashboard == null) return _buildLoadError();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildWelcomeSection(),
        if (_loadError != null) ...[
          const SizedBox(height: 14),
          _buildInlineError(),
        ],
        const SizedBox(height: 20),
        _buildQuickActions(desktop),
        const SizedBox(height: 22),
        _buildMetricGrid(),
        const SizedBox(height: 22),
        _buildDistributions(desktop),
        const SizedBox(height: 22),
        _buildRecentSection(),
        const SizedBox(height: 24),
      ],
    );
  }

  PreferredSizeWidget _buildTopAppBar() {
    return AppBar(
      backgroundColor: context.appPalette.surface.withValues(alpha: 0.9),
      elevation: 0,
      title: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [Color(0xFF0066FF), Color(0xFF001849)],
              ),
            ),
            child: Icon(
              Icons.analytics_outlined,
              size: 18,
              color: context.appPalette.brandTitle,
            ),
          ),
          const SizedBox(width: 10),
          Text(
            'OnSupport',
            style: context.appTextStyles.brandLogo.copyWith(fontSize: 22),
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: 'Atualizar dashboard',
          onPressed: _loading ? null : _loadDashboard,
          icon: Icon(Icons.refresh_rounded),
        ),
        const SizedBox(width: 8),
      ],
    );
  }

  Widget _buildWelcomeSection() {
    final name = _profile['nome_completo'] as String? ?? widget.userName;
    final firstName = name.trim().split(' ').first;
    final areas = (_profile['areas'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((area) => area['nome'])
        .whereType<String>()
        .join(' • ');
    final subtitle = switch (_effectiveRole) {
      UserRole.requester =>
        'Acompanhe seus chamados e as soluções que precisam da sua aprovação.',
      UserRole.technician =>
        areas.isEmpty
            ? 'Acompanhe sua fila técnica e os atendimentos atribuídos a você.'
            : 'Suas áreas: $areas',
      UserRole.admin =>
        'Visão operacional da empresa, da equipe e dos atendimentos.',
    };

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 680;
        final title = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Olá, $firstName!',
              style: GoogleFonts.sora(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                color: context.appPalette.textPrimary,
              ),
            ),
            const SizedBox(height: 5),
            Text(subtitle, style: context.appTextStyles.screenSubtitle),
          ],
        );
        final periods = Wrap(
          spacing: 7,
          children: [7, 30, 90]
              .map(
                (days) => ChoiceChip(
                  label: Text('$days dias'),
                  selected: _periodDays == days,
                  onSelected: _loading ? null : (_) => _selectPeriod(days),
                  selectedColor: context.appPalette.primary.withValues(
                    alpha: 0.3,
                  ),
                  backgroundColor: context.appPalette.surfaceContainer,
                  side: BorderSide(
                    color: _periodDays == days
                        ? context.appPalette.primary
                        : context.appPalette.cardBorder,
                  ),
                ),
              )
              .toList(growable: false),
        );
        if (compact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [title, const SizedBox(height: 14), periods],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: title),
            const SizedBox(width: 16),
            periods,
          ],
        );
      },
    );
  }

  Widget _buildQuickActions(bool desktop) {
    final actions = <Widget>[
      _quickAction(
        title: 'Abrir novo chamado',
        subtitle: 'Descreva o problema para iniciar a triagem de TI.',
        icon: Icons.add_comment_rounded,
        color: context.appPalette.primary,
        onTap: _openTriage,
      ),
      _quickAction(
        title: 'Meus tickets',
        subtitle: 'Consulte todos os seus chamados ativos.',
        icon: Icons.confirmation_number_outlined,
        color: const Color(0xFF6C7CFF),
        onTap: _openTickets,
      ),
      if (_canAccessQueue)
        _quickAction(
          title: 'Fila de atendimento',
          subtitle: _isAdmin
              ? 'Acompanhe todos os chamados ativos da empresa.'
              : 'Veja os chamados das suas áreas de atuação.',
          icon: Icons.view_list_rounded,
          color: const Color(0xFF00A7A0),
          onTap: () => _openTickets(queueMode: true),
        ),
      if (_isAdmin)
        _quickAction(
          title: 'Gerenciar usuários',
          subtitle: 'Revise acessos, papéis e áreas da equipe.',
          icon: Icons.manage_accounts_outlined,
          color: const Color(0xFF9A67EA),
          onTap: _openUsers,
        ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = desktop ? 2 : 1;
        final width = columns == 1
            ? constraints.maxWidth
            : (constraints.maxWidth - 14) / 2;
        return Wrap(
          spacing: 14,
          runSpacing: 14,
          children: actions
              .map((action) => SizedBox(width: width, child: action))
              .toList(growable: false),
        );
      },
    );
  }

  Widget _quickAction({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(15),
      child: Container(
        padding: const EdgeInsets.all(17),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: context.appTextStyles.screenTitle.copyWith(
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(subtitle, style: context.appTextStyles.screenSubtitle),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: color),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricGrid() {
    final metrics = _list('metricas');
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 980
            ? metrics.length.clamp(1, 5)
            : constraints.maxWidth >= 620
            ? 3
            : 2;
        final width = (constraints.maxWidth - ((columns - 1) * 12)) / columns;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: metrics
              .map(
                (metric) =>
                    SizedBox(width: width, child: _buildMetricCard(metric)),
              )
              .toList(growable: false),
        );
      },
    );
  }

  Widget _buildMetricCard(Map<String, dynamic> metric) {
    final key = metric['chave'] as String? ?? '';
    final color = _metricColor(key);
    final configuredDestination = metric['destino'] as String?;
    final destination =
        configuredDestination ??
        (_effectiveRole == UserRole.technician && key == 'encerrados'
            ? 'fila'
            : null);
    return InkWell(
      onTap: destination == null ? null : () => _openMetric(destination, key),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        height: 138,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.appPalette.surfaceContainerLow,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: context.appPalette.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(_metricIcon(key), color: color, size: 20),
                const Spacer(),
                if (destination != null)
                  Icon(
                    Icons.north_east_rounded,
                    color: context.appPalette.textSecondary,
                    size: 15,
                  ),
              ],
            ),
            Text(
              '${metric['valor'] ?? 0}',
              style: GoogleFonts.sora(
                color: color,
                fontSize: 31,
                fontWeight: FontWeight.w700,
                height: 1,
              ),
            ),
            Text(
              metric['rotulo'] as String? ?? 'Indicador',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.appTextStyles.screenSubtitle,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDistributions(bool desktop) {
    final status = _statusDistribution();
    final areas = _list('por_area');
    final left = _distributionCard(
      title: 'Chamados por status',
      icon: Icons.donut_small_outlined,
      items: status,
      labelFor: (item) => _statusLabel(item['estado'] as String?),
      colorFor: (item) => _statusColor(item['estado'] as String?),
    );
    final right = _distributionCard(
      title: 'Volume por área',
      icon: Icons.account_tree_outlined,
      items: areas,
      labelFor: (item) => item['nome'] as String? ?? 'Área',
      colorFor: (_) => context.appPalette.brandTitle,
    );
    if (!desktop) {
      return Column(children: [left, const SizedBox(height: 14), right]);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: left),
        const SizedBox(width: 14),
        Expanded(child: right),
      ],
    );
  }

  Widget _distributionCard({
    required String title,
    required IconData icon,
    required List<Map<String, dynamic>> items,
    required String Function(Map<String, dynamic>) labelFor,
    required Color Function(Map<String, dynamic>) colorFor,
  }) {
    final maxValue = items.fold<int>(0, (current, item) {
      final total = (item['total'] as num? ?? 0).toInt();
      return total > current ? total : current;
    });
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.appPalette.surfaceContainerLow,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: context.appPalette.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, color: context.appPalette.brandTitle, size: 20),
              const SizedBox(width: 8),
              Text(
                title,
                style: context.appTextStyles.screenTitle.copyWith(fontSize: 16),
              ),
            ],
          ),
          const SizedBox(height: 17),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'Sem dados nos últimos $_periodDays dias.',
                textAlign: TextAlign.center,
                style: context.appTextStyles.screenSubtitle,
              ),
            )
          else
            ...items.take(6).map((item) {
              final total = (item['total'] as num? ?? 0).toInt();
              final color = colorFor(item);
              final fraction = maxValue == 0 ? 0.0 : total / maxValue;
              return Padding(
                padding: const EdgeInsets.only(bottom: 13),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            labelFor(item),
                            style: context.appTextStyles.screenSubtitle,
                          ),
                        ),
                        Text(
                          '$total',
                          style: context.appTextStyles.fieldLabel.copyWith(
                            color: color,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: fraction,
                        minHeight: 6,
                        color: color,
                        backgroundColor: context.appPalette.surfaceContainer,
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildRecentSection() {
    final tickets = _list('recentes');
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.appPalette.surfaceContainerLow,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: context.appPalette.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.history_rounded,
                color: context.appPalette.brandTitle,
                size: 21,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Atividade recente',
                  style: context.appTextStyles.screenTitle.copyWith(
                    fontSize: 17,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => _openTickets(queueMode: _canAccessQueue),
                child: const Text('VER TODOS'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (tickets.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Text(
                'Nenhum chamado disponível para esta visão.',
                textAlign: TextAlign.center,
                style: context.appTextStyles.screenSubtitle,
              ),
            )
          else
            ...tickets.map(_recentTicketTile),
        ],
      ),
    );
  }

  Widget _recentTicketTile(Map<String, dynamic> ticket) {
    final status = ticket['estado'] as String?;
    return InkWell(
      onTap: () => _openRecentTicket(ticket),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: context.appPalette.surfaceContainer,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: context.appPalette.cardBorder),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: _statusColor(status).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                _statusIcon(status),
                color: _statusColor(status),
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ticket['titulo'] as String? ?? 'Chamado',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.appTextStyles.fieldLabel,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _canAccessQueue
                        ? '${ticket['area_nome'] ?? 'Área'} • ${ticket['requerente_nome'] ?? 'Requerente'}'
                        : '${ticket['area_nome'] ?? 'Área'} • ${_statusLabel(status)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.appTextStyles.screenSubtitle,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _statusBadge(status),
                const SizedBox(height: 5),
                Text(
                  _relativeDate(ticket['ultima_atividade_em']),
                  style: GoogleFonts.inter(
                    color: context.appPalette.textSecondary,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusBadge(String? status) {
    final color = _statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        _statusLabel(status),
        style: GoogleFonts.inter(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildLoadError() {
    return Container(
      margin: const EdgeInsets.only(top: 80),
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: context.appPalette.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.appPalette.cardBorder),
      ),
      child: Column(
        children: [
          Icon(
            Icons.query_stats_rounded,
            color: context.appPalette.textSecondary,
            size: 42,
          ),
          const SizedBox(height: 12),
          Text(
            _loadError ?? 'Dashboard indisponível.',
            textAlign: TextAlign.center,
            style: context.appTextStyles.screenSubtitle,
          ),
          if (BackendConfig.isConfigured) ...[
            const SizedBox(height: 10),
            TextButton(
              onPressed: _loadDashboard,
              child: const Text('TENTAR NOVAMENTE'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInlineError() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: context.appPalette.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: context.appPalette.error.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.cloud_off_rounded,
            color: context.appPalette.error,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _loadError!,
              style: context.appTextStyles.screenSubtitle,
            ),
          ),
          TextButton(
            onPressed: _loading ? null : _loadDashboard,
            child: const Text('REPETIR'),
          ),
        ],
      ),
    );
  }

  Color _metricColor(String key) => switch (key) {
    'solucionado' => _warningColor,
    'encerrados' || 'encerrados_ia' => context.appPalette.success,
    'usuarios_pendentes' => context.appPalette.error,
    'tecnicos_ativos' || 'atribuidos' => context.appPalette.link,
    _ => context.appPalette.brandTitle,
  };

  IconData _metricIcon(String key) => switch (key) {
    'solucionado' => Icons.fact_check_outlined,
    'encerrados' => Icons.task_alt_rounded,
    'encerrados_ia' => Icons.smart_toy_outlined,
    'usuarios_pendentes' => Icons.person_add_alt_1_rounded,
    'tecnicos_ativos' => Icons.engineering_outlined,
    'atribuidos' => Icons.assignment_ind_outlined,
    'fila' => Icons.view_list_rounded,
    _ => Icons.folder_open_rounded,
  };

  Color _statusColor(String? status) =>
      switch (TicketStatus.fromDatabase(status)) {
        TicketStatus.closed => context.appPalette.success,
        TicketStatus.solved => _warningColor,
        TicketStatus.inProgress => context.appPalette.link,
        TicketStatus.newTicket => context.appPalette.error,
      };

  Color get _warningColor => Theme.of(context).brightness == Brightness.light
      ? const Color(0xFF7A5700)
      : const Color(0xFFFFD166);

  IconData _statusIcon(String? status) =>
      switch (TicketStatus.fromDatabase(status)) {
        TicketStatus.closed => Icons.check_circle_outline_rounded,
        TicketStatus.solved => Icons.fact_check_outlined,
        TicketStatus.inProgress => Icons.support_agent_rounded,
        TicketStatus.newTicket => Icons.fiber_new_rounded,
      };

  String _statusLabel(String? status) =>
      TicketStatus.fromDatabase(status).label;

  String _relativeDate(dynamic value) {
    final date = value is String ? DateTime.tryParse(value)?.toLocal() : null;
    if (date == null) return '';
    final difference = DateTime.now().difference(date);
    if (difference.inMinutes < 1) return 'Agora';
    if (difference.inHours < 1) return '${difference.inMinutes} min';
    if (difference.inDays < 1) return '${difference.inHours} h';
    if (difference.inDays < 30) return '${difference.inDays} d';
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month';
  }
}
