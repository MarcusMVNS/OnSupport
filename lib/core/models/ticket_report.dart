import 'ticket_status.dart';

enum TicketReportKind {
  receipt,
  technical;

  String get title => switch (this) {
    TicketReportKind.receipt => 'Comprovante do Chamado',
    TicketReportKind.technical => 'Relatório Técnico de Atendimento',
  };

  String get description => switch (this) {
    TicketReportKind.receipt =>
      'Resumo da abertura e do acompanhamento visível ao requerente.',
    TicketReportKind.technical =>
      'Visão operacional completa para uso da equipe de suporte.',
  };

  String fileName(String ticketId) {
    final normalizedId = ticketId.replaceAll('-', '');
    final shortId = normalizedId
        .substring(0, normalizedId.length < 8 ? normalizedId.length : 8)
        .toLowerCase();
    final prefix = switch (this) {
      TicketReportKind.receipt => 'comprovante_chamado',
      TicketReportKind.technical => 'relatorio_tecnico',
    };
    return '${prefix}_$shortId.pdf';
  }
}

class TicketReportEntry {
  const TicketReportEntry({
    required this.author,
    required this.content,
    required this.createdAt,
    this.role,
    this.attachments = const [],
  });

  final String author;
  final String? role;
  final String content;
  final DateTime? createdAt;
  final List<String> attachments;
}

class TicketReportSolution {
  const TicketReportSolution({
    required this.author,
    required this.content,
    required this.state,
    required this.proposedAt,
    this.reviewedAt,
    this.rejectionReason,
  });

  final String author;
  final String content;
  final String state;
  final DateTime? proposedAt;
  final DateTime? reviewedAt;
  final String? rejectionReason;
}

class TicketReportForecastChange {
  const TicketReportForecastChange({
    required this.author,
    required this.changedAt,
    required this.nextForecast,
    this.previousForecast,
  });

  final String author;
  final DateTime? changedAt;
  final DateTime? previousForecast;
  final DateTime? nextForecast;
}

class TicketReportAiBatch {
  const TicketReportAiBatch({
    required this.requestedBy,
    required this.createdAt,
    required this.suggestions,
  });

  final String requestedBy;
  final DateTime? createdAt;
  final List<String> suggestions;
}

/// Classificação feita pela triagem com IA ao abrir o chamado.
class TicketReportAiClassification {
  const TicketReportAiClassification({
    this.technicalArea,
    this.complexity,
    this.priority,
    this.confidence,
    this.causes = const [],
    this.evidence = const [],
    this.pendingInformation = const [],
    this.escalate,
    this.specialty,
  });

  final String? technicalArea;
  final String? complexity;
  final String? priority;
  final double? confidence;
  final List<String> causes;
  final List<String> evidence;
  final List<String> pendingInformation;
  final bool? escalate;
  final String? specialty;

  bool get isEmpty =>
      technicalArea == null &&
      complexity == null &&
      priority == null &&
      confidence == null &&
      causes.isEmpty &&
      evidence.isEmpty &&
      pendingInformation.isEmpty &&
      escalate == null &&
      specialty == null;
}

/// Análise técnica pedida à IA pela equipe durante o atendimento.
class TicketReportAiAnalysis {
  const TicketReportAiAnalysis({
    required this.requestedBy,
    required this.createdAt,
    required this.summary,
    this.causes = const [],
    this.evidence = const [],
    this.procedures = const [],
    this.solutions = const [],
    this.escalate = false,
    this.specialty,
    this.confidence,
    this.model,
  });

  final String requestedBy;
  final DateTime? createdAt;
  final String summary;
  final List<String> causes;
  final List<String> evidence;
  final List<String> procedures;
  final List<String> solutions;
  final bool escalate;
  final String? specialty;
  final double? confidence;
  final String? model;
}

/// Pergunta da equipe ao assistente de IA do chamado e a resposta recebida.
class TicketReportAssistantEntry {
  const TicketReportAssistantEntry({
    required this.author,
    required this.createdAt,
    required this.question,
    required this.answer,
    this.hypothesis,
    this.steps = const [],
    this.verification,
  });

  final String author;
  final DateTime? createdAt;
  final String question;
  final String answer;
  final String? hypothesis;
  final List<String> steps;
  final String? verification;
}

