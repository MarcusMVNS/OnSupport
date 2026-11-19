import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend_config.dart';
import '../../core/backend/onsupport_repository.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/models/project.dart';
import '../../core/theme/app_palette.dart';
import '../../widgets/app_bottom_nav_bar.dart';
import '../../widgets/app_notification.dart';
import '../../widgets/app_top_bar.dart';
import '../company/company_settings_screen.dart';
import '../profile/profile_screen.dart';
import '../tickets/tickets_screen.dart';
import 'project_form_screen.dart';
import 'project_kanban_screen.dart';

class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({
    super.key,
    this.isAdmin = false,
    this.canAccessQueue = false,
  });

  final bool isAdmin;
  final bool canAccessQueue;

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  static const int _currentNavIndex = 5;

  List<ProjectItem> _projects = const [];
  bool _loading = BackendConfig.isConfigured;
  String? _loadError;

  OnSupportRepository get _repository =>
      OnSupportRepository(Supabase.instance.client);

  @override
  void initState() {
    super.initState();
    if (BackendConfig.isConfigured) {
      _loadProjects();
    } else {
      _loadError = 'Configure o Supabase para carregar os projetos.';
    }
  }

  Future<void> _loadProjects() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final projects = await _repository.listProjects();
      if (!mounted) return;
      setState(() => _projects = projects);
    } catch (_) {
      if (mounted) {
        setState(() => _loadError = 'Não foi possível carregar os projetos.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openProjectForm([ProjectItem? project]) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        builder: (_) =>
            ProjectFormScreen(project: project, isAdmin: widget.isAdmin),
      ),
    );
    if (saved == true && mounted) {
      AppNotification.success(
        context,
        project == null
            ? 'Projeto criado com sucesso.'
            : 'Projeto atualizado com sucesso.',
      );
      await _loadProjects();
    }
  }

  Future<void> _openProjectBoard(ProjectItem project) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ProjectKanbanScreen(project: project),
      ),
    );
    if (mounted && BackendConfig.isConfigured) await _loadProjects();
  }

  void _handleNavTap(int index) {
    if (index == _currentNavIndex) return;
    if (index == 0) {
      Navigator.popUntil(context, (route) => route.isFirst);
    } else if (index == 1 || (index == 2 && widget.canAccessQueue)) {
      Navigator.pushReplacement<void, void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) => TicketsScreen(
            isAdmin: widget.isAdmin,
            canAccessQueue: widget.canAccessQueue,
            queueMode: index == 2,
          ),
        ),
      );
    } else if (index == 3) {
      Navigator.pushReplacement<void, void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ProfileScreen(
            isAdmin: widget.isAdmin,
            canAccessQueue: widget.canAccessQueue,
          ),
        ),
      );
    } else if (index == 4 && widget.isAdmin) {
      Navigator.pushReplacement<void, void>(
        context,
        MaterialPageRoute<void>(builder: (_) => const CompanySettingsScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.sizeOf(context).width > 768;
    final navigation = AppBottomNavBar(
      currentIndex: _currentNavIndex,
      showCompanyTab: widget.isAdmin,
      showQueueTab: widget.canAccessQueue,
      showProjectsTab: true,
      onTap: _handleNavTap,
    );
    return Scaffold(
      backgroundColor: context.appPalette.background,
      appBar: const AppTopBar(),
      bottomNavigationBar: navigation,
      floatingActionButton: widget.isAdmin && !isDesktop
          ? FloatingActionButton(
              tooltip: 'Criar projeto',
              onPressed: () => _openProjectForm(),
              backgroundColor: context.appPalette.primary,
              foregroundColor: Colors.white,
              child: const Icon(Icons.add_rounded),
            )
          : null,
      body: AppBottomNavBar.frame(
        context,
        navigation,
        SafeArea(
          child: RefreshIndicator(
            onRefresh: _loadProjects,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop
                    ? AppSpacing.marginDesktop
                    : AppSpacing.marginMobile,
                vertical: 24,
              ),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 980),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildHeader(isDesktop),
                        const SizedBox(height: 22),
                        _buildContent(),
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

  Widget _buildHeader(bool isDesktop) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Projetos', style: context.appTextStyles.screenTitle),
              const SizedBox(height: 5),
              Text(
                widget.isAdmin
                    ? 'Cadastre projetos e organize os participantes por área de atuação.'
                    : 'Consulte os projetos dos quais você participa.',
                style: context.appTextStyles.screenSubtitle,
              ),
            ],
          ),
        ),
        if (widget.isAdmin && isDesktop) ...[
          const SizedBox(width: 16),
          FilledButton.icon(
            onPressed: () => _openProjectForm(),
            icon: const Icon(Icons.add_rounded, size: 19),
            label: const Text('NOVO PROJETO'),
          ),
        ],
      ],
    );
  }

  Widget _buildContent() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.only(top: 80),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_loadError != null) {
      return _ProjectStateCard(
        icon: Icons.error_outline_rounded,
        title: _loadError!,
        actionLabel: BackendConfig.isConfigured ? 'Tentar novamente' : null,
        onAction: BackendConfig.isConfigured ? _loadProjects : null,
      );
    }
    if (_projects.isEmpty) {
      return _ProjectStateCard(
        icon: Icons.folder_open_rounded,
        title: widget.isAdmin
            ? 'Nenhum projeto cadastrado.'
            : 'Você ainda não participa de nenhum projeto.',
        subtitle: widget.isAdmin
            ? 'Crie o primeiro projeto para começar a organizar a equipe.'
            : 'Quando você for incluído em um projeto, ele aparecerá aqui.',
        actionLabel: widget.isAdmin ? 'Criar projeto' : null,
        onAction: widget.isAdmin ? () => _openProjectForm() : null,
      );
    }
    return Column(
      children: _projects
          .map(
            (project) => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _ProjectCard(
                project: project,
                onTap: () => _openProjectBoard(project),
                onEdit: widget.isAdmin && project.canEdit
                    ? () => _openProjectForm(project)
                    : null,
              ),
            ),
          )
          .toList(growable: false),
    );
  }
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({required this.project, required this.onTap, this.onEdit});

  final ProjectItem project;
  final VoidCallback onTap;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final palette = context.appPalette;
    return Material(
      color: palette.cardBackground,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: palette.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: palette.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.folder_copy_rounded,
                      color: palette.brandTitle,
                    ),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          project.description,
                          style: context.appTextStyles.inputText.copyWith(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${project.displayId}  •  ${project.areaName}',
                          style: context.appTextStyles.screenSubtitle,
                        ),
                      ],
                    ),
                  ),
                  if (onEdit != null)
                    IconButton(
                      tooltip: 'Editar projeto',
                      onPressed: onEdit,
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        Icons.edit_outlined,
                        color: palette.textSecondary,
                        size: 20,
                      ),
                    ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: palette.textSecondary,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                project.details,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: context.appTextStyles.screenSubtitle.copyWith(
                  color: palette.textLabel,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  _ProjectMeta(
                    icon: Icons.calendar_today_outlined,
                    label:
                        '${_formatDate(project.startDate)} a ${_formatDate(project.endDate)}',
                  ),
                  _ProjectMeta(
                    icon: Icons.groups_2_outlined,
                    label: project.participants.isEmpty
                        ? 'Sem participantes'
                        : '${project.participants.length} ${project.participants.length == 1 ? 'participante' : 'participantes'}',
                  ),
                  _ProjectMeta(
                    icon: project.isClosed
                        ? Icons.lock_outline_rounded
                        : Icons.play_circle_outline_rounded,
                    label: project.status.label,
                  ),
                  if (project.closedAt != null)
                    _ProjectMeta(
                      icon: Icons.lock_clock_outlined,
                      label:
                          'Encerrado em ${_formatDate(project.closedAt!.toLocal())}',
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProjectMeta extends StatelessWidget {
  const _ProjectMeta({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: context.appPalette.surfaceContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: context.appPalette.brandTitle),
          const SizedBox(width: 6),
          Text(
            label,
            style: context.appTextStyles.screenSubtitle.copyWith(fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _ProjectStateCard extends StatelessWidget {
  const _ProjectStateCard({
    required this.icon,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 42),
      decoration: BoxDecoration(
        color: context.appPalette.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.appPalette.cardBorder),
      ),
      child: Column(
        children: [
          Icon(icon, size: 40, color: context.appPalette.brandTitle),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: context.appTextStyles.inputText.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 7),
            Text(
              subtitle!,
              textAlign: TextAlign.center,
              style: context.appTextStyles.screenSubtitle,
            ),
          ],
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 18),
            OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

String _formatDate(DateTime date) {
  String twoDigits(int number) => number.toString().padLeft(2, '0');
  return '${twoDigits(date.day)}/${twoDigits(date.month)}/${date.year}';
}
