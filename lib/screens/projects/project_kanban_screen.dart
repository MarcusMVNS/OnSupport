import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend_action.dart';
import '../../core/backend/backend_config.dart';
import '../../core/backend/onsupport_repository.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/models/project.dart';
import '../../core/session/app_session_controller.dart';
import '../../core/theme/app_palette.dart';
import '../../core/validation/project_validation.dart';
import '../../widgets/app_notification.dart';

class ProjectKanbanScreen extends StatefulWidget {
  const ProjectKanbanScreen({super.key, required this.project});

  final ProjectItem project;

  @override
  State<ProjectKanbanScreen> createState() => _ProjectKanbanScreenState();
}

class _ProjectKanbanScreenState extends State<ProjectKanbanScreen>
    with BackendAction<ProjectKanbanScreen> {
  late ProjectItem _project;
  List<ProjectTask> _tasks = const [];
  final Set<String> _movingTaskIds = {};
  bool _loading = BackendConfig.isConfigured;
  String? _loadError;

  OnSupportRepository get _repository =>
      OnSupportRepository(Supabase.instance.client);

  @override
  void initState() {
    super.initState();
    _project = widget.project;
    if (BackendConfig.isConfigured) {
      _loadTasks();
    } else {
      _loadError = 'Configure o Supabase para carregar o quadro do projeto.';
    }
  }

  Future<void> _loadTasks({bool showLoader = true}) async {
    if (showLoader && mounted) {
      setState(() {
        _loading = true;
        _loadError = null;
      });
    }
    try {
      final tasks = await _repository.listProjectTasks(_project.id);
      if (!mounted) return;
      setState(() {
        _tasks = tasks;
        _loadError = null;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _loadError = 'Não foi possível carregar o quadro do projeto.',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refreshProject() async {
    final projects = await _repository.listProjects();
    for (final project in projects) {
      if (project.id == _project.id) {
        if (mounted) setState(() => _project = project);
        return;
      }
    }
  }

  Future<void> _refreshAll() async {
    if (!BackendConfig.isConfigured) return;
    await _refreshProject();
    await _loadTasks(showLoader: false);
  }

  Future<void> _openCreateTask() async {
    if (_project.isClosed) return;
    final draft = await showDialog<_ProjectTaskDraft>(
      context: context,
      builder: (_) =>
          _CreateProjectTaskDialog(participants: _project.participants),
    );
    if (draft == null || !mounted) return;
    await runBackendAction((repository) async {
      await repository.createProjectTask(
        projectId: _project.id,
        title: draft.title,
        description: draft.description,
        dueAt: draft.dueAt,
        assigneeIds: draft.assigneeIds,
      );
      await _loadTasks(showLoader: false);
      if (mounted) {
        AppNotification.success(context, 'Tarefa criada no quadro do projeto.');
      }
    });
  }

  bool _canDelete(ProjectTask task) {
    if (_project.isClosed) return false;
    final session = AppSessionScope.maybeOf(context);
    final userId =
        session?.profile?['id'] as String? ??
        (BackendConfig.isConfigured
            ? Supabase.instance.client.auth.currentUser?.id
            : null);
    return task.canBeDeletedBy(
      userId: userId,
      isAdmin: session?.isAdmin ?? false,
    );
  }

  Future<void> _openTask(ProjectTask task) async {
    final result = await showDialog<Object>(
      context: context,
      builder: (_) => _ProjectTaskDetailsDialog(
        task: task,
        participants: _project.participants,
        readOnly: _project.isClosed,
        canDelete: _canDelete(task),
      ),
    );
    if (!mounted) return;
    if (result is _DeleteTaskRequest) {
      await _deleteTask(task);
      return;
    }
    if (result is! _ProjectTaskPlanningDraft) return;
    final draft = result;
    await runBackendAction((repository) async {
      await repository.updateProjectTaskPlanning(
        taskId: task.id,
        dueAt: draft.dueAt,
        assigneeIds: draft.assigneeIds,
      );
      await _loadTasks(showLoader: false);
      if (mounted) {
        AppNotification.success(context, 'Planejamento da tarefa atualizado.');
      }
    });
  }

  Future<void> _deleteTask(ProjectTask task) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Excluir tarefa?'),
        content: Text(
          'A tarefa "${task.title}" será excluída junto com o histórico e os '
          'responsáveis. Essa ação não pode ser desfeita.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: dialogContext.appPalette.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.delete_outline_rounded, size: 18),
            label: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await runBackendAction((repository) async {
      await repository.deleteProjectTask(task.id);
      if (mounted) {
        setState(() {
          _tasks = _tasks
              .where((item) => item.id != task.id)
              .toList(growable: false);
        });
      }
      await _loadTasks(showLoader: false);
      if (mounted) AppNotification.success(context, 'Tarefa excluída.');
    });
  }

  Future<void> _closeProject() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Encerrar projeto?'),
        content: const Text(
          'O projeto ficará disponível para consulta, mas não aceitará novas '
          'tarefas ou alterações. Todas as tarefas precisam estar concluídas.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.lock_outline_rounded, size: 18),
            label: const Text('Encerrar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await runBackendAction((repository) async {
      await repository.closeProject(_project.id);
      await _refreshProject();
      if (mounted) {
        AppNotification.success(context, 'Projeto encerrado com sucesso.');
      }
    });
  }

  Future<void> _moveTask(ProjectTask task, ProjectTaskStage targetStage) async {
    if (_project.isClosed ||
        task.stage == targetStage ||
        _movingTaskIds.contains(task.id)) {
      return;
    }
    final index = _tasks.indexWhere((item) => item.id == task.id);
    if (index < 0) return;
    final previousTask = _tasks[index];
    setState(() {
      _movingTaskIds.add(task.id);
      _tasks = List<ProjectTask>.of(_tasks)
        ..[index] = task.copyWithStage(targetStage);
    });

    try {
      await _repository.moveProjectTask(taskId: task.id, stage: targetStage);
      await _loadTasks(showLoader: false);
      if (mounted) {
        AppNotification.success(
          context,
          'Tarefa movida para ${targetStage.label}.',
        );
      }
    } catch (_) {
      if (!mounted) return;
      final currentIndex = _tasks.indexWhere((item) => item.id == task.id);
      setState(() {
        if (currentIndex >= 0) {
          _tasks = List<ProjectTask>.of(_tasks)..[currentIndex] = previousTask;
        }
      });
      AppNotification.error(
        context,
        'Não foi possível mover a tarefa. A alteração foi desfeita.',
      );
    } finally {
      if (mounted) setState(() => _movingTaskIds.remove(task.id));
    }
  }

  List<ProjectTask> _tasksAt(ProjectTaskStage stage) =>
      _tasks.where((task) => task.stage == stage).toList(growable: false);

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.sizeOf(context).width > 768;
    return Scaffold(
      backgroundColor: context.appPalette.background,
      appBar: AppBar(
        backgroundColor: context.appPalette.surface,
        foregroundColor: context.appPalette.textPrimary,
        title: Text(
          'Acompanhamento do projeto',
          style: context.appTextStyles.screenTitle.copyWith(fontSize: 20),
        ),
        actions: [
          IconButton(
            tooltip: 'Atualizar projeto',
            onPressed: BackendConfig.isConfigured && !isSubmitting
                ? _refreshAll
                : null,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 6),
        ],
      ),
      floatingActionButton: !isDesktop && !_project.isClosed
          ? FloatingActionButton.extended(
              onPressed: isSubmitting ? null : _openCreateTask,
              icon: const Icon(Icons.add_task_rounded),
              label: const Text('Nova tarefa'),
            )
          : null,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refreshAll,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.symmetric(
              horizontal: isDesktop
                  ? AppSpacing.marginDesktop
                  : AppSpacing.marginMobile,
              vertical: 22,
            ),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1180),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildProjectSummary(),
                      const SizedBox(height: 22),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Quadro de tarefas',
                                  style: context.appTextStyles.screenTitle
                                      .copyWith(fontSize: 20),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _project.isClosed
                                      ? 'Projeto encerrado: o quadro está disponível somente para consulta.'
                                      : 'Arraste os cartões ou use o menu da tarefa para atualizar sua etapa.',
                                  style: context.appTextStyles.screenSubtitle,
                                ),
                              ],
                            ),
                          ),
                          if (isDesktop && !_project.isClosed) ...[
                            const SizedBox(width: 16),
                            FilledButton.icon(
                              onPressed: isSubmitting ? null : _openCreateTask,
                              icon: const Icon(
                                Icons.add_task_rounded,
                                size: 19,
                              ),
                              label: const Text('Nova tarefa'),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 15),
                      _buildBoard(),
                      if (!isDesktop) const SizedBox(height: 76),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProjectSummary() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.appPalette.cardBackground,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: context.appPalette.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: context.appPalette.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.view_kanban_rounded,
                  color: context.appPalette.brandTitle,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _project.description,
                      style: context.appTextStyles.screenTitle.copyWith(
                        fontSize: 20,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_project.displayId} • ${_project.areaName}',
                      style: context.appTextStyles.screenSubtitle,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _StatusBadge(status: _project.status),
            ],
          ),
          const SizedBox(height: 15),
          Text(
            _project.details,
            style: context.appTextStyles.inputText.copyWith(
              fontSize: 14,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 9,
            runSpacing: 9,
            children: [
              _SummaryChip(
                icon: Icons.calendar_today_outlined,
                label:
                    '${_formatDate(_project.startDate)} a ${_formatDate(_project.endDate)}',
              ),
              _SummaryChip(
                icon: Icons.groups_2_outlined,
                label: _project.participants.isEmpty
                    ? 'Sem participantes'
                    : '${_project.participants.length} ${_project.participants.length == 1 ? 'participante' : 'participantes'}',
              ),
              _SummaryChip(
                icon: Icons.task_alt_rounded,
                label:
                    '${_tasksAt(ProjectTaskStage.completed).length} de ${_tasks.length} tarefas concluídas',
              ),
              if (_project.closedAt != null)
                _SummaryChip(
                  icon: Icons.lock_clock_outlined,
                  label:
                      'Encerrado em ${_formatDateTime(_project.closedAt!.toLocal())}',
                ),
            ],
          ),
          if (_project.participants.isNotEmpty) ...[
            const SizedBox(height: 11),
            Text(
              'Equipe: ${_project.participants.map((participant) => participant.name).join(', ')}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.appTextStyles.screenSubtitle,
            ),
          ],
          if (_project.closedByName != null) ...[
            const SizedBox(height: 7),
            Text(
              'Encerrado por ${_project.closedByName}.',
              style: context.appTextStyles.screenSubtitle,
            ),
          ],
          if (_project.canEdit) ...[
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: isSubmitting ? null : _closeProject,
                icon: const Icon(Icons.lock_outline_rounded, size: 18),
                label: const Text('Encerrar projeto'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBoard() {
    if (_loading) {
      return const SizedBox(
        height: 360,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_loadError != null) {
      return _KanbanMessage(
        message: _loadError!,
        onRetry: BackendConfig.isConfigured ? _loadTasks : null,
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final fillsWidth = constraints.maxWidth >= 990;
        final columnWidth = fillsWidth
            ? (constraints.maxWidth - 28) / 3
            : 304.0;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: ProjectTaskStage.values.indexed
                .map((entry) {
                  final (index, stage) = entry;
                  return Padding(
                    padding: EdgeInsets.only(
                      right: index == ProjectTaskStage.values.length - 1
                          ? 0
                          : 14,
                    ),
                    child: SizedBox(
                      width: columnWidth,
                      child: _KanbanColumn(
                        stage: stage,
                        tasks: _tasksAt(stage),
                        movingTaskIds: _movingTaskIds,
                        readOnly: _project.isClosed,
                        onTaskDropped: (task) => _moveTask(task, stage),
                        onTaskOpened: _openTask,
                        onTaskMoved: _moveTask,
                      ),
                    ),
                  );
                })
                .toList(growable: false),
          ),
        );
      },
    );
  }
}

class _CreateProjectTaskDialog extends StatefulWidget {
  const _CreateProjectTaskDialog({required this.participants});

  final List<ProjectParticipant> participants;

  @override
  State<_CreateProjectTaskDialog> createState() =>
      _CreateProjectTaskDialogState();
}

class _CreateProjectTaskDialogState extends State<_CreateProjectTaskDialog> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final Set<String> _assigneeIds = {};
  DateTime? _dueAt;

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _chooseDeadline() async {
    final selected = await _selectDateTime(context, _dueAt);
    if (selected != null && mounted) setState(() => _dueAt = selected);
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.pop(
      context,
      _ProjectTaskDraft(
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        dueAt: _dueAt,
        assigneeIds: _assigneeIds.toList(growable: false),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: context.appPalette.cardBackground,
      title: const Text('Nova tarefa'),
      content: SizedBox(
        width: 560,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.58,
          ),
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _titleController,
                    autofocus: true,
                    maxLength: ProjectValidation.taskTitleMaxLength,
                    validator: ProjectValidation.taskTitle,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Título *',
                      hintText: 'Ex.: Configurar ambiente de homologação',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _descriptionController,
                    maxLength: ProjectValidation.taskDescriptionMaxLength,
                    validator: ProjectValidation.taskDescription,
                    minLines: 3,
                    maxLines: 6,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Descrição (opcional)',
                      hintText: 'Contexto necessário para executar a tarefa.',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _DeadlineSelector(
                    dueAt: _dueAt,
                    onSelect: _chooseDeadline,
                    onRemove: _dueAt == null
                        ? null
                        : () => setState(() => _dueAt = null),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Responsáveis',
                    style: context.appTextStyles.inputText.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    widget.participants.isEmpty
                        ? 'Este projeto ainda não possui participantes.'
                        : 'Selecione participantes do projeto para esta tarefa.',
                    style: context.appTextStyles.screenSubtitle,
                  ),
                  if (widget.participants.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    ...widget.participants.map(
                      (participant) => CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        value: _assigneeIds.contains(participant.id),
                        title: Text(participant.name),
                        subtitle: Text(
                          participant.isAdmin ? 'Super-admin' : 'Técnico',
                        ),
                        onChanged: (selected) => setState(() {
                          if (selected == true) {
                            _assigneeIds.add(participant.id);
                          } else {
                            _assigneeIds.remove(participant.id);
                          }
                        }),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          onPressed: _submit,
          icon: const Icon(Icons.add_task_rounded, size: 18),
          label: const Text('Criar tarefa'),
        ),
      ],
    );
  }
}

class _ProjectTaskDetailsDialog extends StatefulWidget {
  const _ProjectTaskDetailsDialog({
    required this.task,
    required this.participants,
    required this.readOnly,
    this.canDelete = false,
  });

  final ProjectTask task;
  final List<ProjectParticipant> participants;
  final bool readOnly;

  /// Mostra "Excluir tarefa" (super-admin ou quem criou, projeto ativo).
  final bool canDelete;

  @override
  State<_ProjectTaskDetailsDialog> createState() =>
      _ProjectTaskDetailsDialogState();
}

class _ProjectTaskDetailsDialogState extends State<_ProjectTaskDetailsDialog> {
  late DateTime? _dueAt;
  late Set<String> _assigneeIds;

  @override
  void initState() {
    super.initState();
    _dueAt = widget.task.dueAt?.toLocal();
    _assigneeIds = widget.task.assignees
        .map((participant) => participant.id)
        .toSet();
  }

  Future<void> _chooseDeadline() async {
    final selected = await _selectDateTime(context, _dueAt);
    if (selected != null && mounted) setState(() => _dueAt = selected);
  }

  String _participantName(String? id) {
    if (id == null) return 'participante não identificado';
    for (final participant in widget.participants) {
      if (participant.id == id) return participant.name;
    }
    return 'participante removido';
  }

  String _historyDescription(ProjectTaskHistory item) {
    switch (item.type) {
      case ProjectTaskHistoryType.creation:
        return 'Criou a tarefa.';
      case ProjectTaskHistoryType.stage:
        return 'Moveu de ${_stageLabel(item.previousValue)} para ${_stageLabel(item.newValue)}.';
      case ProjectTaskHistoryType.deadline:
        final previous = _historyDate(item.previousValue);
        final next = _historyDate(item.newValue);
        if (next == null) return 'Removeu a previsão de conclusão.';
        if (previous == null) {
          return 'Definiu a previsão para ${_formatDateTime(next)}.';
        }
        return 'Alterou a previsão de ${_formatDateTime(previous)} para ${_formatDateTime(next)}.';
      case ProjectTaskHistoryType.assigneeAdded:
        return 'Atribuiu ${_participantName(item.newValue)} à tarefa.';
      case ProjectTaskHistoryType.assigneeRemoved:
        return 'Removeu ${_participantName(item.previousValue)} da tarefa.';
    }
  }

  void _save() {
    Navigator.pop(
      context,
      _ProjectTaskPlanningDraft(
        dueAt: _dueAt,
        assigneeIds: _assigneeIds.toList(growable: false),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: context.appPalette.cardBackground,
      title: Row(
        children: [
          Expanded(child: Text(widget.task.title)),
          _TaskStageBadge(stage: widget.task.stage),
        ],
      ),
      content: SizedBox(
        width: 700,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.62,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.task.description != null) ...[
                  Text(
                    widget.task.description!,
                    style: context.appTextStyles.inputText.copyWith(
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 18),
                ],
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _SummaryChip(
                      icon: Icons.person_outline_rounded,
                      label: 'Criada por ${widget.task.creatorName}',
                    ),
                    _SummaryChip(
                      icon: Icons.schedule_rounded,
                      label:
                          'Criada em ${_formatDateTime(widget.task.createdAt.toLocal())}',
                    ),
                    _SummaryChip(
                      icon: Icons.update_rounded,
                      label:
                          'Atualizada em ${_formatDateTime(widget.task.updatedAt.toLocal())}',
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                Text(
                  'Planejamento',
                  style: context.appTextStyles.screenTitle.copyWith(
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: 10),
                _DeadlineSelector(
                  dueAt: _dueAt,
                  readOnly: widget.readOnly,
                  onSelect: _chooseDeadline,
                  onRemove: _dueAt == null
                      ? null
                      : () => setState(() => _dueAt = null),
                ),
                const SizedBox(height: 14),
                Text(
                  'Responsáveis',
                  style: context.appTextStyles.inputText.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                if (widget.participants.isEmpty)
                  Text(
                    'Nenhum participante disponível.',
                    style: context.appTextStyles.screenSubtitle,
                  )
                else
                  ...widget.participants.map(
                    (participant) => CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: _assigneeIds.contains(participant.id),
                      title: Text(participant.name),
                      subtitle: Text(
                        participant.isAdmin ? 'Super-admin' : 'Técnico',
                      ),
                      onChanged: widget.readOnly
                          ? null
                          : (selected) => setState(() {
                              if (selected == true) {
                                _assigneeIds.add(participant.id);
                              } else {
                                _assigneeIds.remove(participant.id);
                              }
                            }),
                    ),
                  ),
                const SizedBox(height: 20),
                Text(
                  'Histórico de alterações',
                  style: context.appTextStyles.screenTitle.copyWith(
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: 8),
                if (widget.task.history.isEmpty)
                  Text(
                    'Nenhuma alteração registrada.',
                    style: context.appTextStyles.screenSubtitle,
                  )
                else
                  ...widget.task.history.map(
                    (item) => _HistoryTile(
                      title: _historyDescription(item),
                      subtitle:
                          '${item.changedByName} • ${_formatDateTime(item.createdAt.toLocal())}',
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actionsOverflowButtonSpacing: 8,
      actions: [
        // A ação destrutiva fica à esquerda, longe de "Salvar".
        if (widget.canDelete)
          TextButton.icon(
            key: const ValueKey('excluir-tarefa'),
            style: TextButton.styleFrom(
              foregroundColor: context.appPalette.error,
            ),
            onPressed: () => Navigator.pop(context, const _DeleteTaskRequest()),
            icon: const Icon(Icons.delete_outline_rounded, size: 18),
            label: const Text('Excluir tarefa'),
          ),
        if (widget.canDelete) const SizedBox(width: 24),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(widget.readOnly ? 'Fechar' : 'Cancelar'),
        ),
        if (!widget.readOnly)
          FilledButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.save_outlined, size: 18),
            label: const Text('Salvar planejamento'),
          ),
      ],
    );
  }
}

class _KanbanColumn extends StatelessWidget {
  const _KanbanColumn({
    required this.stage,
    required this.tasks,
    required this.movingTaskIds,
    required this.readOnly,
    required this.onTaskDropped,
    required this.onTaskOpened,
    required this.onTaskMoved,
  });

  final ProjectTaskStage stage;
  final List<ProjectTask> tasks;
  final Set<String> movingTaskIds;
  final bool readOnly;
  final ValueChanged<ProjectTask> onTaskDropped;
  final ValueChanged<ProjectTask> onTaskOpened;
  final void Function(ProjectTask, ProjectTaskStage) onTaskMoved;

  @override
  Widget build(BuildContext context) {
    return DragTarget<ProjectTask>(
      onWillAcceptWithDetails: (details) =>
          !readOnly &&
          details.data.stage != stage &&
          !movingTaskIds.contains(details.data.id),
      onAcceptWithDetails: (details) => onTaskDropped(details.data),
      builder: (context, candidates, rejected) {
        final highlighted = candidates.isNotEmpty;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          constraints: const BoxConstraints(minHeight: 430),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: highlighted
                ? context.appPalette.primary.withValues(alpha: 0.10)
                : context.appPalette.surfaceContainerLow,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: highlighted
                  ? context.appPalette.primary
                  : context.appPalette.cardBorder,
              width: highlighted ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _KanbanColumnHeader(stage: stage, count: tasks.length),
              const SizedBox(height: 12),
              if (tasks.isEmpty)
                _EmptyColumn(highlighted: highlighted)
              else
                ...tasks.map(
                  (task) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _DraggableTaskCard(
                      task: task,
                      moving: movingTaskIds.contains(task.id),
                      readOnly: readOnly,
                      onOpen: () => onTaskOpened(task),
                      onMove: (target) => onTaskMoved(task, target),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _KanbanColumnHeader extends StatelessWidget {
  const _KanbanColumnHeader({required this.stage, required this.count});

  final ProjectTaskStage stage;
  final int count;

  @override
  Widget build(BuildContext context) {
    final icon = switch (stage) {
      ProjectTaskStage.todo => Icons.inbox_outlined,
      ProjectTaskStage.inProgress => Icons.pending_actions_rounded,
      ProjectTaskStage.completed => Icons.task_alt_rounded,
    };
    return Row(
      children: [
        Icon(icon, size: 20, color: context.appPalette.brandTitle),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            stage.label,
            style: context.appTextStyles.inputText.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: context.appPalette.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            '$count',
            style: context.appTextStyles.screenSubtitle.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _DraggableTaskCard extends StatelessWidget {
  const _DraggableTaskCard({
    required this.task,
    required this.moving,
    required this.readOnly,
    required this.onOpen,
    required this.onMove,
  });

  final ProjectTask task;
  final bool moving;
  final bool readOnly;
  final VoidCallback onOpen;
  final ValueChanged<ProjectTaskStage> onMove;

  @override
  Widget build(BuildContext context) {
    final card = _TaskCard(
      task: task,
      moving: moving,
      readOnly: readOnly,
      onOpen: onOpen,
      onMove: onMove,
    );
    if (moving || readOnly) return card;
    return Draggable<ProjectTask>(
      data: task,
      feedback: Material(
        color: Colors.transparent,
        child: SizedBox(
          width: 280,
          child: Theme(
            data: Theme.of(context),
            child: _TaskCard(
              task: task,
              moving: false,
              readOnly: false,
              onOpen: onOpen,
              onMove: onMove,
              dragging: true,
            ),
          ),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.32, child: card),
      child: MouseRegion(cursor: SystemMouseCursors.grab, child: card),
    );
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({
    required this.task,
    required this.moving,
    required this.readOnly,
    required this.onOpen,
    required this.onMove,
    this.dragging = false,
  });

  final ProjectTask task;
  final bool moving;
  final bool readOnly;
  final VoidCallback onOpen;
  final ValueChanged<ProjectTaskStage> onMove;
  final bool dragging;

  @override
  Widget build(BuildContext context) {
    final dueColor = task.isOverdue
        ? context.appPalette.error
        : context.appPalette.textSecondary;
    return Semantics(
      label: 'Tarefa ${task.title}. Etapa ${task.stage.label}.',
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.appPalette.cardBackground,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: context.appPalette.cardBorder),
          boxShadow: dragging
              ? const [
                  BoxShadow(
                    color: Color(0x55000000),
                    blurRadius: 20,
                    offset: Offset(0, 10),
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    task.title,
                    style: context.appTextStyles.inputText.copyWith(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
                const SizedBox(width: 5),
                if (moving)
                  const SizedBox.square(
                    dimension: 17,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else if (!readOnly)
                  PopupMenuButton<ProjectTaskStage>(
                    tooltip: 'Mover tarefa',
                    padding: EdgeInsets.zero,
                    icon: Icon(
                      Icons.more_vert_rounded,
                      size: 19,
                      color: context.appPalette.textSecondary,
                    ),
                    onSelected: onMove,
                    itemBuilder: (_) => ProjectTaskStage.values
                        .where((stage) => stage != task.stage)
                        .map(
                          (stage) => PopupMenuItem(
                            value: stage,
                            child: Text('Mover para ${stage.label}'),
                          ),
                        )
                        .toList(growable: false),
                  ),
              ],
            ),
            if (task.description != null) ...[
              const SizedBox(height: 8),
              Text(
                task.description!,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: context.appTextStyles.screenSubtitle.copyWith(
                  color: context.appPalette.textLabel,
                  height: 1.4,
                ),
              ),
            ],
            const SizedBox(height: 11),
            _TaskInfoLine(
              icon: Icons.person_outline_rounded,
              text: task.creatorName,
            ),
            const SizedBox(height: 6),
            _TaskInfoLine(
              icon: Icons.badge_outlined,
              text: task.assignees.isEmpty
                  ? 'Sem responsável'
                  : task.assignees.map((item) => item.name).join(', '),
            ),
            const SizedBox(height: 6),
            _TaskInfoLine(
              icon: Icons.event_outlined,
              text: task.dueAt == null
                  ? 'Sem previsão definida'
                  : '${task.isOverdue ? 'Atrasada: ' : 'Previsão: '}${_formatDateTime(task.dueAt!.toLocal())}',
              color: dueColor,
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: dragging ? null : onOpen,
              icon: const Icon(Icons.open_in_new_rounded, size: 16),
              label: const Text('Detalhes'),
            ),
          ],
        ),
      ),
    );
  }
}

class _TaskInfoLine extends StatelessWidget {
  const _TaskInfoLine({required this.icon, required this.text, this.color});

  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final foreground = color ?? context.appPalette.textSecondary;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 14, color: foreground),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.appTextStyles.screenSubtitle.copyWith(
              fontSize: 12,
              color: foreground,
            ),
          ),
        ),
      ],
    );
  }
}

class _DeadlineSelector extends StatelessWidget {
  const _DeadlineSelector({
    required this.dueAt,
    required this.onSelect,
    this.onRemove,
    this.readOnly = false,
  });

  final DateTime? dueAt;
  final VoidCallback onSelect;
  final VoidCallback? onRemove;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: context.appPalette.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: context.appPalette.cardBorder),
      ),
      child: Row(
        children: [
          Icon(
            Icons.event_available_outlined,
            color: context.appPalette.brandTitle,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Previsão de conclusão',
                  style: context.appTextStyles.inputText.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  dueAt == null
                      ? 'Data e hora não definidas'
                      : _formatDateTime(dueAt!.toLocal()),
                  style: context.appTextStyles.screenSubtitle,
                ),
              ],
            ),
          ),
          if (!readOnly) ...[
            TextButton(onPressed: onSelect, child: const Text('Alterar')),
            if (onRemove != null)
              IconButton(
                tooltip: 'Remover previsão',
                onPressed: onRemove,
                icon: const Icon(Icons.close_rounded, size: 19),
              ),
          ],
        ],
      ),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 9,
            height: 9,
            margin: const EdgeInsets.only(top: 6),
            decoration: BoxDecoration(
              color: context.appPalette.primary,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.appTextStyles.inputText),
                const SizedBox(height: 2),
                Text(subtitle, style: context.appTextStyles.screenSubtitle),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TaskStageBadge extends StatelessWidget {
  const _TaskStageBadge({required this.stage});

  final ProjectTaskStage stage;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: context.appPalette.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        stage.label,
        style: context.appTextStyles.screenSubtitle.copyWith(
          color: context.appPalette.brandTitle,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final ProjectStatus status;

  @override
  Widget build(BuildContext context) {
    final closed = status == ProjectStatus.closed;
    final color = closed
        ? context.appPalette.textSecondary
        : context.appPalette.success;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            closed ? Icons.lock_outline_rounded : Icons.play_circle_outline,
            size: 15,
            color: color,
          ),
          const SizedBox(width: 5),
          Text(
            status.label,
            style: context.appTextStyles.screenSubtitle.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyColumn extends StatelessWidget {
  const _EmptyColumn({required this.highlighted});

  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 105),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: highlighted
            ? context.appPalette.primary.withValues(alpha: 0.08)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: highlighted
              ? context.appPalette.primary
              : context.appPalette.cardBorder,
        ),
      ),
      child: Text(
        highlighted ? 'Solte a tarefa aqui' : 'Nenhuma tarefa nesta etapa',
        textAlign: TextAlign.center,
        style: context.appTextStyles.screenSubtitle,
      ),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  const _SummaryChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: context.appPalette.surfaceContainer,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: context.appPalette.brandTitle),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: context.appTextStyles.screenSubtitle.copyWith(
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _KanbanMessage extends StatelessWidget {
  const _KanbanMessage({required this.message, this.onRetry});

  final String message;
  final Future<void> Function()? onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 260,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: context.appPalette.cardBackground,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: context.appPalette.cardBorder),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.error_outline_rounded,
            color: context.appPalette.error,
            size: 34,
          ),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: context.appTextStyles.screenSubtitle,
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 14),
            OutlinedButton(
              onPressed: () => onRetry!(),
              child: const Text('Tentar novamente'),
            ),
          ],
        ],
      ),
    );
  }
}

