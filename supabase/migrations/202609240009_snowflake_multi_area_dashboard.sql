begin;

-- Dimensões normalizadas. Chamados funciona como o fato central e referencia
-- uma área; cada área pertence a um domínio, formando a ramificação snowflake.
create table public.dominios_suporte (
  codigo text primary key,
  nome text not null unique,
  ordem smallint not null unique,
  ativo boolean not null default true,
  constraint dominios_suporte_codigo_check
    check (codigo ~ '^[a-z][a-z0-9_]*$'),
  constraint dominios_suporte_nome_check
    check (length(trim(nome)) between 2 and 80)
);

create table public.areas_suporte (
  codigo text primary key,
  dominio_codigo text not null
    references public.dominios_suporte(codigo) on delete restrict,
  nome text not null unique,
  ordem smallint not null unique,
  ativo boolean not null default true,
  constraint areas_suporte_codigo_check
    check (codigo ~ '^[a-z][a-z0-9_]*$'),
  constraint areas_suporte_nome_check
    check (length(trim(nome)) between 2 and 80)
);

insert into public.dominios_suporte(codigo, nome, ordem) values
  ('infraestrutura', 'Infraestrutura', 1),
  ('aplicacoes', 'Aplicações e colaboração', 2),
  ('identidade', 'Identidade e acessos', 3),
  ('seguranca', 'Segurança da informação', 4),
  ('servicos_gerais', 'Serviços gerais de TI', 5);

insert into public.areas_suporte(
  codigo, dominio_codigo, nome, ordem
) values
  ('hardware', 'infraestrutura', 'Hardware', 1),
  ('rede', 'infraestrutura', 'Redes', 2),
  ('impressora', 'infraestrutura', 'Impressoras', 3),
  ('telefonia', 'infraestrutura', 'Telefonia', 4),
  ('software', 'aplicacoes', 'Software', 5),
  ('email', 'aplicacoes', 'E-mail', 6),
  ('acesso', 'identidade', 'Acessos', 7),
  ('seguranca', 'seguranca', 'Segurança da Informação', 8),
  ('outro_ti', 'servicos_gerais', 'Outros serviços de TI', 9);

revoke all on public.dominios_suporte, public.areas_suporte
  from anon, authenticated;
grant select on public.dominios_suporte, public.areas_suporte
  to authenticated;

alter table public.dominios_suporte enable row level security;
alter table public.areas_suporte enable row level security;
create policy dominio_suporte_leitura on public.dominios_suporte
for select to authenticated using (true);
create policy area_suporte_leitura on public.areas_suporte
for select to authenticated using (true);

alter table public.chamados
  drop constraint chamados_categoria_check,
  add constraint chamados_area_suporte_fkey
    foreign key (categoria)
    references public.areas_suporte(codigo) on update cascade;

alter table public.triagens_ia
  drop constraint triagens_ia_categoria_check,
  add constraint triagens_ia_area_suporte_fkey
    foreign key (categoria)
    references public.areas_suporte(codigo) on update cascade;

-- Relação N:N entre técnicos e áreas.
create table public.tecnicos_areas (
  tecnico_id uuid not null
    references public.perfis(id) on delete cascade,
  area_codigo text not null
    references public.areas_suporte(codigo) on update cascade on delete restrict,
  atribuido_em timestamptz not null default now(),
  primary key (tecnico_id, area_codigo)
);

insert into public.tecnicos_areas(tecnico_id, area_codigo)
select p.id, p.area_atuacao
from public.perfis p
where p.papel = 'tecnico'
  and p.area_atuacao is not null;

alter table public.tecnicos_areas enable row level security;
revoke all on public.tecnicos_areas from anon, authenticated;
grant select on public.tecnicos_areas to authenticated;

create function public.pode_ler_areas_tecnico(tecnico_alvo uuid)
returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1
    from public.perfis alvo
    join public.perfis leitor on leitor.id = (select auth.uid())
    where alvo.id = tecnico_alvo
      and (
        leitor.id = alvo.id
        or (
          leitor.estado = 'ativo'
          and leitor.papel = 'super_admin'
          and leitor.empresa_id = alvo.empresa_id
        )
      )
  );
$$;
revoke all on function public.pode_ler_areas_tecnico(uuid)
  from public, anon;
grant execute on function public.pode_ler_areas_tecnico(uuid)
  to authenticated;

create policy tecnico_area_leitura on public.tecnicos_areas
for select to authenticated
using (public.pode_ler_areas_tecnico(tecnico_id));

-- Palavras-chave em dimensão própria e ponte N:N para cumprir a primeira
-- forma normal. A ordem mantém a sequência em que o termo aparece no título.
create table public.palavras_chave (
  id bigint generated always as identity primary key,
  termo text not null unique,
  constraint palavras_chave_termo_check
    check (length(trim(termo)) between 2 and 80 and termo = lower(trim(termo)))
);

