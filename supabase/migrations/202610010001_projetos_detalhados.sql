begin;

alter table public.projetos
  add column estado text not null default 'ativo',
  add column encerrado_por uuid,
  add column encerrado_em timestamptz,
  add constraint projetos_estado_check
    check (estado in ('ativo', 'encerrado')),
  add constraint projetos_encerramento_check
    check (
      (estado = 'ativo' and encerrado_por is null and encerrado_em is null)
      or
      (estado = 'encerrado' and encerrado_por is not null and encerrado_em is not null)
    ),
  add constraint projetos_encerrado_por_empresa_fkey
    foreign key (encerrado_por, empresa_id)
    references public.perfis(id, empresa_id) on delete restrict;

alter table public.projetos_tarefas
  add column prazo_em timestamptz,
  add constraint projetos_tarefas_id_projeto_empresa_key
    unique (id, projeto_id, empresa_id);

create table public.projetos_tarefas_responsaveis (
  tarefa_id uuid not null,
  projeto_id uuid not null,
  participante_id uuid not null,
  empresa_id uuid not null,
  atribuido_por uuid not null,
  atribuido_em timestamptz not null default now(),
  primary key (tarefa_id, participante_id),
  constraint tarefas_responsaveis_tarefa_projeto_empresa_fkey
    foreign key (tarefa_id, projeto_id, empresa_id)
    references public.projetos_tarefas(id, projeto_id, empresa_id)
    on delete cascade,
  constraint tarefas_responsaveis_participante_projeto_fkey
    foreign key (projeto_id, participante_id)
    references public.projetos_participantes(projeto_id, participante_id)
    on delete cascade,
  constraint tarefas_responsaveis_participante_empresa_fkey
    foreign key (participante_id, empresa_id)
    references public.perfis(id, empresa_id) on delete cascade,
  constraint tarefas_responsaveis_atribuidor_empresa_fkey
    foreign key (atribuido_por, empresa_id)
    references public.perfis(id, empresa_id) on delete restrict
);

create table public.projetos_tarefas_historico (
  id uuid primary key default gen_random_uuid(),
  tarefa_id uuid not null,
  projeto_id uuid not null,
  empresa_id uuid not null,
  alterado_por uuid not null,
  tipo text not null,
  valor_anterior jsonb,
  valor_novo jsonb,
  criado_em timestamptz not null default now(),
  constraint tarefas_historico_tarefa_projeto_empresa_fkey
    foreign key (tarefa_id, projeto_id, empresa_id)
    references public.projetos_tarefas(id, projeto_id, empresa_id)
    on delete cascade,
  constraint tarefas_historico_autor_empresa_fkey
    foreign key (alterado_por, empresa_id)
    references public.perfis(id, empresa_id) on delete restrict,
  constraint tarefas_historico_tipo_check
    check (
      tipo in (
        'criacao',
        'etapa',
        'prazo',
        'responsavel_adicionado',
        'responsavel_removido'
      )
    )
);

create index tarefas_responsaveis_participante_idx
  on public.projetos_tarefas_responsaveis(participante_id, tarefa_id);
create index tarefas_historico_tarefa_idx
  on public.projetos_tarefas_historico(tarefa_id, criado_em desc, id);

alter table public.projetos_tarefas_responsaveis enable row level security;
alter table public.projetos_tarefas_historico enable row level security;

revoke all on
  public.projetos_tarefas_responsaveis,
  public.projetos_tarefas_historico
from anon, authenticated;
grant select on
  public.projetos_tarefas_responsaveis,
  public.projetos_tarefas_historico
to authenticated;

create policy tarefa_responsavel_leitura
on public.projetos_tarefas_responsaveis
for select to authenticated
using (public.pode_ler_projeto(projeto_id));

create policy tarefa_historico_leitura
on public.projetos_tarefas_historico
for select to authenticated
using (public.pode_ler_projeto(projeto_id));

