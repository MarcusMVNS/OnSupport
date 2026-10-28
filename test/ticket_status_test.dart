import 'package:flutter_test/flutter_test.dart';
import 'package:onsupport/core/models/ticket_status.dart';

void main() {
  test('TicketStatus expõe somente os quatro estados do ciclo de vida', () {
    expect(TicketStatus.values, hasLength(4));
    expect(
      TicketStatus.values.map((status) => status.databaseValue),
      ['novo', 'em_andamento', 'solucionado', 'encerrado'],
    );
  });

  test('TicketStatus converte os valores persistidos', () {
    expect(TicketStatus.fromDatabase('novo'), TicketStatus.newTicket);
    expect(TicketStatus.fromDatabase('em_andamento'), TicketStatus.inProgress);
    expect(TicketStatus.fromDatabase('solucionado'), TicketStatus.solved);
    expect(TicketStatus.fromDatabase('encerrado'), TicketStatus.closed);
    expect(
      () => TicketStatus.fromDatabase('aguardando_aprovacao'),
      throwsFormatException,
    );
  });
}