create table public.chamados_palavras_chave (
  chamado_id uuid not null
    references public.chamados(id) on delete cascade,
  palavra_chave_id bigint not null
    references public.palavras_chave(id) on delete restrict,
  ordem smallint not null,
  primary key (chamado_id, palavra_chave_id),
  unique (chamado_id, ordem),
  constraint chamados_palavras_chave_ordem_check
    check (ordem between 1 and 5)
);

insert into public.palavras_chave(termo)
select distinct lower(trim(item.termo))
from public.chamados c
cross join unnest(c.palavras_chave) as item(termo)
where length(trim(item.termo)) between 2 and 80
on conflict (termo) do nothing;

insert into public.chamados_palavras_chave(
  chamado_id, palavra_chave_id, ordem
)
select c.id, p.id, item.ordem::smallint
from public.chamados c
cross join unnest(c.palavras_chave) with ordinality as item(termo, ordem)
join public.palavras_chave p on p.termo = lower(trim(item.termo))
where item.ordem <= 5
on conflict do nothing;

alter table public.palavras_chave enable row level security;
alter table public.chamados_palavras_chave enable row level security;
revoke all on public.palavras_chave, public.chamados_palavras_chave
  from anon, authenticated;

drop trigger ao_definir_palavras_chave_chamado on public.chamados;
drop function public.definir_palavras_chave_chamado();

alter table public.chamados
  drop constraint chamados_palavras_chave_check,
  drop column palavras_chave;

create function public.obter_palavras_chave_chamado(chamado_alvo_id uuid)
returns text[]
language sql stable security definer set search_path = '' as $$
  select coalesce(
    array_agg(p.termo order by cp.ordem),
    '{}'::text[]
  )
  from public.chamados_palavras_chave cp
  join public.palavras_chave p on p.id = cp.palavra_chave_id
  where cp.chamado_id = chamado_alvo_id;
$$;
revoke all on function public.obter_palavras_chave_chamado(uuid)
  from public, anon, authenticated;

create function public.sincronizar_palavras_chave_chamado()
returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  delete from public.chamados_palavras_chave
  where chamado_id = new.id;

  insert into public.palavras_chave(termo)
  select item.termo
  from unnest(
    public.extrair_palavras_chave_titulo(new.titulo)
  ) as item(termo)
  where length(item.termo) <= 80
  on conflict (termo) do nothing;

  insert into public.chamados_palavras_chave(
    chamado_id, palavra_chave_id, ordem
  )
  select new.id, p.id, item.ordem::smallint
  from unnest(
    public.extrair_palavras_chave_titulo(new.titulo)
  ) with ordinality as item(termo, ordem)
  join public.palavras_chave p on p.termo = item.termo
  where length(item.termo) <= 80;

  return new;
end;
$$;
revoke all on function public.sincronizar_palavras_chave_chamado()
  from public, anon, authenticated;

create trigger ao_sincronizar_palavras_chave_chamado
after insert or update of titulo on public.chamados
for each row execute function public.sincronizar_palavras_chave_chamado();

-- Índices do fato central usados pelas filas e pelo dashboard.
create index chamados_empresa_estado_criado_idx
  on public.chamados(empresa_id, estado, criado_em desc);
create index chamados_requerente_estado_criado_idx
  on public.chamados(requerente_id, estado, criado_em desc);
create index chamados_empresa_area_estado_idx
  on public.chamados(empresa_id, categoria, estado, criado_em desc);
create index chamados_resolvidos_empresa_idx
  on public.chamados(empresa_id, resolvido_em desc)
  where estado = 'resolvido';
create index chamados_palavras_chave_palavra_idx
  on public.chamados_palavras_chave(palavra_chave_id, chamado_id);
create index tecnicos_areas_area_idx
  on public.tecnicos_areas(area_codigo, tecnico_id);
create index chamados_tecnicos_tecnico_chamado_idx
  on public.chamados_tecnicos(tecnico_id, chamado_id);
create index solucoes_proponente_estado_idx
  on public.solucoes_chamado(proposta_por, estado, avaliada_em desc);
create index perfis_empresa_papel_estado_idx
  on public.perfis(empresa_id, papel, estado);

create or replace function public.pode_atender_area(
  empresa_alvo uuid,
  categoria_alvo text
) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1
    from public.perfis p
    join public.tecnicos_areas ta on ta.tecnico_id = p.id
    where p.id = (select auth.uid())
      and p.empresa_id = empresa_alvo
      and p.estado = 'ativo'
      and p.papel = 'tecnico'
      and ta.area_codigo = categoria_alvo
  );
$$;
revoke all on function public.pode_atender_area(uuid, text)
  from public, anon;
grant execute on function public.pode_atender_area(uuid, text)
  to authenticated;

create or replace function public.listar_fila_chamados(
  limite_resultados integer default 50,
  deslocamento integer default 0
) returns setof public.chamados
language plpgsql stable security definer set search_path = '' as $$
declare
  perfil_atual public.perfis;
