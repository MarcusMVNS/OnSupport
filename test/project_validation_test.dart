import 'package:flutter_test/flutter_test.dart';
import 'package:onsupport/core/models/project.dart';
import 'package:onsupport/core/validation/project_validation.dart';

void main() {
  group('ProjectValidation', () {
    test('aceita os campos e o período válidos', () {
      expect(ProjectValidation.description('Implantação do ERP'), isNull);
      expect(
        ProjectValidation.details('Implantação planejada para a equipe.'),
        isNull,
      );
      expect(ProjectValidation.area('software'), isNull);
      expect(
        ProjectValidation.period(DateTime(2026, 10, 1), DateTime(2026, 10, 1)),
        isNull,
      );
    });

    test('rejeita descrição em branco, curta ou com quebra de linha', () {
      expect(ProjectValidation.description('  '), isNotNull);
      expect(ProjectValidation.description('AB'), isNotNull);
      expect(ProjectValidation.description('Projeto\nindevido'), isNotNull);
    });

    test('rejeita detalhamento, área e período incompletos', () {
      expect(ProjectValidation.details(''), isNotNull);
      expect(ProjectValidation.area(null), isNotNull);
      expect(ProjectValidation.period(null, DateTime(2026, 10, 2)), isNotNull);
      expect(
        ProjectValidation.period(DateTime(2026, 10, 2), DateTime(2026, 10, 1)),
        isNotNull,
      );
    });

    test('valida os campos mínimos de uma tarefa', () {
      expect(ProjectValidation.taskTitle('Configurar servidor'), isNull);
      expect(
        ProjectValidation.taskDescription('Preparar o ambiente de testes.'),
        isNull,
      );
      expect(ProjectValidation.taskDescription(''), isNull);
      expect(ProjectValidation.taskTitle('AB'), isNotNull);
      expect(ProjectValidation.taskTitle('Tarefa\ninválida'), isNotNull);
      expect(ProjectValidation.taskDescription('AB'), isNotNull);
    });
  });

  test('ProjectItem converte projeto e participantes tipados', () {
    final project = ProjectItem.fromJson({
      'id': '10000000-0000-0000-0000-000000000001',
      'descricao': 'Implantação do ERP',
      'detalhamento': 'Projeto de implantação corporativa.',
      'area_codigo': 'software',
      'area_nome': 'Sistemas e Software',
      'data_inicio': '2026-10-01',
      'data_fim': '2026-12-15',
      'estado': 'encerrado',
      'encerrado_em': '2026-12-16T18:30:00Z',
      'encerrado_por': '00000000-0000-0000-0000-000000000001',
      'encerrado_por_nome': 'Administrador',
      'criado_em': '2026-09-30T12:00:00Z',
      'atualizado_em': '2026-09-30T12:00:00Z',
      'pode_editar': false,
      'participantes': [
        {
          'id': '00000000-0000-0000-0000-000000000003',
          'nome_completo': 'Técnico A',
          'email': 'tecnico@test.invalid',
          'papel': 'tecnico',
          'areas': ['software'],
        },
      ],
    });

    expect(project.displayId, '#10000000');
    expect(project.areaCode, 'software');
    expect(project.canEdit, isFalse);
    expect(project.isClosed, isTrue);
    expect(project.closedByName, 'Administrador');
    expect(project.participants, hasLength(1));
    expect(project.participants.single.isTechnician, isTrue);
  });

  test('ProjectTask converte e movimenta etapas sem alterar o original', () {
    final task = ProjectTask.fromJson({
      'id': '20000000-0000-0000-0000-000000000001',
      'projeto_id': '10000000-0000-0000-0000-000000000001',
      'titulo': 'Configurar servidor',
      'descricao': 'Preparar o ambiente de homologação.',
      'etapa': 'a_fazer',
      'prazo_em': '2026-10-03T17:00:00Z',
      'criado_por': '00000000-0000-0000-0000-000000000001',
      'criador_nome': 'Administrador',
      'criado_em': '2026-09-30T12:00:00Z',
      'atualizado_em': '2026-09-30T12:00:00Z',
      'responsaveis': [
        {
          'id': '00000000-0000-0000-0000-000000000003',
          'nome_completo': 'Técnico A',
          'papel': 'tecnico',
        },
      ],
      'historico': [
        {
          'id': '30000000-0000-0000-0000-000000000001',
          'tipo': 'etapa',
          'valor_anterior': 'a_fazer',
          'valor_novo': 'em_andamento',
          'alterado_por': '00000000-0000-0000-0000-000000000003',
          'alterado_por_nome': 'Técnico A',
          'criado_em': '2026-10-01T13:00:00Z',
        },
      ],
    });
    final moved = task.copyWithStage(ProjectTaskStage.inProgress);

    expect(task.stage, ProjectTaskStage.todo);
    expect(moved.stage, ProjectTaskStage.inProgress);
    expect(moved.id, task.id);
    expect(task.creatorName, 'Administrador');
    expect(task.assignees.single.name, 'Técnico A');
    expect(task.history.single.type, ProjectTaskHistoryType.stage);
    expect(moved.assignees, task.assignees);
    expect(ProjectTaskStage.completed.databaseValue, 'concluida');
  });
}