/// Ferramenta de acesso remoto informada pelo requerente no perfil.
class TicketReportRemoteAccess {
  const TicketReportRemoteAccess({required this.platform, required this.code});

  final String platform;
  final String code;
}

/// Snapshot explicitly derived from the already-authorized ticket detail.
///
/// The factory uses an allowlist for each report type. Technical collections
/// are never parsed for a requester receipt, even if a malformed client map
/// happens to contain those keys.
class TicketReportData {
  const TicketReportData({
    required this.kind,
    required this.ticketId,
    required this.title,
    required this.description,
    required this.status,
    required this.category,
    required this.origin,
    required this.createdAt,
    required this.resolvedAt,
    required this.forecastAt,
    required this.requesterName,
    required this.requesterEmail,
    required this.requesterDepartment,
    required this.assignedPeople,
    required this.emittedAt,
    this.closedBy,
    this.keywords = const [],
    this.initialAiSuggestions = const [],
    this.publicMessages = const [],
    this.complements = const [],
    this.solutions = const [],
    this.internalNotes = const [],
    this.additionalAiSuggestions = const [],
    this.forecastHistory = const [],
    this.aiClassification = const TicketReportAiClassification(),
    this.aiAnalyses = const [],
    this.assistantEntries = const [],
    this.remoteAccess,
  });

  final TicketReportKind kind;
  final String ticketId;
  final String title;
  final String description;
  final TicketStatus status;
  final String category;
  final String origin;
  final DateTime? createdAt;
  final DateTime? resolvedAt;
  final DateTime? forecastAt;
  final String requesterName;
  final String requesterEmail;
  final String requesterDepartment;
  final List<String> assignedPeople;
  final DateTime emittedAt;

  /// Quem encerrou: 'ia', 'tecnico' ou 'super_admin' (nulo enquanto aberto).
  final String? closedBy;

  // Technical-only data. These lists are empty in requester receipts.
  final List<String> keywords;
  final List<String> initialAiSuggestions;
  final List<TicketReportEntry> publicMessages;
  final List<TicketReportEntry> complements;
  final List<TicketReportSolution> solutions;
  final List<TicketReportEntry> internalNotes;
  final List<TicketReportAiBatch> additionalAiSuggestions;
  final List<TicketReportForecastChange> forecastHistory;
  final TicketReportAiClassification aiClassification;
  final List<TicketReportAiAnalysis> aiAnalyses;
  final List<TicketReportAssistantEntry> assistantEntries;
  final TicketReportRemoteAccess? remoteAccess;

  String get shortTicketId => ticketId
      .substring(0, ticketId.length < 8 ? ticketId.length : 8)
      .toUpperCase();

