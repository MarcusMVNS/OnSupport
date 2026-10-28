begin;

create table public.projetos (
  id uuid primary key default gen_random_uuid(),
  empresa_id uuid not null
    references public.empresas(id) on delete cascade,
  descricao text not null,
  detalhamento text not null,
  area_codigo text not null
    references public.areas_suporte(codigo)
    on update cascade on delete restrict,
  data_inicio date not null,
  data_fim date not null,
  criado_por uuid not null,
  criado_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now(),
  constraint projetos_id_empresa_key unique (id, empresa_id),
  constraint projetos_criador_empresa_fkey
    foreign key (criado_por, empresa_id)
    references public.perfis(id, empresa_id) on delete restrict,
  constraint projetos_descricao_check
    check (
      length(btrim(descricao)) between 3 and 160
      and descricao !~ E'[\n\r\t]'
    ),
  constraint projetos_detalhamento_check
    check (length(btrim(detalhamento)) between 3 and 4000),
  constraint projetos_periodo_check
    check (data_fim >= data_inicio)
);

create table public.projetos_participantes (
  projeto_id uuid not null,
  participante_id uuid not null,
  empresa_id uuid not null,
  atribuido_por uuid not null,
  atribuido_em timestamptz not null default now(),
  primary key (projeto_id, participante_id),
  constraint projetos_participantes_projeto_empresa_fkey
    foreign key (projeto_id, empresa_id)
    references public.projetos(id, empresa_id) on delete cascade,
  constraint projetos_participantes_perfil_empresa_fkey
    foreign key (participante_id, empresa_id)
    references public.perfis(id, empresa_id) on delete cascade,
  constraint projetos_participantes_atribuidor_empresa_fkey
    foreign key (atribuido_por, empresa_id)
    references public.perfis(id, empresa_id) on delete restrict
);

create index projetos_empresa_periodo_idx
  on public.projetos(empresa_id, data_inicio desc, data_fim desc);
create index projetos_empresa_area_idx
  on public.projetos(empresa_id, area_codigo, data_inicio desc);
create index projetos_participantes_usuario_idx
  on public.projetos_participantes(participante_id, projeto_id);

create function public.atualizar_data_projeto()
returns trigger
language plpgsql set search_path = '' as $$
begin
  new.atualizado_em := now();
  return new;
end;
$$;
revoke all on function public.atualizar_data_projeto()
  from public, anon, authenticated;

create trigger ao_atualizar_projeto
before update on public.projetos
for each row execute function public.atualizar_data_projeto();

alter table public.projetos enable row level security;
alter table public.projetos_participantes enable row level security;

revoke all on public.projetos, public.projetos_participantes
  from anon, authenticated;
grant select on public.projetos, public.projetos_participantes
  to authenticated;

create function public.pode_ler_projeto(projeto_alvo_id uuid)
returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1
    from public.projetos pr
    where pr.id = projeto_alvo_id
      and (
        public.eh_membro_empresa(
          pr.empresa_id,
          array['super_admin']
        )
        or (
          public.eh_membro_empresa(
            pr.empresa_id,
            array['tecnico']
          )
          and exists (
            select 1
            from public.projetos_participantes pp
            where pp.projeto_id = pr.id
              and pp.participante_id = (select auth.uid())
          )
        )
      )
  );
$$;
revoke all on function public.pode_ler_projeto(uuid) from public, anon;
grant execute on function public.pode_ler_projeto(uuid) to authenticated;

create policy projeto_leitura on public.projetos
for select to authenticated
using (public.pode_ler_projeto(id));

create policy projeto_participante_leitura
on public.projetos_participantes
for select to authenticated
using (public.pode_ler_projeto(projeto_id));

create function public.listar_projetos()
returns table (
  id uuid,
  descricao text,
  detalhamento text,
  area_codigo text,
  area_nome text,
  data_inicio date,
  data_fim date,
  criado_em timestamptz,
  atualizado_em timestamptz,
  participantes jsonb,
  pode_editar boolean
)
language plpgsql stable security definer set search_path = '' as $$
declare
  perfil_atual public.perfis;