begin
  select * into perfil_atual
  from public.perfis p
  where p.id = (select auth.uid());

  if perfil_atual.id is null or perfil_atual.estado <> 'ativo' then
    raise exception 'Acesso de usuário ativo obrigatório'
      using errcode = '42501';
  end if;

  if perfil_atual.papel = 'super_admin' then
    return query
    select c.*
    from public.chamados c
    where c.empresa_id = perfil_atual.empresa_id
      and c.estado <> 'resolvido'
    order by c.criado_em desc
    limit greatest(least(coalesce(limite_resultados, 50), 100), 1)
    offset greatest(coalesce(deslocamento, 0), 0);
    return;
  end if;

  if perfil_atual.papel <> 'tecnico'
    or not exists (
      select 1 from public.tecnicos_areas ta
      where ta.tecnico_id = perfil_atual.id
    ) then
    raise exception 'Área de atuação técnica obrigatória'
      using errcode = '42501';
  end if;

  return query
  select c.*
  from public.chamados c
  where c.empresa_id = perfil_atual.empresa_id
    and exists (
      select 1
      from public.tecnicos_areas ta
      where ta.tecnico_id = perfil_atual.id
        and ta.area_codigo = c.categoria
    )
    and c.estado <> 'resolvido'
  order by c.criado_em desc
  limit greatest(least(coalesce(limite_resultados, 50), 100), 1)
  offset greatest(coalesce(deslocamento, 0), 0);
end;
$$;

create or replace function public.atribuir_tecnico_ao_interagir()
returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  perfil_autor public.perfis;
  chamado_atual public.chamados;
begin
  select * into perfil_autor
  from public.perfis p
  where p.id = new.autor_id;

  if perfil_autor.id is null or perfil_autor.estado <> 'ativo' then
    return new;
  end if;

  select * into chamado_atual
  from public.chamados c
  where c.id = new.chamado_id
  for update;

  if chamado_atual.id is null
    or chamado_atual.empresa_id <> perfil_autor.empresa_id
    or chamado_atual.requerente_id = perfil_autor.id then
    return new;
  end if;

  if perfil_autor.papel = 'super_admin' then
    if chamado_atual.estado in ('aberto', 'em_analise') then
      update public.chamados set estado = 'em_andamento'
      where id = chamado_atual.id;
    end if;
    return new;
  end if;

  if perfil_autor.papel <> 'tecnico'
    or not exists (
      select 1
      from public.tecnicos_areas ta
      where ta.tecnico_id = perfil_autor.id
        and ta.area_codigo = chamado_atual.categoria
    ) then
    return new;
  end if;

  insert into public.chamados_tecnicos(
    chamado_id, tecnico_id, atribuido_em, ultima_interacao_em
  ) values (
    new.chamado_id, new.autor_id, now(), now()
  )
  on conflict (chamado_id, tecnico_id)
  do update set ultima_interacao_em = excluded.ultima_interacao_em;

  if chamado_atual.estado in ('aberto', 'em_analise') then
    update public.chamados set estado = 'em_andamento'
    where id = chamado_atual.id;
  end if;

  return new;
end;
$$;

create or replace function public.listar_tecnicos_chamado(
  chamado_alvo_id uuid
) returns table (
  tecnico_id uuid,
  nome_completo text,
  atribuido_em timestamptz,
  ultima_interacao_em timestamptz
)
language plpgsql stable security definer set search_path = '' as $$
declare
  chamado_atual public.chamados;
  perfil_atual public.perfis;
