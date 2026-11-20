import 'package:flutter_test/flutter_test.dart';
import 'package:onsupport/core/models/project.dart';

ProjectTask _task({String creatorId = 'criador'}) => ProjectTask(
  id: 'tarefa-1',
  projectId: 'projeto-1',
  title: 'Configurar ambiente',
  stage: ProjectTaskStage.todo,
  createdAt: DateTime.utc(2026, 11, 1),
  updatedAt: DateTime.utc(2026, 11, 1),
  creatorId: creatorId,
);

void main() {
  test('quem criou a tarefa pode excluí-la', () {
    expect(_task().canBeDeletedBy(userId: 'criador', isAdmin: false), isTrue);
  });

  test('super-admin pode excluir tarefa de outra pessoa', () {
    expect(_task().canBeDeletedBy(userId: 'admin', isAdmin: true), isTrue);
  });

  test('outro participante não pode excluir', () {
    expect(_task().canBeDeletedBy(userId: 'outro', isAdmin: false), isFalse);
  });

  test('sem usuário identificado ou criador desconhecido, não exclui', () {
    expect(_task().canBeDeletedBy(userId: null, isAdmin: false), isFalse);
    expect(
      _task(creatorId: '').canBeDeletedBy(userId: '', isAdmin: false),
      isFalse,
    );
  });
}