begin
  perform public.exigir_acesso_sistema();

  select * into perfil_atual
  from public.perfis p
  where p.id = (select auth.uid());

  if perfil_atual.papel not in ('tecnico', 'super_admin') then
    raise exception 'Acesso ao módulo de projetos não autorizado'
      using errcode = '42501';
  end if;

  return query
  select
    pr.id,
    pr.descricao,
    pr.detalhamento,
    pr.area_codigo,
    a.nome as area_nome,
    pr.data_inicio,
    pr.data_fim,
    pr.criado_em,
    pr.atualizado_em,
    coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'id', p.id,
          'nome_completo', p.nome_completo,
          'email', case
            when perfil_atual.papel = 'super_admin' then p.email
            else null
          end,
          'papel', p.papel,
          'atribuido_em', pp.atribuido_em
        ) order by p.nome_completo, p.id
      )
      from public.projetos_participantes pp
      join public.perfis p on p.id = pp.participante_id
      where pp.projeto_id = pr.id
    ), '[]'::jsonb) as participantes,
    perfil_atual.papel = 'super_admin' as pode_editar
  from public.projetos pr
  join public.areas_suporte a on a.codigo = pr.area_codigo
  where pr.empresa_id = perfil_atual.empresa_id
    and (
      perfil_atual.papel = 'super_admin'
      or exists (
        select 1
        from public.projetos_participantes pp
        where pp.projeto_id = pr.id
          and pp.participante_id = perfil_atual.id
      )
    )
  order by pr.data_inicio desc, pr.criado_em desc, pr.id;
end;
$$;
revoke all on function public.listar_projetos() from public, anon;
grant execute on function public.listar_projetos() to authenticated;

create function public.listar_participantes_projeto_elegiveis(
  area_alvo text
) returns table (
  id uuid,
  nome_completo text,
  email text,
  papel text,
  areas text[]
)
language plpgsql stable security definer set search_path = '' as $$
declare
  perfil_atual public.perfis;
  area_normalizada text := lower(btrim(coalesce(area_alvo, '')));
begin
  perform public.exigir_acesso_sistema();

  select * into perfil_atual
  from public.perfis p
  where p.id = (select auth.uid());

  if perfil_atual.papel <> 'super_admin' then
    raise exception 'Acesso de super-admin obrigatório'
      using errcode = '42501';
  end if;

  if not exists (
    select 1
    from public.areas_suporte a
    where a.codigo = area_normalizada and a.ativo
  ) then
    raise exception 'Área de projeto inválida'
      using errcode = '22023';
  end if;

  return query
  select
    p.id,
    p.nome_completo,
    p.email,
    p.papel,
    case
      when p.papel = 'tecnico' then coalesce((
        select array_agg(ta.area_codigo order by a.ordem)
        from public.tecnicos_areas ta
        join public.areas_suporte a on a.codigo = ta.area_codigo
        where ta.tecnico_id = p.id
      ), '{}'::text[])
      else '{}'::text[]
    end as areas
  from public.perfis p
  where p.empresa_id = perfil_atual.empresa_id
    and p.estado = 'ativo'
    and p.perfil_completo_em is not null
    and (
      p.papel = 'super_admin'
      or (
        p.papel = 'tecnico'
        and exists (
          select 1
          from public.tecnicos_areas ta
          where ta.tecnico_id = p.id
            and ta.area_codigo = area_normalizada
        )
      )
    )
  order by
    case when p.papel = 'super_admin' then 0 else 1 end,
    p.nome_completo,
    p.id;
end;
$$;
revoke all on function public.listar_participantes_projeto_elegiveis(text)
  from public, anon;
grant execute on function public.listar_participantes_projeto_elegiveis(text)
  to authenticated;