begin
  select * into perfil_atual
  from public.perfis p
  where p.id = (select auth.uid());

  select * into chamado_atual
  from public.chamados c
  where c.id = chamado_alvo_id;

  if perfil_atual.id is null
    or perfil_atual.estado <> 'ativo'
    or chamado_atual.id is null
    or perfil_atual.empresa_id <> chamado_atual.empresa_id
    or not (
      perfil_atual.papel = 'super_admin'
      or chamado_atual.requerente_id = perfil_atual.id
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
    raise exception 'Chamado indisponível' using errcode = '42501';
  end if;

  return query
  select ct.tecnico_id, p.nome_completo, ct.atribuido_em,
    ct.ultima_interacao_em
  from public.chamados_tecnicos ct
  join public.perfis p on p.id = ct.tecnico_id
  where ct.chamado_id = chamado_alvo_id
  order by ct.atribuido_em;
end;
$$;

drop function public.revisar_membro(uuid, text, text, text);

create function public.revisar_membro(
  membro_id uuid,
  novo_estado text,
  novo_papel text default 'requerente',
  novas_areas_atuacao text[] default null
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  solicitante public.perfis;
  alvo public.perfis;
  outros_super_admins bigint;
  areas_normalizadas text[];
begin
  select * into solicitante
  from public.perfis p
  where p.id = (select auth.uid())
  for update;

  if solicitante.id is null
    or solicitante.estado <> 'ativo'
    or solicitante.papel <> 'super_admin' then
    raise exception 'Acesso de super-admin obrigatório'
      using errcode = '42501';
  end if;

  if novo_estado not in ('ativo', 'bloqueado', 'rejeitado')
    or novo_estado is null
    or novo_papel not in ('requerente', 'tecnico', 'super_admin')
    or novo_papel is null then
    raise exception 'Valores de membro inválidos' using errcode = '22023';
  end if;

  select * into alvo
  from public.perfis p
  where p.id = membro_id
    and p.empresa_id = solicitante.empresa_id
  for update;

  if alvo.id is null then
    raise exception 'Membro indisponível' using errcode = '42501';
  end if;

  if novo_papel = 'tecnico'
    and novas_areas_atuacao is null
    and alvo.papel = 'tecnico' then
    select coalesce(
      array_agg(ta.area_codigo order by a.ordem),
      '{}'::text[]
    ) into areas_normalizadas
    from public.tecnicos_areas ta
    join public.areas_suporte a on a.codigo = ta.area_codigo
    where ta.tecnico_id = alvo.id;
  else
    select coalesce(array_agg(area order by area), '{}'::text[])
    into areas_normalizadas
    from (
      select distinct nullif(lower(trim(item.area)), '') as area
      from unnest(
        coalesce(novas_areas_atuacao, '{}'::text[])
      ) as item(area)
    ) normalizadas
    where area is not null;
  end if;

  if novo_papel = 'tecnico' and novo_estado = 'ativo'
    and cardinality(areas_normalizadas) = 0 then
    raise exception 'Defina ao menos uma área de atuação para o técnico'
      using errcode = '22023';
  end if;

  if novo_papel = 'tecnico' and exists (
    select 1
    from unnest(areas_normalizadas) item(area)
    left join public.areas_suporte a
      on a.codigo = item.area and a.ativo
    where a.codigo is null
  ) then
    raise exception 'Área de atuação inválida' using errcode = '22023';
  end if;

  if novo_papel <> 'tecnico' then
    areas_normalizadas := '{}'::text[];
  end if;

  if alvo.papel = 'super_admin'
    and alvo.estado = 'ativo'
    and (novo_papel <> 'super_admin' or novo_estado <> 'ativo') then
    select count(*) into outros_super_admins
    from public.perfis p
    where p.empresa_id = solicitante.empresa_id
      and p.papel = 'super_admin'
      and p.estado = 'ativo'
      and p.id <> alvo.id;
    if outros_super_admins = 0 then
      raise exception 'A empresa precisa manter ao menos um super-admin ativo'
        using errcode = '23514';
    end if;
  end if;

  update public.perfis
  set estado = novo_estado,
      papel = novo_papel
  where id = alvo.id;

  delete from public.tecnicos_areas
  where tecnico_id = alvo.id;

  if novo_papel = 'tecnico' then
    insert into public.tecnicos_areas(tecnico_id, area_codigo)
    select alvo.id, item.area
    from unnest(areas_normalizadas) as item(area);
  end if;
end;
$$;
revoke all on function public.revisar_membro(uuid, text, text, text[])
  from public, anon;
grant execute on function public.revisar_membro(uuid, text, text, text[])
  to authenticated;

create or replace function public.propor_solucao_chamado(
  chamado_alvo_id uuid,
  nova_solucao text
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  perfil_atual public.perfis;
  chamado_atual public.chamados;
  solucao_id uuid;
begin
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
          select 1 from public.tecnicos_areas ta
          where ta.tecnico_id = perfil_atual.id
            and ta.area_codigo = chamado_atual.categoria
        )
      )
    ) then
    raise exception 'Acesso técnico ao chamado obrigatório'
      using errcode = '42501';
  end if;

  if chamado_atual.estado not in ('aberto', 'em_analise', 'em_andamento') then
    raise exception 'O chamado não aceita uma nova solução neste estado'
      using errcode = '22023';
  end if;

  if nova_solucao is null
    or length(trim(nova_solucao)) not between 3 and 4000 then
    raise exception 'A solução deve ter entre 3 e 4000 caracteres'
      using errcode = '22023';
  end if;

  insert into public.solucoes_chamado(
    chamado_id, proposta_por, conteudo
  ) values (
    chamado_atual.id, perfil_atual.id, trim(nova_solucao)
  ) returning id into solucao_id;

  if perfil_atual.papel = 'tecnico' then
    insert into public.chamados_tecnicos(
      chamado_id, tecnico_id, atribuido_em, ultima_interacao_em
    ) values (
      chamado_atual.id, perfil_atual.id, now(), now()
    )
    on conflict (chamado_id, tecnico_id)
    do update set ultima_interacao_em = excluded.ultima_interacao_em;
  end if;

  update public.chamados
  set estado = 'aguardando_aprovacao',
      resolvido_por = null,
      resolvido_em = null
  where id = chamado_atual.id;

  return solucao_id;
