begin;

-- Escopo canônico da fila. As consultas de cada aba reutilizam esta função
-- para manter empresa, papel e áreas técnicas em um único ponto.
create function public.escopo_fila_chamados()
returns setof public.chamados
language plpgsql stable security definer set search_path = '' as $$
declare
  perfil_atual public.perfis;
begin
  select * into perfil_atual
  from public.perfis p
  where p.id = (select auth.uid());

  if perfil_atual.id is null
    or perfil_atual.estado <> 'ativo'
    or perfil_atual.papel not in ('tecnico', 'super_admin') then
    raise exception 'Acesso à fila técnica obrigatório'
      using errcode = '42501';
  end if;

  if perfil_atual.papel = 'tecnico'
    and not exists (
      select 1
      from public.tecnicos_areas ta
      where ta.tecnico_id = perfil_atual.id
    ) then
    raise exception 'Área de atuação técnica obrigatória'
      using errcode = '42501';
  end if;

  return query
  select c.*
  from public.chamados c
  where c.empresa_id = perfil_atual.empresa_id
    and (
      perfil_atual.papel = 'super_admin'
      or exists (
        select 1
        from public.tecnicos_areas ta
        where ta.tecnico_id = perfil_atual.id
          and ta.area_codigo = c.categoria
      )
    );
end;
$$;
revoke all on function public.escopo_fila_chamados()
  from public, anon, authenticated;

create function public.listar_fila_chamados_filtrada(
  filtro text default 'atribuidos_a_mim',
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
declare
  filtro_normalizado text := lower(trim(coalesce(filtro, '')));
begin
  perform public.exigir_acesso_sistema();

  if filtro_normalizado not in (
    'todos_ativos',
    'atribuidos_a_mim',
    'aguardando_atribuicao',
    'encerrados_por_mim'
  ) then
    raise exception 'Filtro da fila inválido'
      using errcode = '22023';
  end if;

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
  from public.escopo_fila_chamados() c
  join public.perfis r on r.id = c.requerente_id
  where case filtro_normalizado
    when 'todos_ativos' then c.estado <> 'encerrado'
    when 'atribuidos_a_mim' then
      c.estado <> 'encerrado'
      and exists (
        select 1
        from public.chamados_tecnicos ct
        where ct.chamado_id = c.id
          and ct.tecnico_id = (select auth.uid())
      )
    when 'aguardando_atribuicao' then
      c.estado = 'novo'
      and not exists (
        select 1
        from public.chamados_tecnicos ct
        where ct.chamado_id = c.id
      )
    when 'encerrados_por_mim' then
      c.estado = 'encerrado'
      and exists (
        select 1
        from public.solucoes_chamado s
        where s.chamado_id = c.id
          and s.proposta_por = (select auth.uid())
          and s.estado = 'aceita'
      )
    else false
  end
  order by case
      when filtro_normalizado = 'encerrados_por_mim'
        then c.resolvido_em
      else c.criado_em
    end desc nulls last,
    c.id
  limit greatest(least(coalesce(limite_resultados, 50), 100), 1)
  offset greatest(coalesce(deslocamento, 0), 0);
end;
$$;
revoke all on function public.listar_fila_chamados_filtrada(
  text, integer, integer
) from public, anon;
grant execute on function public.listar_fila_chamados_filtrada(
  text, integer, integer
) to authenticated;

-- O contrato público existente continua disponível e passa a reutilizar o
-- mesmo escopo central usado pelas novas abas.
create or replace function public.listar_fila_chamados_sem_onboarding(
  limite_resultados integer default 50,
  deslocamento integer default 0
) returns setof public.chamados
language plpgsql stable security definer set search_path = '' as $$
begin
  return query
  select c.*
  from public.escopo_fila_chamados() c
  where c.estado <> 'encerrado'
  order by c.criado_em desc, c.id
  limit greatest(least(coalesce(limite_resultados, 50), 100), 1)
  offset greatest(coalesce(deslocamento, 0), 0);
end;
$$;
revoke all on function public.listar_fila_chamados_sem_onboarding(
  integer, integer
) from public, anon, authenticated;

-- A previsão precisa existir antes da proposta. A função anterior permanece
-- como implementação do fluxo e conserva todas as validações de área, estado,
-- atribuição e conteúdo da solução.
alter function public.propor_solucao_chamado_sem_onboarding(uuid, text)
  rename to propor_solucao_chamado_antes_previsao_obrigatoria;
revoke all on function public.propor_solucao_chamado_antes_previsao_obrigatoria(
  uuid, text
) from public, anon, authenticated;

create function public.propor_solucao_chamado_sem_onboarding(
  chamado_alvo_id uuid,
  nova_solucao text
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  previsao_atual timestamptz;
begin
  -- Valida o acesso ao chamado antes de consultar a previsão.
  perform public.obter_detalhes_chamado_antes_previsao(chamado_alvo_id);

  select c.previsao_solucao_em into previsao_atual
  from public.chamados c
  where c.id = chamado_alvo_id;

  if previsao_atual is null then
    raise exception 'Informe a previsão de solução antes de propor a solução'
      using errcode = '22023';
  end if;

  return public.propor_solucao_chamado_antes_previsao_obrigatoria(
    chamado_alvo_id,
    nova_solucao
  );
end;
$$;
revoke all on function public.propor_solucao_chamado_sem_onboarding(uuid, text)
  from public, anon, authenticated;

commit;
