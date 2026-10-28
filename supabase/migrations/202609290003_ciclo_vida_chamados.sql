begin;

-- Converte os cinco estados anteriores para o ciclo oficial de quatro etapas.
-- Em análise representava apenas a entrada da triagem na fila e, portanto,
-- passa a ser Novo até a primeira interação de um técnico.
drop index if exists public.chamados_resolvidos_empresa_idx;

alter table public.chamados
  drop constraint chamados_estado_check,
  drop constraint chamados_resolucao_check,
  alter column estado drop default;

update public.chamados
set estado = case estado
  when 'aberto' then 'novo'
  when 'em_analise' then 'novo'
  when 'em_andamento' then 'em_andamento'
  when 'aguardando_aprovacao' then 'solucionado'
  when 'resolvido' then 'encerrado'
  else estado
end;

alter table public.chamados
  alter column estado set default 'novo',
  add constraint chamados_estado_check
    check (estado in ('novo', 'em_andamento', 'solucionado', 'encerrado')),
  add constraint chamados_resolucao_check
    check (
      (
        estado = 'encerrado'
        and resolvido_por is not null
        and resolvido_em is not null
      )
      or (
        estado <> 'encerrado'
        and resolvido_por is null
        and resolvido_em is null
      )
    );

create index chamados_encerrados_empresa_idx
  on public.chamados(empresa_id, resolvido_em desc)
  where estado = 'encerrado';

-- As funções abaixo já possuem contratos públicos consumidos pelo Flutter.
-- A migração preserva assinaturas, permissões e regras de autorização e troca
-- somente os literais do estado em suas definições vigentes. A lista explícita
-- impede alterações acidentais em funções que não pertencem ao ciclo.
create function public.migrar_estados_funcao_chamado(funcao_alvo regprocedure)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  definicao text;
begin
  select pg_catalog.pg_get_functiondef(funcao_alvo) into definicao;
  if definicao is null then
    raise exception 'Função do ciclo de chamados não encontrada: %', funcao_alvo
      using errcode = '42883';
  end if;

  definicao := replace(definicao, '''resolvidos_ia''', '''encerrados_ia''');
  definicao := replace(definicao, '''resolvidos''', '''encerrados''');
  definicao := replace(definicao, '''aguardando_aprovacao''', '''solucionado''');
  definicao := replace(definicao, '''resolvido''', '''encerrado''');
  definicao := replace(definicao, '''em_analise''', '''novo''');
  definicao := replace(definicao, '''aberto''', '''novo''');
  definicao := replace(definicao, 'Resolvidos', 'Encerrados');
  definicao := replace(definicao, 'Resolvido', 'Encerrado');

  execute definicao;
end;
$$;
revoke all on function public.migrar_estados_funcao_chamado(regprocedure)
  from public, anon, authenticated;

select public.migrar_estados_funcao_chamado(
  'public.atribuir_tecnico_ao_interagir()'::regprocedure
);
select public.migrar_estados_funcao_chamado(
  'public.propor_solucao_chamado_sem_onboarding(uuid,text)'::regprocedure
);
select public.migrar_estados_funcao_chamado(
  'public.avaliar_solucao_chamado_sem_onboarding(uuid,boolean,text)'::regprocedure
);
select public.migrar_estados_funcao_chamado(
  'public.finalizar_triagem_sem_onboarding(uuid,boolean)'::regprocedure
);
select public.migrar_estados_funcao_chamado(
  'public.listar_fila_chamados_sem_onboarding(integer,integer)'::regprocedure
);
select public.migrar_estados_funcao_chamado(
  'public.buscar_chamados_semelhantes_sem_onboarding(uuid,integer,integer)'::regprocedure
);
select public.migrar_estados_funcao_chamado(
  'public.obter_dashboard_sem_onboarding(integer)'::regprocedure
);
select public.migrar_estados_funcao_chamado(
  'public.obter_resumo_empresa()'::regprocedure
);
select public.migrar_estados_funcao_chamado(
  'public.atualizar_empresa(text,text,text,text,text,text,text,text,text,text,text,text,text,text,text)'::regprocedure
);

do $$
declare
  definicao text;
  funcao_alvo regprocedure;
begin
  foreach funcao_alvo in array array[
    'public.atribuir_tecnico_ao_interagir()'::regprocedure,
    'public.propor_solucao_chamado_sem_onboarding(uuid,text)'::regprocedure,
    'public.avaliar_solucao_chamado_sem_onboarding(uuid,boolean,text)'::regprocedure,
    'public.finalizar_triagem_sem_onboarding(uuid,boolean)'::regprocedure,
    'public.listar_fila_chamados_sem_onboarding(integer,integer)'::regprocedure,
    'public.buscar_chamados_semelhantes_sem_onboarding(uuid,integer,integer)'::regprocedure,
    'public.obter_dashboard_sem_onboarding(integer)'::regprocedure,
    'public.obter_resumo_empresa()'::regprocedure,
    'public.atualizar_empresa(text,text,text,text,text,text,text,text,text,text,text,text,text,text,text)'::regprocedure
  ] loop
    definicao := pg_catalog.pg_get_functiondef(funcao_alvo);
    if definicao like '%''aberto''%'
      or definicao like '%''em_analise''%'
      or definicao like '%''aguardando_aprovacao''%'
      or definicao like '%''resolvido''%' then
      raise exception 'A função % ainda referencia um estado legado', funcao_alvo;
    end if;
  end loop;
end;
$$;

drop function public.migrar_estados_funcao_chamado(regprocedure);

drop policy if exists mensagem_criacao on public.mensagens_chamado;
create policy mensagem_criacao on public.mensagens_chamado
for insert to authenticated
with check (
  autor_id = (select auth.uid())
  and exists (
    select 1
    from public.chamados c
    where c.id = chamado_id
      and c.estado <> 'encerrado'
  )
);

commit;
