import 'package:flutter_test/flutter_test.dart';
import 'package:onsupport/core/models/queue_filter.dart';

void main() {
  test('filtros da fila mantêm contratos distintos com o banco', () {
    expect(QueueFilter.values.map((filter) => filter.databaseValue).toSet(), {
      'todos_ativos',
      'atribuidos_a_mim',
      'aguardando_atribuicao',
      'encerrados_por_mim',
    });
  });

  test('descrições explicam o objetivo operacional de cada aba', () {
    for (final filter in QueueFilter.values) {
      expect(filter.label.trim(), isNotEmpty);
      expect(filter.description.trim(), isNotEmpty);
    }
    expect(
      QueueFilter.closedByMe.description,
      contains('aprovada pelo requerente'),
    );
  });
}