class _ProjectTaskDraft {
  const _ProjectTaskDraft({
    required this.title,
    required this.description,
    required this.dueAt,
    required this.assigneeIds,
  });

  final String title;
  final String description;
  final DateTime? dueAt;
  final List<String> assigneeIds;
}

/// Resultado do diálogo de detalhes quando o usuário escolhe excluir.
class _DeleteTaskRequest {
  const _DeleteTaskRequest();
}

class _ProjectTaskPlanningDraft {
  const _ProjectTaskPlanningDraft({
    required this.dueAt,
    required this.assigneeIds,
  });

  final DateTime? dueAt;
  final List<String> assigneeIds;
}

Future<DateTime?> _selectDateTime(
  BuildContext context,
  DateTime? current,
) async {
  final now = DateTime.now();
  final initial = current?.toLocal() ?? now.add(const Duration(days: 1));
  final date = await showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime(now.year - 1),
    lastDate: DateTime(now.year + 10),
  );
  if (date == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(initial),
  );
  if (time == null) return null;
  return DateTime(date.year, date.month, date.day, time.hour, time.minute);
}

String _stageLabel(String? value) {
  for (final stage in ProjectTaskStage.values) {
    if (stage.databaseValue == value) return stage.label;
  }
  return 'etapa não identificada';
}

DateTime? _historyDate(String? value) {
  if (value == null || value.isEmpty) return null;
  return DateTime.tryParse(value)?.toLocal();
}

String _formatDate(DateTime date) {
  String twoDigits(int number) => number.toString().padLeft(2, '0');
  return '${twoDigits(date.day)}/${twoDigits(date.month)}/${date.year}';
}

String _formatDateTime(DateTime date) {
  String twoDigits(int number) => number.toString().padLeft(2, '0');
  return '${_formatDate(date)} às ${twoDigits(date.hour)}:${twoDigits(date.minute)}';
}
