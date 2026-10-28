begin;

-- A previsão é uma estimativa operacional. O valor atual fica no fato do
-- chamado para leitura rápida e todas as alterações são preservadas no
-- histórico, inclusive o valor anterior e o responsável pela mudança.
alter table public.chamados
  add column previsao_solucao_em timestamptz;

create table public.historico_previsoes_chamado (
  id uuid primary key default gen_random_uuid(),
  chamado_id uuid not null
    references public.chamados(id) on delete cascade,
  definido_por uuid not null
    references public.perfis(id) on delete restrict,
  previsao_anterior timestamptz,
  nova_previsao timestamptz not null,
  alterado_em timestamptz not null default now(),

  constraint historico_previsoes_alteracao_check
    check (
      previsao_anterior is null
      or previsao_anterior is distinct from nova_previsao
    )
);

create index historico_previsoes_chamado_data_idx
  on public.historico_previsoes_chamado(chamado_id, alterado_em desc);

alter table public.historico_previsoes_chamado enable row level security;
revoke all on public.historico_previsoes_chamado from anon, authenticated;

-- A fila detalhada reaproveita integralmente o escopo da fila vigente. Assim,
-- nome e departamento do requerente não ampliam o acesso por empresa ou área.
create function public.listar_fila_chamados_detalhada(
  limite_resultados integer default 50,
  deslocamento integer default 0
) returns table (
  id uuid,
  titulo text,
  descricao text,
  estado text,
  categoria text,
  origem text,
  criado_em timestamptz,
  previsao_solucao_em timestamptz,
  requerente_id uuid,
  requerente_nome text,
  requerente_departamento text
)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform public.exigir_acesso_sistema();

  return query
  select
    c.id,
    c.titulo,
    c.descricao,
    c.estado,
    c.categoria,
    c.origem,
    c.criado_em,
    c.previsao_solucao_em,
    c.requerente_id,
    r.nome_completo,
    r.departamento
  from public.listar_fila_chamados(
    limite_resultados,
    deslocamento
  ) c
  join public.perfis r on r.id = c.requerente_id
  order by c.criado_em desc, c.id;
end;
$$;
revoke all on function public.listar_fila_chamados_detalhada(integer, integer)
  from public, anon;
grant execute on function public.listar_fila_chamados_detalhada(integer, integer)
  to authenticated;

create function public.definir_previsao_solucao(
  chamado_alvo_id uuid,
  nova_previsao timestamptz
) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  perfil_atual public.perfis;
  chamado_atual public.chamados;
  alterado_em_atual timestamptz := now();
begin
  perform public.exigir_acesso_sistema();

  select * into perfil_atual
  from public.perfis p
  where p.id = (select auth.uid());

  select * into chamado_atual
  from public.chamados c
  where c.id = chamado_alvo_id
  for update;

  if perfil_atual.id is null
    or perfil_atual.estado <> 'ativo'
    or chamado_atual.id is null
    or perfil_atual.empresa_id <> chamado_atual.empresa_id
    or perfil_atual.id = chamado_atual.requerente_id
    or not (
      perfil_atual.papel = 'super_admin'
      or (
        perfil_atual.papel = 'tecnico'
        and exists (
          select 1
          from public.tecnicos_areas ta
          where ta.tecnico_id = perfil_atual.id
            and ta.area_codigo = chamado_atual.categoria
        )
      )
    ) then
    raise exception 'Acesso técnico ao chamado obrigatório'
      using errcode = '42501';
  end if;

  if chamado_atual.estado not in ('novo', 'em_andamento') then
    raise exception 'O chamado não aceita previsão neste estado'
      using errcode = '22023';
  end if;

  if nova_previsao is null or nova_previsao <= alterado_em_atual then
    raise exception 'A previsão de solução deve estar no futuro'
      using errcode = '22023';
  end if;

  if chamado_atual.previsao_solucao_em is not distinct from nova_previsao then
    raise exception 'A nova previsão deve ser diferente da previsão atual'
      using errcode = '22023';
  end if;

  update public.chamados
  set previsao_solucao_em = nova_previsao,
      estado = case
        when estado = 'novo' then 'em_andamento'
        else estado
      end
  where id = chamado_atual.id;

  insert into public.historico_previsoes_chamado(
    chamado_id,
    definido_por,
    previsao_anterior,
    nova_previsao,
    alterado_em
  ) values (
    chamado_atual.id,
    perfil_atual.id,
    chamado_atual.previsao_solucao_em,
    nova_previsao,
    alterado_em_atual
  );

  insert into public.chamados_tecnicos as atribuicao(
    chamado_id,
    tecnico_id,
    atribuido_em,
    ultima_interacao_em
  ) values (
    chamado_atual.id,
    perfil_atual.id,
    alterado_em_atual,
    alterado_em_atual
  )
  on conflict (chamado_id, tecnico_id)
  do update set ultima_interacao_em = greatest(
    atribuicao.ultima_interacao_em,
    excluded.ultima_interacao_em
  );

  return jsonb_build_object(
    'chamado_id', chamado_atual.id,
    'previsao_anterior', chamado_atual.previsao_solucao_em,
    'previsao_solucao_em', nova_previsao,
    'alterado_em', alterado_em_atual,
    'definido_por', perfil_atual.id,
    'definido_por_nome', perfil_atual.nome_completo
  );