create function public.registrar_historico_tarefa_projeto()
returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  autor_id uuid;
begin
  autor_id := coalesce((select auth.uid()), new.criado_por);

  if tg_op = 'INSERT' then
    insert into public.projetos_tarefas_historico(
      tarefa_id, projeto_id, empresa_id, alterado_por,
      tipo, valor_novo, criado_em
    ) values (
      new.id, new.projeto_id, new.empresa_id, autor_id,
      'criacao', to_jsonb(new.titulo), new.criado_em
    );
    return new;
  end if;

  if new.etapa is distinct from old.etapa then
    insert into public.projetos_tarefas_historico(
      tarefa_id, projeto_id, empresa_id, alterado_por,
      tipo, valor_anterior, valor_novo
    ) values (
      new.id, new.projeto_id, new.empresa_id, autor_id,
      'etapa', to_jsonb(old.etapa), to_jsonb(new.etapa)
    );
  end if;

  if new.prazo_em is distinct from old.prazo_em then
    insert into public.projetos_tarefas_historico(
      tarefa_id, projeto_id, empresa_id, alterado_por,
      tipo, valor_anterior, valor_novo
    ) values (
      new.id, new.projeto_id, new.empresa_id, autor_id,
      'prazo', to_jsonb(old.prazo_em), to_jsonb(new.prazo_em)
    );
  end if;

  return new;
end;
$$;
revoke all on function public.registrar_historico_tarefa_projeto()
  from public, anon, authenticated;

create trigger ao_registrar_historico_tarefa
after insert or update of etapa, prazo_em on public.projetos_tarefas
for each row execute function public.registrar_historico_tarefa_projeto();

create function public.registrar_historico_responsavel_tarefa()
returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  registro public.projetos_tarefas_responsaveis;
  autor_id uuid;
begin
  if tg_op = 'DELETE' then
    -- Nao tenta produzir um evento durante exclusoes em cascata do projeto.
    if pg_trigger_depth() > 1 then
      return old;
    end if;
    registro := old;
  else
    registro := new;
  end if;
  autor_id := coalesce((select auth.uid()), registro.atribuido_por);

  insert into public.projetos_tarefas_historico(
    tarefa_id, projeto_id, empresa_id, alterado_por,
    tipo, valor_anterior, valor_novo
  ) values (
    registro.tarefa_id,
    registro.projeto_id,
    registro.empresa_id,
    autor_id,
    case
      when tg_op = 'DELETE' then 'responsavel_removido'
      else 'responsavel_adicionado'
    end,
    case
      when tg_op = 'DELETE' then to_jsonb(registro.participante_id)
      else null
    end,
    case
      when tg_op = 'INSERT' then to_jsonb(registro.participante_id)
      else null
    end
  );

  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end;
$$;
revoke all on function public.registrar_historico_responsavel_tarefa()
  from public, anon, authenticated;

create trigger ao_registrar_historico_responsavel
after insert or delete on public.projetos_tarefas_responsaveis
for each row execute function public.registrar_historico_responsavel_tarefa();

-- Registra as tarefas já existentes como eventos iniciais antes de a nova
-- interface começar a produzir alterações detalhadas.
insert into public.projetos_tarefas_historico(
  tarefa_id,
  projeto_id,
  empresa_id,
  alterado_por,
  tipo,
  valor_novo,
  criado_em
)
select
  pt.id,
  pt.projeto_id,
  pt.empresa_id,
  pt.criado_por,
  'criacao',
  to_jsonb(pt.titulo),
  pt.criado_em
from public.projetos_tarefas pt;

create function public.responsaveis_tarefa_validos(
  projeto_alvo_id uuid,
  responsaveis uuid[]
) returns boolean
language sql stable security definer set search_path = '' as $$
  select not exists (
    select 1
    from unnest(coalesce(responsaveis, '{}'::uuid[])) item(participante_id)
    left join public.projetos_participantes pp
      on pp.projeto_id = projeto_alvo_id
      and pp.participante_id = item.participante_id
    left join public.perfis p
      on p.id = item.participante_id
      and p.empresa_id = pp.empresa_id
      and p.estado = 'ativo'
      and p.perfil_completo_em is not null
      and p.papel in ('tecnico', 'super_admin')
    where pp.participante_id is null
      or p.id is null
      or (
        p.papel = 'tecnico'
        and not exists (
          select 1
          from public.projetos pr
          join public.tecnicos_areas ta
            on ta.tecnico_id = p.id
            and ta.area_codigo = pr.area_codigo
          where pr.id = projeto_alvo_id
        )
      )
  );