end;
$$;

create or replace function public.obter_detalhes_chamado(chamado_alvo_id uuid)
returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  perfil_atual public.perfis;
  chamado_atual public.chamados;
  resultado jsonb;
  eh_requerente boolean;
  pode_tratar boolean;
begin
  select * into perfil_atual
  from public.perfis p
  where p.id = (select auth.uid());

  select * into chamado_atual
  from public.chamados c
  where c.id = chamado_alvo_id;

  eh_requerente := chamado_atual.requerente_id = perfil_atual.id;
  pode_tratar := not eh_requerente and (
    perfil_atual.papel = 'super_admin'
    or (
      perfil_atual.papel = 'tecnico'
      and exists (
        select 1 from public.tecnicos_areas ta
        where ta.tecnico_id = perfil_atual.id
          and ta.area_codigo = chamado_atual.categoria
      )
    )
  );

  if perfil_atual.id is null
    or perfil_atual.estado <> 'ativo'
    or chamado_atual.id is null
    or perfil_atual.empresa_id <> chamado_atual.empresa_id
    or not (eh_requerente or pode_tratar) then
    raise exception 'Chamado indisponível' using errcode = '42501';
  end if;

  select jsonb_build_object(
    'chamado', jsonb_build_object(
      'id', c.id,
      'titulo', c.titulo,
      'descricao', c.descricao,
      'estado', c.estado,
      'categoria', c.categoria,
      'palavras_chave', public.obter_palavras_chave_chamado(c.id),
      'origem', c.origem,
      'criado_em', c.criado_em,
      'resolvido_por', c.resolvido_por,
      'resolvido_em', c.resolvido_em
    ),
    'requerente', jsonb_build_object(
      'id', r.id,
      'nome_completo', r.nome_completo,
      'email', r.email
    ),
    'eh_requerente', eh_requerente,
    'pode_tratar', pode_tratar,
    'mensagens', coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'id', m.id,
          'autor_id', m.autor_id,
          'autor_nome', a.nome_completo,
          'autor_papel', a.papel,
          'conteudo', m.conteudo,
          'criado_em', m.criado_em
        ) order by m.criado_em
      )
      from public.mensagens_chamado m
      join public.perfis a on a.id = m.autor_id
      where m.chamado_id = c.id
    ), '[]'::jsonb),
    'tecnicos', coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'id', p.id,
          'nome_completo', p.nome_completo,
          'atribuido_em', ct.atribuido_em,
          'ultima_interacao_em', ct.ultima_interacao_em
        ) order by ct.atribuido_em
      )
      from public.chamados_tecnicos ct
      join public.perfis p on p.id = ct.tecnico_id
      where ct.chamado_id = c.id
    ), '[]'::jsonb),
    'solucoes', coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'id', s.id,
          'conteudo', s.conteudo,
          'estado', s.estado,
          'justificativa_recusa', s.justificativa_recusa,
          'proposta_em', s.proposta_em,
          'avaliada_em', s.avaliada_em,
          'proposta_por_id', p.id,
          'proposta_por_nome', p.nome_completo
        ) order by s.proposta_em desc
      )
      from public.solucoes_chamado s
      join public.perfis p on p.id = s.proposta_por
      where s.chamado_id = c.id
    ), '[]'::jsonb)
  ) into resultado
  from public.chamados c
  join public.perfis r on r.id = c.requerente_id
  where c.id = chamado_atual.id;

  return resultado;
end;
$$;

create or replace function public.buscar_chamados_semelhantes(
  chamado_alvo_id uuid,
  limite_resultados integer default 5
) returns table (
  id uuid,
  titulo text,
  descricao text,
  categoria text,
  palavras_chave text[],
  solucao_registrada text,
  resolvido_em timestamptz,
  palavras_em_comum integer
)
language plpgsql stable security definer set search_path = '' as $$
declare
  perfil_atual public.perfis;
  chamado_atual public.chamados;
  total_palavras_alvo integer;