end;
$$;
revoke all on function public.definir_previsao_solucao(uuid, timestamptz)
  from public, anon;
grant execute on function public.definir_previsao_solucao(uuid, timestamptz)
  to authenticated;

-- Mantém o contrato público do detalhe e acrescenta os novos dados após a
-- autorização já consolidada na implementação anterior.
alter function public.obter_detalhes_chamado_sem_onboarding(uuid)
  rename to obter_detalhes_chamado_antes_previsao;
revoke all on function public.obter_detalhes_chamado_antes_previsao(uuid)
  from public, anon, authenticated;

create function public.obter_detalhes_chamado_sem_onboarding(
  chamado_alvo_id uuid
) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  resultado jsonb;
  chamado_atual public.chamados;
  requerente_departamento text;
  historico jsonb;
begin
  resultado := public.obter_detalhes_chamado_antes_previsao(
    chamado_alvo_id
  );

  select * into chamado_atual
  from public.chamados c
  where c.id = chamado_alvo_id;

  select p.departamento into requerente_departamento
  from public.perfis p
  where p.id = chamado_atual.requerente_id;

  resultado := jsonb_set(
    resultado,
    '{chamado}',
    coalesce(resultado->'chamado', '{}'::jsonb) || jsonb_build_object(
      'previsao_solucao_em', chamado_atual.previsao_solucao_em
    ),
    true
  );

  resultado := jsonb_set(
    resultado,
    '{requerente}',
    coalesce(resultado->'requerente', '{}'::jsonb) || jsonb_build_object(
      'departamento', requerente_departamento
    ),
    true
  );

  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'id', h.id,
        'previsao_anterior', h.previsao_anterior,
        'nova_previsao', h.nova_previsao,
        'alterado_em', h.alterado_em,
        'definido_por_id', p.id,
        'definido_por_nome', p.nome_completo,
        'definido_por_papel', p.papel
      ) order by h.alterado_em desc, h.id
    ),
    '[]'::jsonb
  ) into historico
  from public.historico_previsoes_chamado h
  join public.perfis p on p.id = h.definido_por
  where h.chamado_id = chamado_alvo_id;

  return resultado || jsonb_build_object(
    'historico_previsoes', historico
  );
end;
$$;
revoke all on function public.obter_detalhes_chamado_sem_onboarding(uuid)
  from public, anon, authenticated;

-- Completa a distribuição com os quatro estados, inclusive quando o total for
-- zero. A contagem continua sendo a mesma já calculada para cada papel.
alter function public.obter_dashboard_sem_onboarding(integer)
  rename to obter_dashboard_antes_status_completos;
revoke all on function public.obter_dashboard_antes_status_completos(integer)
  from public, anon, authenticated;

create function public.obter_dashboard_sem_onboarding(
  periodo_dias integer default 30
) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  resultado jsonb;
  estados_completos jsonb;
begin
  resultado := public.obter_dashboard_antes_status_completos(periodo_dias);

  select jsonb_agg(
    jsonb_build_object(
      'estado', estados.estado,
      'total', coalesce((
        select (item.valor->>'total')::bigint
        from jsonb_array_elements(
          coalesce(resultado->'por_estado', '[]'::jsonb)
        ) as item(valor)
        where item.valor->>'estado' = estados.estado
        limit 1
      ), 0)
    ) order by estados.ordem
  ) into estados_completos
  from (
    values
      ('novo'::text, 1),
      ('em_andamento'::text, 2),
      ('solucionado'::text, 3),
      ('encerrado'::text, 4)
  ) estados(estado, ordem);

  return jsonb_set(
    resultado,
    '{por_estado}',
    coalesce(estados_completos, '[]'::jsonb),
    true
  );
end;
$$;
revoke all on function public.obter_dashboard_sem_onboarding(integer)
  from public, anon, authenticated;

commit;
