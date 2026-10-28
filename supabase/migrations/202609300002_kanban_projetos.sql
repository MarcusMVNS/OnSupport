begin;

create table public.projetos_tarefas (
  id uuid primary key default gen_random_uuid(),
  projeto_id uuid not null,
  empresa_id uuid not null,
  titulo text not null,
  descricao text,
  etapa text not null default 'a_fazer',
  criado_por uuid not null,
  criado_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now(),
  constraint projetos_tarefas_projeto_empresa_fkey
    foreign key (projeto_id, empresa_id)
    references public.projetos(id, empresa_id) on delete cascade,
  constraint projetos_tarefas_criador_empresa_fkey
    foreign key (criado_por, empresa_id)
    references public.perfis(id, empresa_id) on delete restrict,
  constraint projetos_tarefas_titulo_check
    check (
      length(btrim(titulo)) between 3 and 160
      and titulo !~ E'[\n\r\t]'
    ),
  constraint projetos_tarefas_descricao_check
    check (
      descricao is null
      or length(btrim(descricao)) between 3 and 1000
    ),
  constraint projetos_tarefas_etapa_check
    check (etapa in ('a_fazer', 'em_andamento', 'concluida'))
);

create index projetos_tarefas_quadro_idx
  on public.projetos_tarefas(projeto_id, etapa, criado_em, id);
create index projetos_tarefas_empresa_idx
  on public.projetos_tarefas(empresa_id, atualizado_em desc);

create function public.atualizar_data_tarefa_projeto()
returns trigger
language plpgsql set search_path = '' as $$
begin
  new.atualizado_em := now();
  return new;
end;
$$;
revoke all on function public.atualizar_data_tarefa_projeto()
  from public, anon, authenticated;

create trigger ao_atualizar_tarefa_projeto
before update on public.projetos_tarefas
for each row execute function public.atualizar_data_tarefa_projeto();

-- Além de estar atribuído, o técnico precisa continuar vinculado à área do
-- projeto. Isso revoga automaticamente a leitura quando sua atuação muda.
create or replace function public.pode_ler_projeto(projeto_alvo_id uuid)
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
            join public.tecnicos_areas ta
              on ta.tecnico_id = pp.participante_id
              and ta.area_codigo = pr.area_codigo
            where pp.projeto_id = pr.id
              and pp.participante_id = (select auth.uid())
          )
        )
      )
  );
$$;
revoke all on function public.pode_ler_projeto(uuid) from public, anon;
grant execute on function public.pode_ler_projeto(uuid) to authenticated;

-- A listagem usa a mesma função aplicada pelas políticas RLS. Assim, a aba e
-- o acesso direto às tabelas compartilham uma única regra de autorização.
create or replace function public.listar_projetos()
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
    and public.pode_ler_projeto(pr.id)
  order by pr.data_inicio desc, pr.criado_em desc, pr.id;
end;
$$;
revoke all on function public.listar_projetos() from public, anon;
grant execute on function public.listar_projetos() to authenticated;

alter table public.projetos_tarefas enable row level security;

revoke all on public.projetos_tarefas from anon, authenticated;
grant select on public.projetos_tarefas to authenticated;

create policy projeto_tarefa_leitura on public.projetos_tarefas
for select to authenticated
using (public.pode_ler_projeto(projeto_id));

create function public.criar_tarefa_projeto(
  projeto_alvo_id uuid,
  novo_titulo text,
  nova_descricao text default null
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  projeto_atual public.projetos;
  perfil_atual public.perfis;
  nova_tarefa_id uuid;
  titulo_normalizado text := btrim(coalesce(novo_titulo, ''));
  descricao_normalizada text := nullif(btrim(coalesce(nova_descricao, '')), '');
begin
  perform public.exigir_acesso_sistema();

  select * into perfil_atual
  from public.perfis p
  where p.id = (select auth.uid());

  select * into projeto_atual
  from public.projetos pr
  where pr.id = projeto_alvo_id
  for update;

  if projeto_atual.id is null
    or not public.pode_ler_projeto(projeto_atual.id) then
    raise exception 'Projeto indisponível' using errcode = '42501';
  end if;

  if length(titulo_normalizado) not between 3 and 160
    or titulo_normalizado ~ E'[\n\r\t]' then
    raise exception
      'O título da tarefa deve ter entre 3 e 160 caracteres, em uma única linha'
      using errcode = '22023';
  end if;

  if descricao_normalizada is not null
    and length(descricao_normalizada) not between 3 and 1000 then
    raise exception 'A descrição da tarefa deve ter entre 3 e 1000 caracteres'
      using errcode = '22023';
  end if;

  insert into public.projetos_tarefas(
    projeto_id,
    empresa_id,
    titulo,
    descricao,
    criado_por
  ) values (
    projeto_atual.id,
    projeto_atual.empresa_id,
    titulo_normalizado,
    descricao_normalizada,
    perfil_atual.id
  ) returning id into nova_tarefa_id;

  return nova_tarefa_id;
end;
$$;
revoke all on function public.criar_tarefa_projeto(uuid, text, text)
  from public, anon;
grant execute on function public.criar_tarefa_projeto(uuid, text, text)
  to authenticated;

create function public.mover_tarefa_projeto(
  tarefa_alvo_id uuid,
  nova_etapa text
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  tarefa_atual public.projetos_tarefas;
  etapa_normalizada text := lower(btrim(coalesce(nova_etapa, '')));
begin
  perform public.exigir_acesso_sistema();

  if etapa_normalizada not in ('a_fazer', 'em_andamento', 'concluida') then
    raise exception 'Etapa de tarefa inválida' using errcode = '22023';
  end if;

  select * into tarefa_atual
  from public.projetos_tarefas pt
  where pt.id = tarefa_alvo_id
  for update;

  if tarefa_atual.id is null
    or not public.pode_ler_projeto(tarefa_atual.projeto_id) then
    raise exception 'Tarefa indisponível' using errcode = '42501';
  end if;

  if tarefa_atual.etapa = etapa_normalizada then
    return;
  end if;

  update public.projetos_tarefas
  set etapa = etapa_normalizada
  where id = tarefa_atual.id;
end;
$$;
revoke all on function public.mover_tarefa_projeto(uuid, text)
  from public, anon;
grant execute on function public.mover_tarefa_projeto(uuid, text)
  to authenticated;

commit;