begin
  select * into perfil_atual
  from public.perfis p
  where p.id = (select auth.uid());

  select * into chamado_atual
  from public.chamados c
  where c.id = chamado_alvo_id;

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
          select 1 from public.tecnicos_areas ta
          where ta.tecnico_id = perfil_atual.id
            and ta.area_codigo = chamado_atual.categoria
        )
      )
    ) then
    raise exception 'Acesso técnico ao chamado obrigatório'
      using errcode = '42501';
  end if;

  select count(*) into total_palavras_alvo
  from public.chamados_palavras_chave cp
  where cp.chamado_id = chamado_atual.id;

  return query
  select
    c.id,
    c.titulo,
    c.descricao,
    c.categoria,
    public.obter_palavras_chave_chamado(c.id),
    coalesce(
      (
        select s.conteudo
        from public.solucoes_chamado s
        where s.chamado_id = c.id and s.estado = 'aceita'
        order by s.avaliada_em desc
        limit 1
      ),
      (
        select array_to_string(t.solucoes, ' • ')
        from public.triagens_ia t
        where t.chamado_id = c.id
        limit 1
      )
    ),
    c.resolvido_em,
    similaridade.palavras_em_comum
  from public.chamados c
  cross join lateral (
    select count(*)::integer as palavras_em_comum
    from public.chamados_palavras_chave candidata
    where candidata.chamado_id = c.id
      and exists (
        select 1
        from public.chamados_palavras_chave alvo
        where alvo.chamado_id = chamado_atual.id
          and alvo.palavra_chave_id = candidata.palavra_chave_id
      )
  ) similaridade
  where c.empresa_id = chamado_atual.empresa_id
    and c.categoria = chamado_atual.categoria
    and c.id <> chamado_atual.id
    and c.estado = 'resolvido'
    and (
      total_palavras_alvo = 0
      or similaridade.palavras_em_comum > 0
    )
  order by similaridade.palavras_em_comum desc, c.resolvido_em desc
  limit greatest(least(coalesce(limite_resultados, 5), 10), 1);
end;
$$;