$$;
revoke all on function public.responsaveis_tarefa_validos(uuid, uuid[])
  from public, anon, authenticated;

drop function public.listar_projetos();

create function public.listar_projetos()
returns table (
  id uuid,
  descricao text,
  detalhamento text,
  area_codigo text,
  area_nome text,
  data_inicio date,
  data_fim date,
  estado text,
  encerrado_em timestamptz,
  encerrado_por uuid,
  encerrado_por_nome text,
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
    pr.estado,
    pr.encerrado_em,
    pr.encerrado_por,
    encerrador.nome_completo,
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
    ), '[]'::jsonb),
    perfil_atual.papel = 'super_admin' and pr.estado = 'ativo'
  from public.projetos pr
  join public.areas_suporte a on a.codigo = pr.area_codigo
  left join public.perfis encerrador on encerrador.id = pr.encerrado_por
  where pr.empresa_id = perfil_atual.empresa_id
    and public.pode_ler_projeto(pr.id)
  order by
    case when pr.estado = 'ativo' then 0 else 1 end,
    pr.data_inicio desc,
    pr.criado_em desc,
    pr.id;
end;
$$;
revoke all on function public.listar_projetos() from public, anon;
grant execute on function public.listar_projetos() to authenticated;

create function public.listar_tarefas_projeto(projeto_alvo_id uuid)
returns table (
  id uuid,
  projeto_id uuid,
  titulo text,
  descricao text,
  etapa text,
  prazo_em timestamptz,
  criado_por uuid,
  criador_nome text,
  criado_em timestamptz,
  atualizado_em timestamptz,
  responsaveis jsonb,
  historico jsonb
)
language plpgsql stable security definer set search_path = '' as $$
declare
  perfil_atual public.perfis;
begin
  perform public.exigir_acesso_sistema();

  select * into perfil_atual
  from public.perfis p
  where p.id = (select auth.uid());

  if not public.pode_ler_projeto(projeto_alvo_id) then
    raise exception 'Projeto indisponível' using errcode = '42501';
  end if;

  return query
  select
    pt.id,
    pt.projeto_id,
    pt.titulo,
    pt.descricao,
    pt.etapa,
    pt.prazo_em,
    pt.criado_por,
    criador.nome_completo,
    pt.criado_em,
    pt.atualizado_em,
    coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'id', p.id,
          'nome_completo', p.nome_completo,
          'email', case
            when perfil_atual.papel = 'super_admin' then p.email
            else null
          end,
          'papel', p.papel
        ) order by p.nome_completo, p.id
      )
      from public.projetos_tarefas_responsaveis ptr
      join public.perfis p on p.id = ptr.participante_id
      where ptr.tarefa_id = pt.id
    ), '[]'::jsonb),
    coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'id', h.id,
          'tipo', h.tipo,
          'valor_anterior', h.valor_anterior,
          'valor_novo', h.valor_novo,
          'alterado_por', h.alterado_por,
          'alterado_por_nome', autor.nome_completo,
          'criado_em', h.criado_em
        ) order by h.criado_em desc, h.id desc
      )
      from public.projetos_tarefas_historico h
      join public.perfis autor on autor.id = h.alterado_por
      where h.tarefa_id = pt.id
    ), '[]'::jsonb)
  from public.projetos_tarefas pt
  join public.perfis criador on criador.id = pt.criado_por
  where pt.projeto_id = projeto_alvo_id
  order by pt.criado_em, pt.id;
end;
$$;
revoke all on function public.listar_tarefas_projeto(uuid) from public, anon;
grant execute on function public.listar_tarefas_projeto(uuid) to authenticated;

drop function public.criar_tarefa_projeto(uuid, text, text);

