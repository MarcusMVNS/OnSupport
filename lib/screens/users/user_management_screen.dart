import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend_action.dart';
import '../../core/backend/backend_config.dart';
import '../../core/backend/onsupport_repository.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/constants/support_areas.dart';
import '../../core/theme/app_palette.dart';
import '../../widgets/app_bottom_nav_bar.dart';
import '../profile/profile_screen.dart';
import '../projects/projects_screen.dart';
import '../tickets/tickets_screen.dart';

class UserManagementScreen extends StatefulWidget {
  const UserManagementScreen({super.key});

  @override
  State<UserManagementScreen> createState() => _UserManagementScreenState();
}

class _UserManagementScreenState extends State<UserManagementScreen>
    with BackendAction<UserManagementScreen> {
  final TextEditingController _searchController = TextEditingController();
  final List<String> _filters = [
    'Todos',
    'Pendentes',
    'Super-admins',
    'Técnicos',
    'Requerentes',
  ];

  List<Map<String, dynamic>> _members = [];
  List<Map<String, dynamic>> _supportAreaCatalog = SupportAreas.values
      .map(
        (code) => <String, dynamic>{
          'codigo': code,
          'nome': SupportAreas.label(code),
        },
      )
      .toList(growable: false);
  String _selectedFilter = 'Todos';
  String? _loadError;
  bool _loading = BackendConfig.isConfigured;
  final int _currentNavIndex = 4;

  @override
  void initState() {
    super.initState();
    if (BackendConfig.isConfigured) {
      _loadMembers();
    } else {
      _loadError = 'Configure o Supabase para carregar os usuários.';
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadMembers() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final repository = OnSupportRepository(Supabase.instance.client);
      final results = await Future.wait([
        repository.listMembers(),
        repository.listSupportAreas(),
      ]);
      if (mounted) {
        setState(() {
          _members = results[0];
          _supportAreaCatalog = results[1];
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _loadError = 'Não foi possível carregar os usuários.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Map<String, dynamic>> get _visibleMembers {
    final query = _searchController.text.trim().toLowerCase();
    return _members.where((member) {
      final name = (member['nome_completo'] as String? ?? '').toLowerCase();
      final email = (member['email'] as String? ?? '').toLowerCase();
      final role = member['papel'];
      final status = member['estado'];
      final matchesQuery =
          query.isEmpty || name.contains(query) || email.contains(query);
      final matchesFilter = switch (_selectedFilter) {
        'Pendentes' => status == 'pendente',
        'Super-admins' => role == 'super_admin',
        'Técnicos' => role == 'tecnico',
        'Requerentes' => role == 'requerente',
        _ => true,
      };
      return matchesQuery && matchesFilter;
    }).toList();
  }

  Future<void> _review(
    Map<String, dynamic> member, {
    required String status,
    required String role,
    List<String> supportAreas = const [],
  }) async {
    await runBackendAction((repository) async {
      await repository.reviewMember(
        memberId: member['id'] as String,
        status: status,
        role: role,
        supportAreas: supportAreas,
      );
      await _loadMembers();
      if (mounted) showBackendSuccess('Acesso do usuário atualizado.');
    });
  }

  Future<void> _chooseRole(Map<String, dynamic> member) async {
    final selectedRole = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: context.appPalette.cardBackground,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Alterar tipo de acesso',
                style: context.appTextStyles.screenTitle,
              ),
              const SizedBox(height: 8),
              _roleOption(
                context,
                'requerente',
                'Requerente',
                Icons.person_outline,
              ),
              _roleOption(
                context,
                'tecnico',
                'Técnico',
                Icons.engineering_outlined,
              ),
              _roleOption(
                context,
                'super_admin',
                'Super-admin',
                Icons.admin_panel_settings_outlined,
              ),
            ],
          ),
        ),
      ),
    );
    if (selectedRole == null || !mounted) return;
    List<String> selectedAreas = const [];
    if (selectedRole == 'tecnico') {
      final result = await _selectSupportAreas(
        currentAreas: _memberAreas(member),
      );
      if (result == null || !mounted) return;
      selectedAreas = result;
    }
    await _review(
      member,
      status: member['estado'] == 'pendente'
          ? 'ativo'
          : member['estado'] as String,
      role: selectedRole,
      supportAreas: selectedAreas,
    );
  }

  Future<List<String>?> _selectSupportAreas({
    required List<String> currentAreas,
  }) {
    final selected = currentAreas.toSet();
    return showModalBottomSheet<List<String>>(
      context: context,
      backgroundColor: context.appPalette.cardBackground,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => SafeArea(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 620),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
              child: Column(
                children: [
                  Text(
                    'Áreas de atuação do técnico',
                    style: context.appTextStyles.screenTitle,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Selecione todas as filas que este técnico poderá atender.',
                    style: context.appTextStyles.screenSubtitle,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: ListView(
                      children: _supportAreaCatalog
                          .map((area) {
                            final code = area['codigo'] as String;
                            final checked = selected.contains(code);
                            return CheckboxListTile(
                              value: checked,
                              activeColor: context.appPalette.primary,
                              checkColor: Colors.white,
                              title: Text(
                                area['nome'] as String? ?? code,
                                style: context.appTextStyles.inputText,
                              ),
                              onChanged: (value) => setModalState(() {
                                if (value == true) {
                                  selected.add(code);
                                } else {
                                  selected.remove(code);
                                }
                              }),
                            );
                          })
                          .toList(growable: false),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('CANCELAR'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: selected.isEmpty
                              ? null
                              : () => Navigator.pop(
                                  context,
                                  _supportAreaCatalog
                                      .map((area) => area['codigo'])
                                      .whereType<String>()
                                      .where(selected.contains)
                                      .toList(growable: false),
                                ),
                          child: const Text('SALVAR ÁREAS'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<String> _memberAreas(Map<String, dynamic> member) {
    final relations = member['tecnicos_areas'] as List<dynamic>? ?? const [];
    return relations
        .whereType<Map>()
        .map((relation) => relation['area_codigo'])
        .whereType<String>()
        .toList(growable: false);
  }

  String _supportAreaLabel(String code) {
    for (final area in _supportAreaCatalog) {
      if (area['codigo'] == code) return area['nome'] as String? ?? code;
    }
    return SupportAreas.label(code);
  }

  Future<void> _chooseAreas(Map<String, dynamic> member) async {
    final areas = await _selectSupportAreas(currentAreas: _memberAreas(member));
    if (areas == null || !mounted) return;
    await _review(
      member,
      status: member['estado'] == 'pendente'
          ? 'ativo'
          : member['estado'] as String,
      role: 'tecnico',
      supportAreas: areas,
    );
  }

  Future<void> _approve(Map<String, dynamic> member) async {
    final role = member['papel'] as String;
    final areas = _memberAreas(member);
    if (role == 'tecnico' && areas.isEmpty) {
      await _chooseAreas(member);
      return;
    }
    await _review(member, status: 'ativo', role: role, supportAreas: areas);
  }

  Widget _roleOption(
    BuildContext context,
    String value,
    String label,
    IconData icon,
  ) {
    return ListTile(
      leading: Icon(icon, color: context.appPalette.brandTitle),
      title: Text(label, style: context.appTextStyles.inputText),
      trailing: Icon(
        Icons.chevron_right,
        color: context.appPalette.textSecondary,
      ),
      onTap: () => Navigator.pop(context, value),
    );
  }

  @override
  Widget build(BuildContext context) {
    final members = _visibleMembers;
    final navigation = AppBottomNavBar(
      showCompanyTab: true,
      showQueueTab: true,
      showProjectsTab: true,
      currentIndex: _currentNavIndex,
      onTap: (index) {
        if (index == _currentNavIndex && Navigator.canPop(context)) {
          Navigator.pop(context);
        } else if (index == 0) {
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
        } else if (index == 5) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  const ProjectsScreen(isAdmin: true, canAccessQueue: true),
            ),
          );
        }
      },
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
            onRefresh: _loadMembers,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 900),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Gestão de Usuários',
                          style: context.appTextStyles.screenTitle.copyWith(
                            fontSize: 24,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Gerencie acessos e permissões no sistema.',
                          style: context.appTextStyles.screenSubtitle,
                        ),
                        const SizedBox(height: 18),
                        _buildSearchBar(),
                        const SizedBox(height: 14),
                        _buildFilterChips(),
                        const SizedBox(height: 24),
                        if (_loading)
                          Center(child: CircularProgressIndicator())
                        else if (_loadError != null)
                          _buildMessage(_loadError!, retry: _loadMembers)
                        else if (members.isEmpty)
                          _buildMessage('Nenhum usuário encontrado.')
                        else
                          ...members.map(_buildMemberCard),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildTopAppBar() {
    return AppBar(
      backgroundColor: context.appPalette.surface,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'OnSupport',
            style: context.appTextStyles.brandLogo.copyWith(fontSize: 18),
          ),
          Text(
            'CENTRO DE COMANDO',
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.6,
              color: context.appPalette.brandTitle.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: 'Atualizar',
          onPressed: _loading ? null : _loadMembers,
          icon: Icon(Icons.refresh_rounded),
        ),
      ],
    );
  }

  Widget _buildSearchBar() {
    return TextField(
      controller: _searchController,
      onChanged: (_) => setState(() {}),
      style: context.appTextStyles.inputText,
      decoration: InputDecoration(
        hintText: 'Buscar por nome ou e-mail...',
        hintStyle: context.appTextStyles.inputPlaceholder,
        prefixIcon: Icon(
          Icons.search_rounded,
          color: context.appPalette.textSecondary,
        ),
        filled: true,
        fillColor: context.appPalette.cardBackground,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Widget _buildFilterChips() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: _filters.map((filter) {
          final selected = _selectedFilter == filter;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(filter),
              selected: selected,
              onSelected: (_) => setState(() => _selectedFilter = filter),
              selectedColor: context.appPalette.primary.withValues(alpha: 0.25),
              backgroundColor: context.appPalette.cardBackground,
              labelStyle: TextStyle(
                color: selected
                    ? context.appPalette.brandTitle
                    : context.appPalette.textSecondary,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
              side: BorderSide(
                color: selected
                    ? context.appPalette.primary
                    : context.appPalette.cardBorder,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildMessage(String message, {VoidCallback? retry}) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: context.appPalette.cardBackground,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.appPalette.cardBorder),
      ),
      child: Column(
        children: [
          Text(message, style: context.appTextStyles.screenSubtitle),
          if (retry != null) ...[
            const SizedBox(height: 10),
            TextButton(onPressed: retry, child: const Text('TENTAR NOVAMENTE')),
          ],
        ],
      ),
    );
  }

  Widget _buildMemberCard(Map<String, dynamic> member) {
    final status = member['estado'] as String;
    final role = member['papel'] as String;
    final pending = status == 'pendente';
    final blocked = status == 'bloqueado' || status == 'rejeitado';
    final name = member['nome_completo'] as String? ?? 'Usuário';
    final email = member['email'] as String? ?? 'E-mail indisponível';
    final supportAreas = _memberAreas(member);
    final initials = name
        .split(' ')
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();

    return Card(
      color: context.appPalette.cardBackground,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: pending
              ? context.appPalette.error
              : context.appPalette.cardBorder,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: context.appPalette.surfaceContainer,
                  child: Text(
                    initials,
                    style: TextStyle(color: context.appPalette.textPrimary),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: context.appTextStyles.screenTitle.copyWith(
                          fontSize: 16,
                        ),
                      ),
                      Text(email, style: context.appTextStyles.screenSubtitle),
                    ],
                  ),
                ),
                if (!pending)
                  PopupMenuButton<String>(
                    tooltip: 'Gerenciar acesso',
                    onSelected: (value) {
                      if (value == 'papel') {
                        _chooseRole(member);
                      } else if (value == 'area') {
                        _chooseAreas(member);
                      } else if (value == 'ativo' &&
                          role == 'tecnico' &&
                          supportAreas.isEmpty) {
                        _chooseAreas(member);
                      } else {
                        _review(
                          member,
                          status: value,
                          role: role,
                          supportAreas: supportAreas,
                        );
                      }
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: 'papel',
                        child: Text('Alterar tipo de acesso'),
                      ),
                      if (role == 'tecnico')
                        const PopupMenuItem(
                          value: 'area',
                          child: Text('Alterar áreas de atuação'),
                        ),
                      PopupMenuItem(
                        value: blocked ? 'ativo' : 'bloqueado',
                        child: Text(
                          blocked ? 'Reativar usuário' : 'Bloquear usuário',
                        ),
                      ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              children: [
                _badge(_roleLabel(role), context.appPalette.brandTitle),
                if (role == 'tecnico')
                  ...supportAreas.map(
                    (area) => _badge(
                      _supportAreaLabel(area),
                      context.appPalette.link,
                    ),
                  ),
                _badge(
                  _statusLabel(status),
                  blocked
                      ? context.appPalette.error
                      : context.appPalette.success,
                ),
              ],
            ),
            if (pending) ...[
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: isSubmitting
                        ? null
                        : () => _review(
                            member,
                            status: 'rejeitado',
                            role: role,
                            supportAreas: supportAreas,
                          ),
                    child: const Text('RECUSAR'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: isSubmitting ? null : () => _approve(member),
                    icon: Icon(Icons.check_rounded, size: 18),
                    label: const Text('APROVAR'),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Alterar tipo antes de aprovar',
                    onPressed: isSubmitting ? null : () => _chooseRole(member),
                    icon: Icon(Icons.manage_accounts_outlined),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _badge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  String _roleLabel(String role) => switch (role) {
    'super_admin' => 'Super-admin',
    'tecnico' => 'Técnico',
    _ => 'Requerente',
  };

  String _statusLabel(String status) => switch (status) {
    'ativo' => 'Ativo',
    'bloqueado' => 'Bloqueado',
    'rejeitado' => 'Rejeitado',
    _ => 'Pendente',
  };
}