create or replace function public.registrar_resultado_triagem_ia(
  triagem_alvo_id uuid,
  dentro_escopo boolean,
  nova_categoria text,
  novo_titulo text,
  novas_palavras_chave text[],
  novo_resumo text,
  novas_solucoes text[],
  modelo_utilizado text,
  quantidade_tokens_entrada integer,
  quantidade_tokens_saida integer
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  triagem_atual public.triagens_ia;
begin
  select * into triagem_atual
  from public.triagens_ia
  where id = triagem_alvo_id
  for update;

  if triagem_atual.id is null or triagem_atual.resultado <> 'aguardando' then
    raise exception 'Triagem indisponível' using errcode = '22023';
  end if;
  if dentro_escopo is null then
    raise exception 'A classificação de escopo é obrigatória'
      using errcode = '22023';
  end if;
  if modelo_utilizado is null or length(trim(modelo_utilizado)) < 2
    or quantidade_tokens_entrada is null or quantidade_tokens_entrada < 0
    or quantidade_tokens_saida is null or quantidade_tokens_saida < 0 then
    raise exception 'Metadados da IA inválidos' using errcode = '22023';
  end if;

  if not dentro_escopo then
    update public.triagens_ia
    set resultado = 'fora_escopo',
        modelo_ia = trim(modelo_utilizado),
        tokens_entrada = quantidade_tokens_entrada,
        tokens_saida = quantidade_tokens_saida,
        processado_em = now()
    where id = triagem_atual.id;
    return;
  end if;

  if nova_categoria is null
    or not exists (
      select 1 from public.areas_suporte a
      where a.codigo = nova_categoria and a.ativo
    )
    or novo_titulo is null
    or length(trim(novo_titulo)) not between 3 and 200
    or novo_resumo is null
    or length(trim(novo_resumo)) not between 3 and 2000
    or novas_palavras_chave is null
    or cardinality(novas_palavras_chave) not between 1 and 5
    or novas_solucoes is null
    or cardinality(novas_solucoes) <> 2
    or exists (
      select 1 from unnest(novas_palavras_chave) item(palavra)
      where item.palavra is null
        or length(trim(item.palavra)) not between 2 and 50
    )
    or exists (
      select 1 from unnest(novas_solucoes) item(solucao)
      where item.solucao is null
        or length(trim(item.solucao)) not between 3 and 500
    ) then
    raise exception 'Resposta estruturada da IA inválida'
      using errcode = '22023';
  end if;

  update public.triagens_ia
  set categoria = nova_categoria,
      titulo_sugerido = trim(novo_titulo),
      palavras_chave = novas_palavras_chave,
      resumo = trim(novo_resumo),
      solucoes = novas_solucoes,
      modelo_ia = trim(modelo_utilizado),
      tokens_entrada = quantidade_tokens_entrada,
      tokens_saida = quantidade_tokens_saida,
      processado_em = now()
  where id = triagem_atual.id;
end;
$$;

create or replace function public.finalizar_triagem(
  triagem_alvo_id uuid,
  problema_resolvido boolean
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  perfil_atual public.perfis;
  triagem_atual public.triagens_ia;
  novo_chamado_id uuid;
begin
  select * into perfil_atual
  from public.perfis p
  where p.id = (select auth.uid());

  if perfil_atual.id is null or perfil_atual.estado <> 'ativo' then
    raise exception 'Acesso de usuário ativo obrigatório'
      using errcode = '42501';
  end if;
  if problema_resolvido is null then
    raise exception 'Informe o resultado da tentativa'
      using errcode = '22023';
  end if;

  select * into triagem_atual
  from public.triagens_ia t
  where t.id = triagem_alvo_id
    and t.empresa_id = perfil_atual.empresa_id
    and t.requerente_id = perfil_atual.id
  for update;

  if triagem_atual.id is null then
    raise exception 'Triagem indisponível' using errcode = '42501';
  end if;
  if triagem_atual.resultado <> 'aguardando'
    or triagem_atual.categoria is null
    or triagem_atual.titulo_sugerido is null
    or triagem_atual.resumo is null
    or cardinality(triagem_atual.solucoes) <> 2 then
    raise exception 'A triagem ainda não está pronta ou já foi finalizada'
      using errcode = '22023';
  end if;

  insert into public.chamados(
    empresa_id, requerente_id, titulo, descricao, estado, origem,
    categoria, resolvido_por, resolvido_em
  ) values (
    triagem_atual.empresa_id,
    triagem_atual.requerente_id,
    trim(triagem_atual.titulo_sugerido),
    trim(triagem_atual.resumo),
    case when problema_resolvido then 'resolvido' else 'em_analise' end,
    'triagem_ia',
    triagem_atual.categoria,
    case when problema_resolvido then 'ia' else null end,
    case when problema_resolvido then now() else null end
  ) returning id into novo_chamado_id;

  update public.triagens_ia
  set resultado = case
        when problema_resolvido then 'resolvido'
        else 'escalado'
      end,
      chamado_id = novo_chamado_id
  where id = triagem_atual.id;

  return novo_chamado_id;
end;
$$;

-- A coluna singular só é removida depois que toda autorização já consulta a
-- relação N:N.
alter table public.perfis
  drop constraint perfis_area_atuacao_check,
  drop column area_atuacao;

-- Dashboard único com escopo derivado da sessão. Nenhum papel ou empresa é
-- aceito do cliente.
create function public.obter_dashboard(periodo_dias integer default 30)
returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  perfil_atual public.perfis;
  resultado jsonb;
  inicio_periodo timestamptz;
begin
  select * into perfil_atual
  from public.perfis p
  where p.id = (select auth.uid());

  if perfil_atual.id is null or perfil_atual.estado <> 'ativo' then
    raise exception 'Acesso de usuário ativo obrigatório'
      using errcode = '42501';
  end if;
  if periodo_dias is null or periodo_dias not in (7, 30, 90) then
    raise exception 'Período do dashboard inválido'
      using errcode = '22023';
  end if;

  inicio_periodo := now() - make_interval(days => periodo_dias);

  with escopo as materialized (
    select c.*
    from public.chamados c
    where c.empresa_id = perfil_atual.empresa_id
      and (
        perfil_atual.papel = 'super_admin'
        or (
          perfil_atual.papel = 'requerente'
          and c.requerente_id = perfil_atual.id
        )
        or (
          perfil_atual.papel = 'tecnico'
          and exists (
            select 1 from public.tecnicos_areas ta
            where ta.tecnico_id = perfil_atual.id
              and ta.area_codigo = c.categoria
          )
        )
      )
  )
  select jsonb_build_object(
    'perfil', jsonb_build_object(
      'id', perfil_atual.id,
      'nome_completo', perfil_atual.nome_completo,
      'papel', perfil_atual.papel,
      'areas', coalesce((
        select jsonb_agg(
          jsonb_build_object(
            'codigo', a.codigo,
            'nome', a.nome,
            'dominio', d.nome
          ) order by a.ordem
        )
        from public.tecnicos_areas ta
        join public.areas_suporte a on a.codigo = ta.area_codigo
        join public.dominios_suporte d on d.codigo = a.dominio_codigo
        where ta.tecnico_id = perfil_atual.id
      ), '[]'::jsonb)
    ),
    'periodo_dias', periodo_dias,
    'metricas', case perfil_atual.papel
      when 'requerente' then jsonb_build_array(
        jsonb_build_object(
          'chave', 'ativos', 'rotulo', 'Chamados ativos',
          'valor', (select count(*) from escopo where estado <> 'resolvido'),
          'destino', 'tickets'
        ),
        jsonb_build_object(
          'chave', 'aguardando_aprovacao', 'rotulo', 'Aguardando sua aprovação',
          'valor', (select count(*) from escopo where estado = 'aguardando_aprovacao'),
          'destino', 'tickets'
        ),
        jsonb_build_object(
          'chave', 'resolvidos', 'rotulo', 'Resolvidos no período',
          'valor', (select count(*) from escopo
            where estado = 'resolvido' and resolvido_em >= inicio_periodo),
          'destino', 'tickets'
        ),
        jsonb_build_object(
          'chave', 'resolvidos_ia', 'rotulo', 'Resolvidos pela IA',
          'valor', (select count(*) from escopo
            where estado = 'resolvido' and resolvido_por = 'ia'
              and resolvido_em >= inicio_periodo),
          'destino', 'tickets'
        )
      )
      when 'tecnico' then jsonb_build_array(
        jsonb_build_object(
          'chave', 'fila', 'rotulo', 'Fila das suas áreas',
          'valor', (select count(*) from escopo where estado <> 'resolvido'),
          'destino', 'fila'
        ),
        jsonb_build_object(
          'chave', 'atribuidos', 'rotulo', 'Atribuídos a você',
          'valor', (select count(*) from public.chamados_tecnicos ct
            join public.chamados c on c.id = ct.chamado_id
            where ct.tecnico_id = perfil_atual.id and c.estado <> 'resolvido'),
          'destino', 'fila'
        ),
        jsonb_build_object(
          'chave', 'aguardando_aprovacao', 'rotulo', 'Soluções aguardando',
          'valor', (select count(*) from public.solucoes_chamado s
            where s.proposta_por = perfil_atual.id and s.estado = 'aguardando'),
          'destino', 'fila'
        ),
        jsonb_build_object(
          'chave', 'resolvidos', 'rotulo', 'Resolvidos por você',
          'valor', (select count(*) from public.solucoes_chamado s
            where s.proposta_por = perfil_atual.id and s.estado = 'aceita'
              and s.avaliada_em >= inicio_periodo),
          'destino', null
        )
      )
      else jsonb_build_array(
        jsonb_build_object(
          'chave', 'ativos', 'rotulo', 'Chamados ativos',
          'valor', (select count(*) from escopo where estado <> 'resolvido'),
          'destino', 'fila'
        ),
        jsonb_build_object(
          'chave', 'aguardando_aprovacao', 'rotulo', 'Aguardando aprovação',
          'valor', (select count(*) from escopo where estado = 'aguardando_aprovacao'),
          'destino', 'fila'
        ),
        jsonb_build_object(
          'chave', 'resolvidos', 'rotulo', 'Resolvidos no período',
          'valor', (select count(*) from escopo
            where estado = 'resolvido' and resolvido_em >= inicio_periodo),
          'destino', null
        ),
        jsonb_build_object(
          'chave', 'usuarios_pendentes', 'rotulo', 'Usuários pendentes',
          'valor', (select count(*) from public.perfis p
            where p.empresa_id = perfil_atual.empresa_id
              and p.estado = 'pendente'),
          'destino', 'usuarios'
        ),
        jsonb_build_object(
          'chave', 'tecnicos_ativos', 'rotulo', 'Técnicos ativos',
          'valor', (select count(*) from public.perfis p
            where p.empresa_id = perfil_atual.empresa_id
              and p.estado = 'ativo' and p.papel = 'tecnico'),
          'destino', 'usuarios'
        )
      )
      end,
    'por_estado', coalesce((
      select jsonb_agg(
        jsonb_build_object('estado', dados.estado, 'total', dados.total)
        order by dados.total desc, dados.estado
      )
      from (
        select e.estado, count(*) as total
        from escopo e
        where e.criado_em >= inicio_periodo
        group by e.estado
      ) dados
    ), '[]'::jsonb),
    'por_area', coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'codigo', dados.codigo,
          'nome', dados.nome,
          'dominio', dados.dominio,
          'total', dados.total
        ) order by dados.total desc, dados.nome
      )
      from (
        select a.codigo, a.nome, d.nome as dominio, count(*) as total
        from escopo e
        join public.areas_suporte a on a.codigo = e.categoria
        join public.dominios_suporte d on d.codigo = a.dominio_codigo
        where e.criado_em >= inicio_periodo
        group by a.codigo, a.nome, d.nome
      ) dados
    ), '[]'::jsonb),
    'recentes', coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'id', recentes.id,
          'titulo', recentes.titulo,
          'estado', recentes.estado,
          'area_codigo', recentes.categoria,
          'area_nome', recentes.area_nome,
          'criado_em', recentes.criado_em,
          'ultima_atividade_em', recentes.ultima_atividade_em,
          'requerente_nome', recentes.requerente_nome
        ) order by recentes.ultima_atividade_em desc
      )
      from (
        select
          e.id,
          e.titulo,
          e.estado,
          e.categoria,
          a.nome as area_nome,
          e.criado_em,
          r.nome_completo as requerente_nome,
          greatest(
            e.criado_em,
            coalesce(e.resolvido_em, e.criado_em),
            coalesce((select max(m.criado_em)
              from public.mensagens_chamado m
              where m.chamado_id = e.id), e.criado_em),
            coalesce((select max(coalesce(s.avaliada_em, s.proposta_em))
              from public.solucoes_chamado s
              where s.chamado_id = e.id), e.criado_em)
          ) as ultima_atividade_em
        from escopo e
        join public.areas_suporte a on a.codigo = e.categoria
        join public.perfis r on r.id = e.requerente_id
        order by ultima_atividade_em desc
        limit 6
      ) recentes
    ), '[]'::jsonb)
  ) into resultado;

  return resultado;
end;
$$;
revoke all on function public.obter_dashboard(integer)
  from public, anon;
grant execute on function public.obter_dashboard(integer)
  to authenticated;

commit;