create function public.criar_tarefa_projeto(
  projeto_alvo_id uuid,
  novo_titulo text,
  nova_descricao text default null,
  novo_prazo_em timestamptz default null,
  novos_responsaveis uuid[] default '{}'
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  projeto_atual public.projetos;
  perfil_atual public.perfis;
  nova_tarefa_id uuid;
  titulo_normalizado text := btrim(coalesce(novo_titulo, ''));
  descricao_normalizada text := nullif(btrim(coalesce(nova_descricao, '')), '');
  responsaveis_normalizados uuid[];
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
  if projeto_atual.estado <> 'ativo' then
    raise exception 'Projeto encerrado não aceita novas tarefas'
      using errcode = '22023';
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

  select coalesce(array_agg(item.id order by item.id), '{}'::uuid[])
  into responsaveis_normalizados
  from (
    select distinct participante_id as id
    from unnest(coalesce(novos_responsaveis, '{}'::uuid[]))
      as responsavel(participante_id)
    where participante_id is not null
  ) item;

  if not public.responsaveis_tarefa_validos(
    projeto_atual.id,
    responsaveis_normalizados
  ) then
    raise exception 'Responsáveis da tarefa são inválidos para este projeto'
      using errcode = '22023';
  end if;

  insert into public.projetos_tarefas(
    projeto_id,
    empresa_id,
    titulo,
    descricao,
    prazo_em,
    criado_por
  ) values (
    projeto_atual.id,
    projeto_atual.empresa_id,
    titulo_normalizado,
    descricao_normalizada,
    novo_prazo_em,
    perfil_atual.id
  ) returning id into nova_tarefa_id;

  insert into public.projetos_tarefas_responsaveis(
    tarefa_id,
    projeto_id,
    participante_id,
    empresa_id,
    atribuido_por
  )
  select
    nova_tarefa_id,
    projeto_atual.id,
    item.responsavel_id,
    projeto_atual.empresa_id,
    perfil_atual.id
  from unnest(responsaveis_normalizados) item(responsavel_id);

  return nova_tarefa_id;
end;
$$;
revoke all on function public.criar_tarefa_projeto(
  uuid, text, text, timestamptz, uuid[]
) from public, anon;
grant execute on function public.criar_tarefa_projeto(
  uuid, text, text, timestamptz, uuid[]
) to authenticated;

create function public.atualizar_planejamento_tarefa(
  tarefa_alvo_id uuid,
  novo_prazo_em timestamptz,
  novos_responsaveis uuid[] default '{}'
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  tarefa_atual public.projetos_tarefas;
  projeto_atual public.projetos;
  perfil_atual public.perfis;
  responsaveis_normalizados uuid[];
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
    or not public.pode_ler_projeto(projeto_atual.id) then
    raise exception 'Tarefa indisponível' using errcode = '42501';
  end if;
  if projeto_atual.estado <> 'ativo' then
    raise exception 'Projeto encerrado não aceita alterações de tarefas'
      using errcode = '22023';
  end if;

  select coalesce(array_agg(item.id order by item.id), '{}'::uuid[])
  into responsaveis_normalizados
  from (
    select distinct participante_id as id
    from unnest(coalesce(novos_responsaveis, '{}'::uuid[]))
      as responsavel(participante_id)
    where participante_id is not null
  ) item;

  if not public.responsaveis_tarefa_validos(
    projeto_atual.id,
    responsaveis_normalizados
  ) then
    raise exception 'Responsáveis da tarefa são inválidos para este projeto'
      using errcode = '22023';
  end if;

  update public.projetos_tarefas
  set prazo_em = novo_prazo_em
  where id = tarefa_atual.id;

  delete from public.projetos_tarefas_responsaveis ptr
  where ptr.tarefa_id = tarefa_atual.id
    and not (ptr.participante_id = any(responsaveis_normalizados));

  insert into public.projetos_tarefas_responsaveis(
    tarefa_id,
    projeto_id,
    participante_id,
    empresa_id,
    atribuido_por
  )
  select
    tarefa_atual.id,
    projeto_atual.id,
    item.responsavel_id,
    projeto_atual.empresa_id,
    perfil_atual.id
  from unnest(responsaveis_normalizados) item(responsavel_id)
  on conflict (tarefa_id, participante_id) do nothing;
end;
$$;
revoke all on function public.atualizar_planejamento_tarefa(
  uuid, timestamptz, uuid[]
) from public, anon;
grant execute on function public.atualizar_planejamento_tarefa(
  uuid, timestamptz, uuid[]
) to authenticated;

create or replace function public.mover_tarefa_projeto(
  tarefa_alvo_id uuid,
  nova_etapa text
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  tarefa_atual public.projetos_tarefas;
  projeto_atual public.projetos;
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

  if tarefa_atual.id is null then
    raise exception 'Tarefa indisponível' using errcode = '42501';
  end if;

  select * into projeto_atual
  from public.projetos pr
  where pr.id = tarefa_atual.projeto_id
  for update;

  if projeto_atual.id is null
    or not public.pode_ler_projeto(projeto_atual.id) then
    raise exception 'Tarefa indisponível' using errcode = '42501';
  end if;
  if projeto_atual.estado <> 'ativo' then
    raise exception 'Projeto encerrado não aceita movimentação de tarefas'
      using errcode = '22023';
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

create function public.encerrar_projeto(projeto_alvo_id uuid)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  projeto_atual public.projetos;
  perfil_atual public.perfis;
begin
  perform public.exigir_acesso_sistema();

  select * into perfil_atual
  from public.perfis p
  where p.id = (select auth.uid());

  select * into projeto_atual
  from public.projetos pr
  where pr.id = projeto_alvo_id
    and pr.empresa_id = perfil_atual.empresa_id
  for update;

  if perfil_atual.papel <> 'super_admin'
    or projeto_atual.id is null then
    raise exception 'Acesso de super-admin obrigatório'
      using errcode = '42501';
  end if;
  if projeto_atual.estado = 'encerrado' then
    return;
  end if;
  if exists (
    select 1
    from public.projetos_tarefas pt
    where pt.projeto_id = projeto_atual.id
      and pt.etapa <> 'concluida'
  ) then
    raise exception 'Conclua todas as tarefas antes de encerrar o projeto'
      using errcode = '23514';
  end if;

  update public.projetos
  set estado = 'encerrado',
      encerrado_por = perfil_atual.id,
      encerrado_em = now()
  where id = projeto_atual.id;
end;
$$;
revoke all on function public.encerrar_projeto(uuid) from public, anon;
grant execute on function public.encerrar_projeto(uuid) to authenticated;

create function public.bloquear_edicao_projeto_encerrado()
returns trigger
language plpgsql set search_path = '' as $$
begin
  if old.estado = 'encerrado'
    and (
      new.descricao is distinct from old.descricao
      or new.detalhamento is distinct from old.detalhamento
      or new.area_codigo is distinct from old.area_codigo
      or new.data_inicio is distinct from old.data_inicio
      or new.data_fim is distinct from old.data_fim
    ) then
    raise exception 'Projeto encerrado não pode ser alterado'
      using errcode = '22023';
  end if;
  return new;
end;
$$;
revoke all on function public.bloquear_edicao_projeto_encerrado()
  from public, anon, authenticated;

create trigger aa_bloquear_edicao_projeto_encerrado
before update of descricao, detalhamento, area_codigo, data_inicio, data_fim
on public.projetos
for each row execute function public.bloquear_edicao_projeto_encerrado();

create function public.bloquear_participante_projeto_encerrado()
returns trigger
language plpgsql set search_path = '' as $$
declare
  projeto_alvo_id uuid := case
    when tg_op = 'DELETE' then old.projeto_id
    else new.projeto_id
  end;
begin
  -- Exclusões em cascata continuam disponíveis para manutenção administrativa.
  if tg_op = 'DELETE' and pg_trigger_depth() > 1 then
    return old;
  end if;
  if exists (
    select 1 from public.projetos pr
    where pr.id = projeto_alvo_id and pr.estado = 'encerrado'
  ) then
    raise exception 'Participantes de projeto encerrado não podem ser alterados'
      using errcode = '22023';
  end if;
  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end;
$$;
revoke all on function public.bloquear_participante_projeto_encerrado()
  from public, anon, authenticated;

create trigger aa_bloquear_participante_projeto_encerrado
before insert or update or delete on public.projetos_participantes
for each row execute function public.bloquear_participante_projeto_encerrado();

commit;
