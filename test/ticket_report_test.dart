import 'package:flutter_test/flutter_test.dart';
import 'package:onsupport/core/models/ticket_report.dart';
import 'package:onsupport/core/reports/ticket_report_document.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TicketReportData', () {
    test('comprovante ignora qualquer coleção exclusiva da equipe', () {
      final data = TicketReportData.fromVisibleDetails(
        details: _details(requesterView: true, canTreat: false),
        kind: TicketReportKind.receipt,
        emittedAt: DateTime.utc(2026, 9, 30, 12),
      );

      expect(data.kind, TicketReportKind.receipt);
      expect(data.assignedPeople, ['Técnica Ana - Técnico']);
      expect(data.internalNotes, isEmpty);
      expect(data.additionalAiSuggestions, isEmpty);
      expect(data.publicMessages, isEmpty);
      expect(data.complements, isEmpty);
      expect(data.solutions, isEmpty);
      expect(data.keywords, isEmpty);
      expect(data.aiClassification.isEmpty, isTrue);
      expect(data.aiAnalyses, isEmpty);
      expect(data.assistantEntries, isEmpty);
      expect(data.remoteAccess, isNull);
    });

    test('visão técnica traz classificação, análises e assistente da IA', () {
      final data = TicketReportData.fromVisibleDetails(
        details: _details(requesterView: false, canTreat: true),
        kind: TicketReportKind.technical,
      );

      expect(data.aiClassification.complexity, 'media');
      expect(data.aiClassification.confidence, closeTo(0.82, 0.001));
      expect(data.aiClassification.causes, [
        'Hipótese: Grupo de acesso ausente (evidência: mensagem de permissão)',
      ]);
      expect(data.aiAnalyses.single.procedures, hasLength(2));
      expect(data.assistantEntries.single.steps, ['Abrir o console.']);
      expect(data.remoteAccess?.code, '123 456 789');
    });

    test('encerrado pela IA informa quem encerrou nos dois modelos', () {
      final details = _details(requesterView: true, canTreat: true);
      (details['chamado'] as Map<String, dynamic>)
        ..['estado'] = 'encerrado'
        ..['resolvido_por'] = 'ia'
        ..['resolvido_em'] = '2026-09-29T12:10:00Z';

      for (final kind in TicketReportKind.values) {
        final data = TicketReportData.fromVisibleDetails(
          details: details,
          kind: kind,
        );
        expect(data.closedBy, 'ia');
      }
    });

    test('requerente não consegue construir relatório técnico', () {
      expect(
        () => TicketReportData.fromVisibleDetails(
          details: _details(requesterView: true, canTreat: false),
          kind: TicketReportKind.technical,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('visão técnica inclui apenas o contexto já autorizado', () {
      final data = TicketReportData.fromVisibleDetails(
        details: _details(requesterView: false, canTreat: true),
        kind: TicketReportKind.technical,
      );

      expect(data.internalNotes.single.content, contains('select id'));
      expect(data.publicMessages.single.content, 'Ainda sem acesso.');
      expect(data.complements.single.attachments, ['erro.png']);
      expect(data.initialAiSuggestions, hasLength(2));
      expect(data.additionalAiSuggestions.single.suggestions, hasLength(2));
      expect(data.forecastHistory, hasLength(1));
    });
  });

  test('os dois modelos geram documentos PDF A4 válidos', () async {
    final receipt = TicketReportData.fromVisibleDetails(
      details: _details(requesterView: true, canTreat: false),
      kind: TicketReportKind.receipt,
    );
    final technical = TicketReportData.fromVisibleDetails(
      details: _details(requesterView: false, canTreat: true),
      kind: TicketReportKind.technical,
    );

    final receiptBytes = await TicketReportDocument.build(receipt);
    final technicalBytes = await TicketReportDocument.build(technical);

    expect(String.fromCharCodes(receiptBytes.take(5)), '%PDF-');
    expect(String.fromCharCodes(technicalBytes.take(5)), '%PDF-');
    expect(receiptBytes.length, greaterThan(1500));
    expect(technicalBytes.length, greaterThan(receiptBytes.length));
  });
}

Map<String, dynamic> _details({
  required bool requesterView,
  required bool canTreat,
}) {
  return {
    'eh_requerente': requesterView,
    'pode_tratar': canTreat,
    'chamado': {
      'id': '12345678-1234-1234-1234-123456789012',
      'titulo': 'Falha de acesso ao sistema',
      'descricao': 'O sistema informa que o usuário não possui acesso.',
      'estado': 'em_andamento',
      'categoria': 'acesso',
      'origem': 'triagem_ia',
      'criado_em': '2026-09-29T12:00:00Z',
      'previsao_solucao_em': '2026-10-01T15:00:00Z',
      'resolvido_em': null,
      'palavras_chave': ['falha', 'acesso', 'sistema'],
    },
    'requerente': {
      'nome_completo': 'Marcus Silva',
      'email': 'marcus@example.com',
      'departamento': 'Financeiro',
    },
    'tecnicos': [
      {'nome_completo': 'Técnica Ana', 'papel': 'tecnico'},
    ],
    'solucoes_ia': [
      'Confirme se está utilizando sua conta corporativa.',
      'Tente a recuperação oficial de senha.',
    ],
    'mensagens': [
      {
        'autor_nome': 'Marcus Silva',
        'autor_papel': 'requerente',
        'conteudo': 'Ainda sem acesso.',
        'criado_em': '2026-09-29T12:20:00Z',
      },
    ],
    'complementos': [
      {
        'autor_nome': 'Marcus Silva',
        'conteudo': 'A mensagem aparece após o login.',
        'criado_em': '2026-09-29T12:05:00Z',
        'anexos': [
          {'nome_arquivo': 'erro.png'},
        ],
      },
    ],
    'solucoes': [
      {
        'proposta_por_nome': 'Técnica Ana',
        'conteudo': 'Permissão revisada no grupo corporativo.',
        'estado': 'aguardando',
        'proposta_em': '2026-09-30T10:00:00Z',
      },
    ],
    'notas_internas': [
      {
        'autor_nome': 'Técnica Ana',
        'autor_papel': 'tecnico',
        'conteudo': 'Validar com select id na tabela de permissões.',
        'criado_em': '2026-09-29T13:00:00Z',
      },
    ],
    'sugestoes_ia_adicionais': [
      {
        'solicitado_por_nome': 'Técnica Ana',
        'criado_em': '2026-09-29T13:10:00Z',
        'sugestoes': [
          'Validar o grupo de autorização.',
          'Comparar o perfil com outro usuário da mesma função.',
        ],
      },
    ],
    'classificacao_ia': {
      'area_tecnica': 'Identidade e acesso',
      'complexidade': 'media',
      'prioridade_sugerida': 'alta',
      'confianca': 0.82,
      'causas': [
        {
          'tipo': 'hipotese',
          'descricao': 'Grupo de acesso ausente',
          'evidencia': 'mensagem de permissão',
        },
      ],
      'evidencias': ['Erro após o login.'],
      'informacoes_pendentes': ['Nome do sistema afetado.'],
      'encaminhar_especialista': false,
    },
    'analises_ia': [
      {
        'resumo_tecnico': 'Usuário sem vínculo ao grupo de autorização.',
        'causas': ['Grupo removido na última revisão.'],
        'evidencias': <String>[],
        'procedimentos': ['Verificar o grupo.', 'Reaplicar a permissão.'],
        'solucoes': ['Adicionar o usuário ao grupo corporativo.'],
        'encaminhar_especialista': false,
        'confianca': 0.7,
        'modelo_ia': 'groq/llama',
        'criado_em': '2026-09-29T13:20:00Z',
        'solicitado_por_nome': 'Técnica Ana',
      },
    ],
    'assistente_ia': [
      {
        'pergunta': 'Como validar a permissão?',
        'resposta': 'Compare os grupos do usuário.',
        'hipotese': 'Grupo ausente.',
        'passos': ['Abrir o console.'],
        'verificacao': 'O acesso é liberado.',
        'criado_em': '2026-09-29T13:30:00Z',
        'autor_nome': 'Técnica Ana',
      },
    ],
    'acesso_remoto_requerente': {
      'plataforma': 'anydesk',
      'codigo': '123 456 789',
    },
    'historico_previsoes': [
      {
        'definido_por_nome': 'Técnica Ana',
        'alterado_em': '2026-09-29T14:00:00Z',
        'previsao_anterior': null,
        'nova_previsao': '2026-10-01T15:00:00Z',
      },
    ],
  };
}