create function public.salvar_projeto(
  nova_descricao text,
  novo_detalhamento text,
  nova_area_codigo text,
  nova_data_inicio date,
  nova_data_fim date,
  novos_participantes uuid[] default '{}',
  projeto_alvo_id uuid default null
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  perfil_atual public.perfis;
  projeto_atual public.projetos;
  projeto_salvo_id uuid;
  descricao_normalizada text := btrim(coalesce(nova_descricao, ''));
  detalhamento_normalizado text := btrim(coalesce(novo_detalhamento, ''));
  area_normalizada text := lower(btrim(coalesce(nova_area_codigo, '')));
  participantes_normalizados uuid[];
begin
  perform public.exigir_acesso_sistema();

  select * into perfil_atual
  from public.perfis p
  where p.id = (select auth.uid())
  for update;

  if perfil_atual.papel <> 'super_admin' then
    raise exception 'Acesso de super-admin obrigatório'
      using errcode = '42501';
  end if;

  if length(descricao_normalizada) not between 3 and 160
    or descricao_normalizada ~ E'[\n\r\t]' then
    raise exception
      'A descrição deve ter entre 3 e 160 caracteres, em uma única linha'
      using errcode = '22023';
  end if;

  if length(detalhamento_normalizado) not between 3 and 4000 then
    raise exception 'O detalhamento deve ter entre 3 e 4000 caracteres'
      using errcode = '22023';
  end if;

  if nova_data_inicio is null or nova_data_fim is null
    or nova_data_fim < nova_data_inicio then
    raise exception 'A data de fim deve ser igual ou posterior à data de início'
      using errcode = '22023';
  end if;

  if not exists (
    select 1
    from public.areas_suporte a
    where a.codigo = area_normalizada and a.ativo
  ) then
    raise exception 'Área de projeto inválida'
      using errcode = '22023';
  end if;

  select coalesce(array_agg(item.id order by item.id), '{}'::uuid[])
  into participantes_normalizados
  from (
    select distinct participante_id as id
    from unnest(coalesce(novos_participantes, '{}'::uuid[]))
      as participante(participante_id)
    where participante_id is not null
  ) item;

  if exists (
    select 1
    from unnest(participantes_normalizados) item(participante_id)
    left join public.perfis p
      on p.id = item.participante_id
      and p.empresa_id = perfil_atual.empresa_id
      and p.estado = 'ativo'
      and p.perfil_completo_em is not null
      and p.papel in ('tecnico', 'super_admin')
    where p.id is null
      or (
        p.papel = 'tecnico'
        and not exists (
          select 1
          from public.tecnicos_areas ta
          where ta.tecnico_id = p.id
            and ta.area_codigo = area_normalizada
        )
      )
  ) then
    raise exception
      'Todos os técnicos participantes devem atuar na área do projeto'
      using errcode = '22023';
  end if;

  if projeto_alvo_id is null then
    insert into public.projetos(
      empresa_id,
      descricao,
      detalhamento,
      area_codigo,
      data_inicio,
      data_fim,
      criado_por
    ) values (
      perfil_atual.empresa_id,
      descricao_normalizada,
      detalhamento_normalizado,
      area_normalizada,
      nova_data_inicio,
      nova_data_fim,
      perfil_atual.id
    ) returning id into projeto_salvo_id;
  else
    select * into projeto_atual
    from public.projetos pr
    where pr.id = projeto_alvo_id
      and pr.empresa_id = perfil_atual.empresa_id
    for update;

    if projeto_atual.id is null then
      raise exception 'Projeto indisponível' using errcode = '42501';
    end if;

    update public.projetos
    set descricao = descricao_normalizada,
        detalhamento = detalhamento_normalizado,
        area_codigo = area_normalizada,
        data_inicio = nova_data_inicio,
        data_fim = nova_data_fim
    where id = projeto_atual.id
    returning id into projeto_salvo_id;
  end if;

  delete from public.projetos_participantes
  where projeto_id = projeto_salvo_id;

  insert into public.projetos_participantes(
    projeto_id,
    participante_id,
    empresa_id,
    atribuido_por
  )
  select
    projeto_salvo_id,
    item.participante_id,
    perfil_atual.empresa_id,
    perfil_atual.id
  from unnest(participantes_normalizados) item(participante_id);

  return projeto_salvo_id;
end;
$$;
revoke all on function public.salvar_projeto(
  text, text, text, date, date, uuid[], uuid
) from public, anon;
grant execute on function public.salvar_projeto(
  text, text, text, date, date, uuid[], uuid
) to authenticated;

commit;
