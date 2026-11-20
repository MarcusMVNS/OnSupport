begin;

-- Exclusão de tarefa do Kanban de projetos.
--
-- Regra: o super-admin da empresa exclui qualquer tarefa; os demais
-- participantes excluem somente as tarefas que criaram. Projetos encerrados
-- não aceitam exclusão, como já acontece com as demais alterações de tarefas.
-- Histórico e responsáveis da tarefa saem junto (on delete cascade). O gatilho
-- de histórico de responsáveis ignora exclusões em cascata (pg_trigger_depth).
create function public.excluir_tarefa_projeto(tarefa_alvo_id uuid)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  perfil_atual public.perfis;
  tarefa_atual public.projetos_tarefas;
  projeto_atual public.projetos;
begin
  perform public.exigir_acesso_sistema();

  select * into perfil_atual
  from public.perfis p
  where p.id = (select auth.uid());

  select * into tarefa_atual
  from public.projetos_tarefas pt
  where pt.id = tarefa_alvo_id
  for update;

  if tarefa_atual.id is null then
    raise exception 'Tarefa indisponível' using errcode = '42501';
  end if;

  select * into projeto_atual
  from public.projetos pr
  where pr.id = tarefa_atual.projeto_id
  for update;

  if projeto_atual.id is null
    or projeto_atual.empresa_id <> perfil_atual.empresa_id
    or not public.pode_ler_projeto(projeto_atual.id) then
    raise exception 'Tarefa indisponível' using errcode = '42501';
  end if;
  if projeto_atual.estado <> 'ativo' then
    raise exception 'Projeto encerrado não aceita exclusão de tarefas'
      using errcode = '22023';
  end if;
  if perfil_atual.papel <> 'super_admin'
    and tarefa_atual.criado_por <> perfil_atual.id then
    raise exception
      'Somente quem criou a tarefa ou o super-admin pode excluí-la'
      using errcode = '42501';
  end if;

  delete from public.projetos_tarefas
  where id = tarefa_atual.id;
end;
$$;
revoke all on function public.excluir_tarefa_projeto(uuid) from public, anon;
grant execute on function public.excluir_tarefa_projeto(uuid) to authenticated;

commit;
