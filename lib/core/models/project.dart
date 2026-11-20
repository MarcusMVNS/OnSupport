class ProjectParticipant {
  const ProjectParticipant({
    required this.id,
    required this.name,
    required this.role,
    this.email,
    this.areas = const [],
  });

  final String id;
  final String name;
  final String? email;
  final String role;
  final List<String> areas;

  bool get isTechnician => role == 'tecnico';
  bool get isAdmin => role == 'super_admin';

  factory ProjectParticipant.fromJson(Map<String, dynamic> json) {
    return ProjectParticipant(
      id: _requiredText(json['id'], 'Participante'),
      name: _requiredText(json['nome_completo'], 'Nome do participante'),
      email: _optionalText(json['email']),
      role: _requiredText(json['papel'], 'Papel do participante'),
      areas: (json['areas'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toList(growable: false),
    );
  }
}

enum ProjectStatus {
  active('ativo', 'Ativo'),
  closed('encerrado', 'Encerrado');

  const ProjectStatus(this.databaseValue, this.label);

  final String databaseValue;
  final String label;

  static ProjectStatus fromDatabase(Object? value) {
    final normalized = value is String && value.isNotEmpty ? value : 'ativo';
    return ProjectStatus.values.firstWhere(
      (status) => status.databaseValue == normalized,
      orElse: () => throw FormatException('Estado do projeto inválido: $value'),
    );
  }
}

class ProjectItem {
  const ProjectItem({
    required this.id,
    required this.description,
    required this.details,
    required this.areaCode,
    required this.areaName,
    required this.startDate,
    required this.endDate,
    required this.createdAt,
    required this.updatedAt,
    required this.participants,
    required this.canEdit,
    this.status = ProjectStatus.active,
    this.closedAt,
    this.closedById,
    this.closedByName,
  });

  final String id;
  final String description;
  final String details;
  final String areaCode;
  final String areaName;
  final DateTime startDate;
  final DateTime endDate;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final List<ProjectParticipant> participants;
  final bool canEdit;
  final ProjectStatus status;
  final DateTime? closedAt;
  final String? closedById;
  final String? closedByName;

  String get displayId => '#${id.substring(0, 8).toUpperCase()}';
  bool get isClosed => status == ProjectStatus.closed;

  factory ProjectItem.fromJson(Map<String, dynamic> json) {
    final startDate = _date(json['data_inicio']);
    final endDate = _date(json['data_fim']);
    if (startDate == null || endDate == null) {
      throw const FormatException('Período do projeto inválido.');
    }

    return ProjectItem(
      id: _requiredText(json['id'], 'Projeto'),
      description: _requiredText(json['descricao'], 'Descrição'),
      details: _requiredText(json['detalhamento'], 'Detalhamento'),
      areaCode: _requiredText(json['area_codigo'], 'Área'),
      areaName: _requiredText(json['area_nome'], 'Nome da área'),
      startDate: startDate,
      endDate: endDate,
      createdAt: _date(json['criado_em']),
      updatedAt: _date(json['atualizado_em']),
      participants: (json['participantes'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map(
            (item) =>
                ProjectParticipant.fromJson(Map<String, dynamic>.from(item)),
          )
          .toList(growable: false),
      canEdit: json['pode_editar'] == true,
      status: ProjectStatus.fromDatabase(json['estado']),
      closedAt: _date(json['encerrado_em']),
      closedById: _optionalText(json['encerrado_por']),
      closedByName: _optionalText(json['encerrado_por_nome']),
    );
  }
}

enum ProjectTaskStage {
  todo('a_fazer', 'A fazer'),
  inProgress('em_andamento', 'Em andamento'),
  completed('concluida', 'Concluída');

  const ProjectTaskStage(this.databaseValue, this.label);

  final String databaseValue;
  final String label;

  static ProjectTaskStage fromDatabase(Object? value) {
    return ProjectTaskStage.values.firstWhere(
      (stage) => stage.databaseValue == value,
      orElse: () => throw FormatException('Etapa da tarefa inválida: $value'),
    );
  }
}

class ProjectTask {
  const ProjectTask({
    required this.id,
    required this.projectId,
    required this.title,
    required this.stage,
    required this.createdAt,
    required this.updatedAt,
    this.description,
    this.dueAt,
    this.creatorId = '',
    this.creatorName = 'Usuário não identificado',
    this.assignees = const [],
    this.history = const [],
  });

  final String id;
  final String projectId;
  final String title;
  final String? description;
  final ProjectTaskStage stage;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? dueAt;
  final String creatorId;
  final String creatorName;
  final List<ProjectParticipant> assignees;
  final List<ProjectTaskHistory> history;

  /// Mesma regra de `excluir_tarefa_projeto`: super-admin ou quem criou.
  bool canBeDeletedBy({required String? userId, required bool isAdmin}) =>
      isAdmin || (userId != null && userId.isNotEmpty && userId == creatorId);

  bool get isOverdue =>
      dueAt != null &&
      stage != ProjectTaskStage.completed &&
      dueAt!.isBefore(DateTime.now());

  ProjectTask copyWithStage(ProjectTaskStage newStage) => ProjectTask(
    id: id,
    projectId: projectId,
    title: title,
    description: description,
    stage: newStage,
    createdAt: createdAt,
    updatedAt: DateTime.now(),
    dueAt: dueAt,
    creatorId: creatorId,
    creatorName: creatorName,
    assignees: assignees,
    history: history,
  );

  factory ProjectTask.fromJson(Map<String, dynamic> json) {
    final createdAt = _date(json['criado_em']);
    final updatedAt = _date(json['atualizado_em']);
    if (createdAt == null || updatedAt == null) {
      throw const FormatException('Datas da tarefa inválidas.');
    }
    return ProjectTask(
      id: _requiredText(json['id'], 'Tarefa'),
      projectId: _requiredText(json['projeto_id'], 'Projeto da tarefa'),
      title: _requiredText(json['titulo'], 'Título da tarefa'),
      description: _optionalText(json['descricao']),
      stage: ProjectTaskStage.fromDatabase(json['etapa']),
      createdAt: createdAt,
      updatedAt: updatedAt,
      dueAt: _date(json['prazo_em']),
      creatorId: _optionalText(json['criado_por']) ?? '',
      creatorName:
          _optionalText(json['criador_nome']) ?? 'Usuário não identificado',
      assignees: (json['responsaveis'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map(
            (item) =>
                ProjectParticipant.fromJson(Map<String, dynamic>.from(item)),
          )
          .toList(growable: false),
      history: (json['historico'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map(
            (item) =>
                ProjectTaskHistory.fromJson(Map<String, dynamic>.from(item)),
          )
          .toList(growable: false),
    );
  }
}

enum ProjectTaskHistoryType {
  creation('criacao'),
  stage('etapa'),
  deadline('prazo'),
  assigneeAdded('responsavel_adicionado'),
  assigneeRemoved('responsavel_removido');

  const ProjectTaskHistoryType(this.databaseValue);

  final String databaseValue;

  static ProjectTaskHistoryType fromDatabase(Object? value) {
    return ProjectTaskHistoryType.values.firstWhere(
      (type) => type.databaseValue == value,
      orElse: () =>
          throw FormatException('Tipo de histórico da tarefa inválido: $value'),
    );
  }
}

class ProjectTaskHistory {
  const ProjectTaskHistory({
    required this.id,
    required this.type,
    required this.changedById,
    required this.changedByName,
    required this.createdAt,
    this.previousValue,
    this.newValue,
  });

  final String id;
  final ProjectTaskHistoryType type;
  final String? previousValue;
  final String? newValue;
  final String changedById;
  final String changedByName;
  final DateTime createdAt;

  factory ProjectTaskHistory.fromJson(Map<String, dynamic> json) {
    final createdAt = _date(json['criado_em']);
    if (createdAt == null) {
      throw const FormatException('Data do histórico da tarefa inválida.');
    }
    return ProjectTaskHistory(
      id: _requiredText(json['id'], 'Histórico'),
      type: ProjectTaskHistoryType.fromDatabase(json['tipo']),
      previousValue: _jsonScalarText(json['valor_anterior']),
      newValue: _jsonScalarText(json['valor_novo']),
      changedById: _requiredText(json['alterado_por'], 'Autor do histórico'),
      changedByName: _requiredText(
        json['alterado_por_nome'],
        'Nome do autor do histórico',
      ),
      createdAt: createdAt,
    );
  }
}

String _requiredText(Object? value, String field) {
  final text = value is String ? value.trim() : '';
  if (text.isEmpty) throw FormatException('$field indisponível.');
  return text;
}

String? _optionalText(Object? value) {
  final text = value is String ? value.trim() : '';
  return text.isEmpty ? null : text;
}

DateTime? _date(Object? value) {
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}

String? _jsonScalarText(Object? value) {
  if (value == null) return null;
  if (value is String) return value;
  return value.toString();
}