  factory TicketReportData.fromVisibleDetails({
    required Map<String, dynamic> details,
    required TicketReportKind kind,
    DateTime? emittedAt,
  }) {
    final requesterView = details['eh_requerente'] == true;
    final canTreat = details['pode_tratar'] == true;
    if (!requesterView && !canTreat) {
      throw const FormatException('Usuário sem acesso ao chamado.');
    }
    if (kind == TicketReportKind.technical && !canTreat) {
      throw const FormatException(
        'O relatório técnico é exclusivo da equipe de suporte.',
      );
    }

    final ticket = _map(details['chamado']);
    final requester = _map(details['requerente']);
    final ticketId = _requiredString(ticket['id'], 'Identificação do chamado');
    final title = _requiredString(ticket['titulo'], 'Título do chamado');
    final description = _requiredString(
      ticket['descricao'],
      'Descrição do chamado',
    );

    final assignedPeople = _mapList(details['tecnicos'])
        .map((item) {
          final name = _text(item['nome_completo'], fallback: 'Responsável');
          final role = _roleLabel(item['papel']);
          return role.isEmpty ? name : '$name - $role';
        })
        .toList(growable: false);

    final common = TicketReportData(
      kind: kind,
      ticketId: ticketId,
      title: title,
      description: description,
      status: TicketStatus.fromDatabase(ticket['estado']),
      category: _text(ticket['categoria'], fallback: 'Não informada'),
      origin: _text(ticket['origem'], fallback: 'Não informada'),
      createdAt: _date(ticket['criado_em']),
      resolvedAt: _date(ticket['resolvido_em']),
      forecastAt: _date(ticket['previsao_solucao_em']),
      requesterName: _text(
        requester['nome_completo'],
        fallback: 'Não informado',
      ),
      requesterEmail: _text(requester['email'], fallback: 'Não informado'),
      requesterDepartment: _text(
        requester['departamento'],
        fallback: 'Não informado',
      ),
      assignedPeople: assignedPeople,
      emittedAt: emittedAt ?? DateTime.now(),
      closedBy: _nullableText(ticket['resolvido_por']),
    );

    if (kind == TicketReportKind.receipt) return common;

    return TicketReportData(
      kind: kind,
      ticketId: common.ticketId,
      title: common.title,
      description: common.description,
      status: common.status,
      category: common.category,
      origin: common.origin,
      createdAt: common.createdAt,
      resolvedAt: common.resolvedAt,
      forecastAt: common.forecastAt,
      requesterName: common.requesterName,
      requesterEmail: common.requesterEmail,
      requesterDepartment: common.requesterDepartment,
      assignedPeople: common.assignedPeople,
      emittedAt: common.emittedAt,
      closedBy: common.closedBy,
      keywords: _stringList(ticket['palavras_chave']),
      initialAiSuggestions: _stringList(details['solucoes_ia']),
      publicMessages: _mapList(details['mensagens'])
          .map(
            (item) => TicketReportEntry(
              author: _text(item['autor_nome'], fallback: 'Usuário'),
              role: _roleLabel(item['autor_papel']),
              content: _text(item['conteudo']),
              createdAt: _date(item['criado_em']),
            ),
          )
          .toList(growable: false),
      complements: _mapList(details['complementos'])
          .map(
            (item) => TicketReportEntry(
              author: _text(item['autor_nome'], fallback: 'Requerente'),
              content: _text(
                item['conteudo'],
                fallback: 'Complemento enviado somente com anexos.',
              ),
              createdAt: _date(item['criado_em']),
              attachments: _mapList(item['anexos'])
                  .map(
                    (attachment) =>
                        _text(attachment['nome_arquivo'], fallback: 'Anexo'),
                  )
                  .toList(growable: false),
            ),
          )
          .toList(growable: false),
      solutions: _mapList(details['solucoes'])
          .map(
            (item) => TicketReportSolution(
              author: _text(
                item['proposta_por_nome'],
                fallback: 'Equipe técnica',
              ),
              content: _text(item['conteudo']),
              state: _text(item['estado'], fallback: 'aguardando'),
              proposedAt: _date(item['proposta_em']),
              reviewedAt: _date(item['avaliada_em']),
              rejectionReason: _nullableText(item['justificativa_recusa']),
            ),
          )
          .toList(growable: false),
      internalNotes: _mapList(details['notas_internas'])
          .map(
            (item) => TicketReportEntry(
              author: _text(item['autor_nome'], fallback: 'Equipe técnica'),
              role: _roleLabel(item['autor_papel']),
              content: _text(item['conteudo']),
              createdAt: _date(item['criado_em']),
            ),
          )
          .toList(growable: false),
      additionalAiSuggestions: _mapList(details['sugestoes_ia_adicionais'])
          .map(
            (item) => TicketReportAiBatch(
              requestedBy: _text(
                item['solicitado_por_nome'],
                fallback: 'Equipe técnica',
              ),
              createdAt: _date(item['criado_em']),
              suggestions: _stringList(item['sugestoes']),
            ),
          )
          .toList(growable: false),
      forecastHistory: _mapList(details['historico_previsoes'])
          .map(
            (item) => TicketReportForecastChange(
              author: _text(
                item['definido_por_nome'],
                fallback: 'Equipe técnica',
              ),
              changedAt: _date(item['alterado_em']),
              previousForecast: _date(item['previsao_anterior']),
              nextForecast: _date(item['nova_previsao']),
            ),
          )
          .toList(growable: false),
      aiClassification: _classification(_map(details['classificacao_ia'])),
      aiAnalyses: _mapList(details['analises_ia'])
          .map(
            (item) => TicketReportAiAnalysis(
              requestedBy: _text(
                item['solicitado_por_nome'],
                fallback: 'Equipe técnica',
              ),
              createdAt: _date(item['criado_em']),
              summary: _text(
                item['resumo_tecnico'],
                fallback: 'Resumo não informado.',
              ),
              causes: _causeList(item['causas']),
              evidence: _stringList(item['evidencias']),
              procedures: _stringList(item['procedimentos']),
              solutions: _stringList(item['solucoes']),
              escalate: item['encaminhar_especialista'] == true,
              specialty: _nullableText(item['especialidade_recomendada']),
              confidence: _number(item['confianca']),
              model: _nullableText(item['modelo_ia']),
            ),
          )
          .toList(growable: false),
      assistantEntries: _mapList(details['assistente_ia'])
          .map(
            (item) => TicketReportAssistantEntry(
              author: _text(item['autor_nome'], fallback: 'Equipe técnica'),
              createdAt: _date(item['criado_em']),
              question: _text(item['pergunta']),
              answer: _text(item['resposta']),
              hypothesis: _nullableText(item['hipotese']),
              steps: _stringList(item['passos']),
              verification: _nullableText(item['verificacao']),
            ),
          )
          .toList(growable: false),
      remoteAccess: _remoteAccess(_map(details['acesso_remoto_requerente'])),
    );
  }
}

