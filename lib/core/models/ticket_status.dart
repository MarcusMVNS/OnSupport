enum TicketStatus {
  newTicket(databaseValue: 'novo', label: 'Novo'),
  inProgress(databaseValue: 'em_andamento', label: 'Em andamento'),
  solved(databaseValue: 'solucionado', label: 'Solucionado'),
  closed(databaseValue: 'encerrado', label: 'Encerrado');

  const TicketStatus({required this.databaseValue, required this.label});

  final String databaseValue;
  final String label;

  bool get isClosed => this == TicketStatus.closed;

  static TicketStatus fromDatabase(Object? value) => switch (value) {
    'novo' => TicketStatus.newTicket,
    'em_andamento' => TicketStatus.inProgress,
    'solucionado' => TicketStatus.solved,
    'encerrado' => TicketStatus.closed,
    _ => throw FormatException('Estado de chamado inválido: $value'),
  };
}
