-- Revisão do banco (14/11/2026).
--
-- Resultado da análise: as 26 tabelas estão em uso (várias só via RPC, de
-- propósito). Esta migração remove apenas funções sem nenhuma referência e
-- cria índices para chaves estrangeiras sem índice de cobertura.
--
-- Mantido de propósito:
-- * Índices "não usados": o volume atual é pequeno demais para o PostgreSQL
--   preferir índices; eles foram criados para filas, dashboard e busca.
-- * chamados_palavras_chave, historico_previsoes_chamado e palavras_chave têm
--   RLS sem políticas: o cliente não lê essas tabelas, só as RPCs protegidas.
-- * Cadeias obter_detalhes_chamado_antes_* : cada camada acrescenta dados à
--   anterior e todas continuam em uso (sem permissão de execução direta).
begin;

-- ---------------------------------------------------------------------------
-- Funções sem nenhuma referência (app, Edge Function, outras funções,
-- políticas ou gatilhos). As duas da fila ainda eram executáveis pelo cliente.
drop function public.listar_fila_chamados_detalhada(integer, integer);
drop function public.listar_fila_chamados(integer, integer);
drop function public.atualizar_empresa_sem_onboarding(text, text, text);
drop function public.obter_resumo_empresa_sem_onboarding();

-- ---------------------------------------------------------------------------
-- Índices para chaves estrangeiras (exclusões/atualizações em perfis, empresas
-- e áreas deixam de varrer as tabelas filhas; joins por autor ficam indexados).
create index if not exists analises_ia_chamado_empresa_idx on public.analises_ia_chamado (empresa_id);
create index if not exists anexos_chamado_enviado_por_idx on public.anexos_chamado (enviado_por);
create index if not exists areas_suporte_dominio_idx on public.areas_suporte (dominio_codigo);
create index if not exists assistente_ia_chamado_empresa_idx on public.assistente_ia_chamado (empresa_id);
create index if not exists chamados_categoria_idx on public.chamados (categoria);
create index if not exists chamados_requerente_empresa_idx on public.chamados (requerente_id, empresa_id);
create index if not exists complementos_chamado_autor_idx on public.complementos_chamado (autor_id);
create index if not exists historico_previsoes_definido_por_idx on public.historico_previsoes_chamado (definido_por);
create index if not exists mensagens_chamado_autor_idx on public.mensagens_chamado (autor_id);
create index if not exists notas_internas_chamado_autor_idx on public.notas_internas_chamado (autor_id);
create index if not exists projetos_area_idx on public.projetos (area_codigo);
create index if not exists projetos_criador_empresa_idx on public.projetos (criado_por, empresa_id);
create index if not exists projetos_encerrado_por_empresa_idx on public.projetos (encerrado_por, empresa_id);
create index if not exists projetos_participantes_atribuidor_idx on public.projetos_participantes (atribuido_por, empresa_id);
create index if not exists projetos_participantes_perfil_idx on public.projetos_participantes (participante_id, empresa_id);
create index if not exists projetos_participantes_projeto_idx on public.projetos_participantes (projeto_id, empresa_id);
create index if not exists projetos_tarefas_criador_idx on public.projetos_tarefas (criado_por, empresa_id);
create index if not exists projetos_tarefas_projeto_empresa_idx on public.projetos_tarefas (projeto_id, empresa_id);
create index if not exists tarefas_historico_autor_idx on public.projetos_tarefas_historico (alterado_por, empresa_id);
create index if not exists tarefas_historico_tarefa_projeto_idx on public.projetos_tarefas_historico (tarefa_id, projeto_id, empresa_id);
create index if not exists tarefas_responsaveis_atribuidor_idx on public.projetos_tarefas_responsaveis (atribuido_por, empresa_id);
create index if not exists tarefas_responsaveis_participante_empresa_idx on public.projetos_tarefas_responsaveis (participante_id, empresa_id);
create index if not exists tarefas_responsaveis_projeto_participante_idx on public.projetos_tarefas_responsaveis (projeto_id, participante_id);
create index if not exists tarefas_responsaveis_tarefa_projeto_idx on public.projetos_tarefas_responsaveis (tarefa_id, projeto_id, empresa_id);
create index if not exists triagens_ia_categoria_idx on public.triagens_ia (categoria);
create index if not exists triagens_ia_requerente_empresa_idx on public.triagens_ia (requerente_id, empresa_id);

-- ---------------------------------------------------------------------------
-- Documenta as tabelas que o cliente nunca lê diretamente.
comment on table public.chamados_palavras_chave is
  'Associação chamado ↔ palavra-chave. RLS sem políticas: acesso só via RPCs protegidas.';
comment on table public.palavras_chave is
  'Palavras-chave normalizadas dos títulos. RLS sem políticas: acesso só via RPCs protegidas.';
comment on table public.historico_previsoes_chamado is
  'Histórico auditável das previsões de solução. RLS sem políticas: acesso só via RPCs protegidas.';

commit;