TicketReportAiClassification _classification(Map<String, dynamic> value) =>
    TicketReportAiClassification(
      technicalArea: _nullableText(value['area_tecnica']),
      complexity: _nullableText(value['complexidade']),
      priority: _nullableText(value['prioridade_sugerida']),
      confidence: _number(value['confianca']),
      causes: _causeList(value['causas']),
      evidence: _stringList(value['evidencias']),
      pendingInformation: _stringList(value['informacoes_pendentes']),
      escalate: value['encaminhar_especialista'] is bool
          ? value['encaminhar_especialista'] as bool
          : null,
      specialty: _nullableText(value['especialidade_recomendada']),
    );

TicketReportRemoteAccess? _remoteAccess(Map<String, dynamic> value) {
  final platform = _nullableText(value['plataforma']);
  final code = _nullableText(value['codigo']);
  if (platform == null || code == null) return null;
  return TicketReportRemoteAccess(platform: platform, code: code);
}

/// Causas chegam como objetos `{tipo, descricao, evidencia}` ou como texto.
List<String> _causeList(Object? value) {
  if (value is! List) return const [];
  final causes = <String>[];
  for (final item in value) {
    if (item is String && item.trim().isNotEmpty) {
      causes.add(item.trim());
    } else if (item is Map) {
      final description = _nullableText(item['descricao']);
      if (description == null) continue;
      final kind = switch (item['tipo']) {
        'confirmada' => 'Confirmada',
        'hipotese' => 'Hipótese',
        _ => null,
      };
      final evidence = _nullableText(item['evidencia']);
      causes.add(
        [
          kind == null ? description : '$kind: $description',
          if (evidence != null) '(evidência: $evidence)',
        ].join(' '),
      );
    }
  }
  return List.unmodifiable(causes);
}

double? _number(Object? value) => switch (value) {
  final num number => number.toDouble(),
  final String text => double.tryParse(text),
  _ => null,
};

Map<String, dynamic> _map(Object? value) =>
    value is Map ? Map<String, dynamic>.from(value) : const <String, dynamic>{};

List<Map<String, dynamic>> _mapList(Object? value) => value is List
    ? value
          .whereType<Map>()
          .map(Map<String, dynamic>.from)
          .toList(growable: false)
    : const <Map<String, dynamic>>[];

List<String> _stringList(Object? value) => value is List
    ? value
          .whereType<String>()
          .map((item) => item.trim())
          .where((item) => item.isNotEmpty)
          .toList(growable: false)
    : const <String>[];

String _requiredString(Object? value, String field) {
  final text = _nullableText(value);
  if (text == null) throw FormatException('$field indisponível.');
  return text;
}

String _text(Object? value, {String fallback = 'Não informado'}) =>
    _nullableText(value) ?? fallback;

String? _nullableText(Object? value) {
  if (value is! String) return null;
  final text = value.trim();
  return text.isEmpty ? null : text;
}

DateTime? _date(Object? value) {
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}

String _roleLabel(Object? value) => switch (value) {
  'super_admin' => 'Super-admin',
  'tecnico' => 'Técnico',
  'requerente' => 'Requerente',
  _ => '',
};
