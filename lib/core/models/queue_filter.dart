enum QueueFilter {
  allActive(
    databaseValue: 'todos_ativos',
    label: 'Visão geral',
    description: 'Todos os chamados ativos disponíveis para a equipe.',
  ),
  assignedToMe(
    databaseValue: 'atribuidos_a_mim',
    label: 'Meus atendimentos',
    description: 'Chamados ativos em que você já atuou e está atribuído.',
  ),
  awaitingAssignment(
    databaseValue: 'aguardando_atribuicao',
    label: 'Disponíveis para atendimento',
    description: 'Chamados novos que ainda não possuem responsável.',
  ),
  closedByMe(
    databaseValue: 'encerrados_por_mim',
    label: 'Encerrados por mim',
    description:
        'Chamados cuja solução enviada por você foi aprovada pelo requerente.',
  );

  const QueueFilter({
    required this.databaseValue,
    required this.label,
    required this.description,
  });

  final String databaseValue;
  final String label;
  final String description;
}
