import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend_config.dart';
import '../../core/backend/onsupport_repository.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/models/queue_filter.dart';
import '../../core/models/ticket_status.dart';
import '../../core/theme/app_palette.dart';
import '../../widgets/app_bottom_nav_bar.dart';
import '../../widgets/app_brand.dart';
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
      automaticallyImplyLeading: false,
      title: const AppBrandTitle(),
      actions: [
        IconButton(
          tooltip: 'Atualizar dashboard',
          onPressed: _loading ? null : _loadDashboard,
          icon: const Icon(Icons.refresh_rounded),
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
            Semantics(
              header: true,
              child: Text(
                'Olá, $firstName!',
                style: context.appTextStyles.screenTitle.copyWith(
                  fontSize: AppTypeScale.headingLarge,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(subtitle, style: context.appTextStyles.screenSubtitle),
          ],
        );
        final periods = Wrap(
          spacing: 6,
          children: [7, 30, 90]
              .map(
                (days) => ChoiceChip(
                  label: Text('$days dias'),
                  showCheckmark: false,
                  selected: _periodDays == days,
                  onSelected: _loading ? null : (_) => _selectPeriod(days),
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
        primary: true,
        onTap: _openTriage,
      ),
      _quickAction(
        title: 'Meus tickets',
        subtitle: 'Consulte todos os seus chamados ativos.',
        icon: Icons.confirmation_number_outlined,
        onTap: _openTickets,
      ),
      if (_canAccessQueue)
        _quickAction(
          title: 'Fila de atendimento',
          subtitle: _isAdmin
              ? 'Acompanhe todos os chamados ativos da empresa.'
              : 'Veja os chamados das suas áreas de atuação.',
          icon: Icons.inbox_outlined,
          onTap: () => _openTickets(queueMode: true),
        ),
      if (_isAdmin)
        _quickAction(
          title: 'Gerenciar usuários',
          subtitle: 'Revise acessos, papéis e áreas da equipe.',
          icon: Icons.manage_accounts_outlined,
          onTap: _openUsers,
        ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = desktop ? 2 : 1;
        final width = columns == 1
            ? constraints.maxWidth
            : (constraints.maxWidth - 12) / 2;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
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
    required VoidCallback onTap,
    bool primary = false,
  }) {
    final palette = context.appPalette;
    final accent = primary ? palette.primary : palette.textSecondary;
    return Material(
      color: primary ? palette.primarySoft : palette.cardBackground,
      shape: RoundedRectangleBorder(
        borderRadius: AppSpacing.borderRadiusCard,
        side: BorderSide(
          color: primary
              ? palette.primary.withValues(alpha: 0.45)
              : palette.cardBorder,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: AppSpacing.borderRadiusCard,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: primary ? palette.primary : palette.surfaceContainer,
                  borderRadius: AppSpacing.borderRadiusControl,
                ),
                child: Icon(
                  icon,
                  size: 20,
                  color: primary ? palette.onPrimary : palette.textLabel,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppFonts.sans(
                        fontSize: AppTypeScale.body,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(subtitle, style: context.appTextStyles.screenSubtitle),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: accent),
            ],
          ),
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
    final palette = context.appPalette;
    final key = metric['chave'] as String? ?? '';
    final color = _metricColor(key);
    final configuredDestination = metric['destino'] as String?;
    final destination =
        configuredDestination ??
        (_effectiveRole == UserRole.technician && key == 'encerrados'
            ? 'fila'
            : null);
    final label = metric['rotulo'] as String? ?? 'Indicador';
    return Semantics(
      button: destination != null,
      label: '$label: ${metric['valor'] ?? 0}',
      excludeSemantics: true,
      child: Material(
        color: palette.cardBackground,
        shape: RoundedRectangleBorder(
          borderRadius: AppSpacing.borderRadiusCard,
          side: BorderSide(color: palette.cardBorder),
        ),
        child: InkWell(
          onTap: destination == null
              ? null
              : () => _openMetric(destination, key),
          borderRadius: AppSpacing.borderRadiusCard,
          child: Container(
            height: 120,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(_metricIcon(key), color: color, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.appTextStyles.caption.copyWith(
                          color: palette.textLabel,
                        ),
                      ),
                    ),
                    if (destination != null)
                      Icon(
                        Icons.north_east_rounded,
                        color: palette.textSecondary,
                        size: 15,
                      ),
                  ],
                ),
                Text(
                  '${metric['valor'] ?? 0}',
                  style: AppFonts.sans(
                    color: palette.textPrimary,
                    fontSize: AppTypeScale.display,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.8,
                    height: 1,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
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
      colorFor: (_) => context.appPalette.primary,
    );
    if (!desktop) {
      return Column(children: [left, const SizedBox(height: 12), right]);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: left),
        const SizedBox(width: 12),
        Expanded(child: right),
      ],
    );
  }

  Widget _panel({required Widget child, EdgeInsets? padding}) {
    return Container(
      padding: padding ?? const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.appPalette.cardBackground,
        borderRadius: AppSpacing.borderRadiusCard,
        border: Border.all(color: context.appPalette.cardBorder),
      ),
      child: child,
    );
  }

  Widget _panelTitle(IconData icon, String title, {Widget? trailing}) {
    final palette = context.appPalette;
    return Row(
      children: [
        Icon(icon, color: palette.textSecondary, size: 18),
        const SizedBox(width: 8),
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: AppFonts.sans(
                fontSize: AppTypeScale.body,
                fontWeight: FontWeight.w700,
                color: palette.textPrimary,
              ),
            ),
          ),
        ),
        ?trailing,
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
    final palette = context.appPalette;
    final maxValue = items.fold<int>(0, (current, item) {
      final total = (item['total'] as num? ?? 0).toInt();
      return total > current ? total : current;
    });
    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _panelTitle(icon, title),
          const SizedBox(height: 18),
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
                padding: const EdgeInsets.only(bottom: 14),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            labelFor(item),
                            style: context.appTextStyles.body.copyWith(
                              color: palette.textLabel,
                            ),
                          ),
                        ),
                        Text(
                          '$total',
                          style: AppFonts.sans(
                            fontSize: AppTypeScale.bodySmall,
                            fontWeight: FontWeight.w700,
                            color: palette.textPrimary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: AppSpacing.borderRadiusFull,
                      child: LinearProgressIndicator(
                        value: fraction,
                        minHeight: 6,
                        color: color,
                        backgroundColor: palette.surfaceContainer,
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
    return _panel(
      padding: const EdgeInsets.fromLTRB(18, 14, 10, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _panelTitle(
            Icons.history_rounded,
            'Atividade recente',
            trailing: TextButton(
              onPressed: () => _openTickets(queueMode: _canAccessQueue),
              child: const Text('Ver todos'),
            ),
          ),
          const SizedBox(height: 6),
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
            for (var i = 0; i < tickets.length; i++) ...[
              if (i > 0) const Divider(),
              _recentTicketTile(tickets[i]),
            ],
        ],
      ),
    );
  }

  Widget _recentTicketTile(Map<String, dynamic> ticket) {
    final palette = context.appPalette;
    final status = ticket['estado'] as String?;
    return InkWell(
      onTap: () => _openRecentTicket(ticket),
      borderRadius: AppSpacing.borderRadiusControl,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 12, 8, 12),
        child: Row(
          children: [
            Icon(_statusIcon(status), color: _statusColor(status), size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ticket['titulo'] as String? ?? 'Chamado',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.sans(
                      fontSize: AppTypeScale.bodySmall,
                      fontWeight: FontWeight.w600,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _canAccessQueue
                        ? '${ticket['area_nome'] ?? 'Área'} • ${ticket['requerente_nome'] ?? 'Requerente'}'
                        : '${ticket['area_nome'] ?? 'Área'} • ${_statusLabel(status)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.appTextStyles.caption,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _statusBadge(status),
                const SizedBox(height: 4),
                Text(
                  _relativeDate(ticket['ultima_atividade_em']),
                  style: context.appTextStyles.caption,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusBadge(String? status) =>
      AppStatusBadge(status: TicketStatus.fromDatabase(status));

  Widget _buildLoadError() {
    return Padding(
      padding: const EdgeInsets.only(top: 80),
      child: _panel(
        padding: const EdgeInsets.all(28),
        child: Column(
          children: [
            Icon(
              Icons.query_stats_rounded,
              color: context.appPalette.textSecondary,
              size: 40,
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
                child: const Text('Tentar novamente'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildInlineError() {
    final palette = context.appPalette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: palette.error.withValues(alpha: 0.08),
        borderRadius: AppSpacing.borderRadiusCard,
        border: Border.all(color: palette.error.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.cloud_off_rounded, color: palette.error, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _loadError!,
              style: context.appTextStyles.screenSubtitle,
            ),
          ),
          TextButton(
            onPressed: _loading ? null : _loadDashboard,
            child: const Text('Repetir'),
          ),
        ],
      ),
    );
  }

  Color _metricColor(String key) => switch (key) {
    'solucionado' => context.appPalette.statusSolved,
    'encerrados' || 'encerrados_ia' => context.appPalette.statusClosed,
    'usuarios_pendentes' => context.appPalette.warning,
    'atribuidos' => context.appPalette.statusProgress,
    'tecnicos_ativos' => context.appPalette.link,
    _ => context.appPalette.statusNew,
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
      context.appPalette.statusColor(TicketStatus.fromDatabase(status));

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
