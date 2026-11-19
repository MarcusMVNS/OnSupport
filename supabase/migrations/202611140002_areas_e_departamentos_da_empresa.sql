-- Áreas de atuação e departamentos cadastrados pelo super-admin.
--
-- Áreas: o catálogo areas_suporte continua global (as 9 áreas padrão), e
-- passa a aceitar áreas próprias de cada empresa (empresa_id preenchido).
-- Gatilhos garantem que técnicos, projetos, chamados e triagens só usem
-- áreas globais ou da própria empresa, sem reescrever as RPCs existentes.
--
-- Departamentos: catálogo por empresa. Quando a empresa possui departamentos
-- ativos, o perfil precisa escolher um deles; sem catálogo, o campo continua
-- livre, preservando o comportamento anterior.
begin;

-- ---------------------------------------------------------------------------
-- Auxiliar: empresa do usuário autenticado com conta ativa (inclui quem ainda
-- está concluindo o perfil, que precisa escolher um departamento).

create function public.empresa_usuario_ativo()
returns uuid language sql stable security definer set search_path = '' as $$
  select p.empresa_id
  from public.perfis p
  where p.id = (select auth.uid()) and p.estado = 'ativo';
$$;
revoke all on function public.empresa_usuario_ativo() from public, anon;
grant execute on function public.empresa_usuario_ativo() to authenticated;

-- ---------------------------------------------------------------------------
-- Áreas de atuação por empresa

alter table public.areas_suporte
  add column empresa_id uuid references public.empresas(id) on delete cascade,
  add column descricao text,
  add column criado_em timestamptz not null default now(),
  add constraint areas_suporte_nome_formato_check check (
    length(btrim(nome)) between 2 and 60 and nome !~ E'[\n\r\t]'
  ),
  add constraint areas_suporte_descricao_check check (
    descricao is null
    or (length(btrim(descricao)) between 3 and 300 and descricao !~ E'[\n\r\t]')
  );

create index areas_suporte_empresa_idx on public.areas_suporte(empresa_id);
create unique index areas_suporte_nome_escopo_uidx on public.areas_suporte (
  coalesce(empresa_id, '00000000-0000-0000-0000-000000000000'::uuid),
  lower(btrim(nome))
);

drop policy area_suporte_leitura on public.areas_suporte;
create policy area_suporte_leitura on public.areas_suporte
for select to authenticated
using (
  (select public.empresa_usuario_ativo()) is not null
  and (empresa_id is null or empresa_id = (select public.empresa_usuario_ativo()))
);

create function public.area_disponivel_empresa(area_alvo text, empresa_alvo uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.areas_suporte a
    where a.codigo = area_alvo
      and (a.empresa_id is null or a.empresa_id = empresa_alvo)
  );
$$;
revoke all on function public.area_disponivel_empresa(text, uuid) from public, anon, authenticated;

create function public.validar_area_da_empresa()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  area_alvo text;
  empresa_alvo uuid;
begin
  if tg_table_name = 'tecnicos_areas' then
    area_alvo := new.area_codigo;
    select p.empresa_id into empresa_alvo from public.perfis p where p.id = new.tecnico_id;
  elsif tg_table_name = 'projetos' then
    area_alvo := new.area_codigo;
    empresa_alvo := new.empresa_id;
  else
    area_alvo := new.categoria;
    empresa_alvo := new.empresa_id;
  end if;
  if area_alvo is not null and not public.area_disponivel_empresa(area_alvo, empresa_alvo) then
    raise exception 'Área de atuação inválida' using errcode = '22023';
  end if;
  return new;
end;
$$;
revoke all on function public.validar_area_da_empresa() from public, anon, authenticated;

create trigger aa_validar_area_empresa
before insert or update of area_codigo on public.tecnicos_areas
for each row execute function public.validar_area_da_empresa();
create trigger aa_validar_area_empresa
before insert or update of area_codigo on public.projetos
for each row execute function public.validar_area_da_empresa();
create trigger aa_validar_area_empresa
before insert or update of categoria on public.chamados
for each row execute function public.validar_area_da_empresa();
create trigger aa_validar_area_empresa
before insert or update of categoria on public.triagens_ia
for each row execute function public.validar_area_da_empresa();

-- Cria (area_alvo nulo) ou edita uma área própria da empresa. As 9 áreas
-- padrão são globais e não podem ser alteradas por nenhuma empresa.
create function public.salvar_area_atuacao(
  area_alvo text,
  novo_nome text,
  nova_descricao text,
  novo_dominio text,
  area_ativa boolean
) returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  perfil_atual public.perfis;
  area_salva public.areas_suporte;
  nome_normalizado text := btrim(coalesce(novo_nome, ''));
  descricao_normalizada text := nullif(btrim(coalesce(nova_descricao, '')), '');
  dominio_normalizado text := coalesce(nullif(btrim(coalesce(novo_dominio, '')), ''), 'servicos_gerais');
begin
  select * into perfil_atual from public.perfis p where p.id = (select auth.uid());
  if perfil_atual.id is null or not public.pode_configurar_empresa(perfil_atual.empresa_id) then
    raise exception 'Acesso de super-admin obrigatório' using errcode = '42501';
  end if;
  if length(nome_normalizado) not between 2 and 60 or nome_normalizado ~ E'[\n\r\t]' then
    raise exception 'O nome da área deve ter entre 2 e 60 caracteres, em uma única linha'
      using errcode = '22023';
  end if;
  if descricao_normalizada is not null
    and (length(descricao_normalizada) not between 3 and 300 or descricao_normalizada ~ E'[\n\r\t]') then
    raise exception 'A descrição da área deve ter entre 3 e 300 caracteres, em uma única linha'
      using errcode = '22023';
  end if;
  if not exists (
    select 1 from public.dominios_suporte d where d.codigo = dominio_normalizado and d.ativo
  ) then
    raise exception 'Domínio da área inválido' using errcode = '22023';
  end if;
  if exists (
    select 1 from public.areas_suporte a
    where lower(btrim(a.nome)) = lower(nome_normalizado)
      and (a.empresa_id is null or a.empresa_id = perfil_atual.empresa_id)
      and a.codigo is distinct from area_alvo
  ) then
    raise exception 'Já existe uma área de atuação com este nome' using errcode = '23505';
  end if;

  if area_alvo is null then
    insert into public.areas_suporte (codigo, dominio_codigo, nome, descricao, ordem, ativo, empresa_id)
    values (
      'emp_' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 12),
      dominio_normalizado,
      nome_normalizado,
      descricao_normalizada,
      (select coalesce(max(a.ordem), 0) + 1 from public.areas_suporte a),
      coalesce(area_ativa, true),
      perfil_atual.empresa_id
    )
    returning * into area_salva;
  else
    update public.areas_suporte a
    set nome = nome_normalizado,
        descricao = descricao_normalizada,
        dominio_codigo = dominio_normalizado,
        ativo = coalesce(area_ativa, a.ativo)
    where a.codigo = area_alvo and a.empresa_id = perfil_atual.empresa_id
    returning * into area_salva;
    if area_salva.codigo is null then
      raise exception 'Somente áreas criadas pela empresa podem ser alteradas'
        using errcode = '42501';
    end if;
  end if;
  return to_jsonb(area_salva);
end;
$$;
revoke all on function public.salvar_area_atuacao(text, text, text, text, boolean) from public, anon;
grant execute on function public.salvar_area_atuacao(text, text, text, text, boolean) to authenticated;

-- ---------------------------------------------------------------------------
-- Departamentos por empresa

create table public.departamentos (
  id uuid primary key default gen_random_uuid(),
  empresa_id uuid not null references public.empresas(id) on delete cascade,
  nome text not null,
  ativo boolean not null default true,
  criado_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now(),
  constraint departamentos_nome_check check (
    length(btrim(nome)) between 2 and 80 and nome !~ E'[\n\r\t]'
  )
);
create unique index departamentos_empresa_nome_uidx
  on public.departamentos (empresa_id, lower(btrim(nome)));

alter table public.departamentos enable row level security;
revoke all on public.departamentos from anon, authenticated;
grant select on public.departamentos to authenticated;
create policy departamentos_leitura on public.departamentos
for select to authenticated
using (empresa_id = (select public.empresa_usuario_ativo()));

create function public.salvar_departamento(
  departamento_alvo uuid,
  novo_nome text,
  departamento_ativo boolean
) returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  perfil_atual public.perfis;
  anterior public.departamentos;
  salvo public.departamentos;
  nome_normalizado text := btrim(coalesce(novo_nome, ''));
begin
  select * into perfil_atual from public.perfis p where p.id = (select auth.uid());
  if perfil_atual.id is null or not public.pode_configurar_empresa(perfil_atual.empresa_id) then
    raise exception 'Acesso de super-admin obrigatório' using errcode = '42501';
  end if;
  if length(nome_normalizado) not between 2 and 80 or nome_normalizado ~ E'[\n\r\t]' then
    raise exception 'O nome do departamento deve ter entre 2 e 80 caracteres, em uma única linha'
      using errcode = '22023';
  end if;
  if exists (
    select 1 from public.departamentos d
    where d.empresa_id = perfil_atual.empresa_id
      and lower(btrim(d.nome)) = lower(nome_normalizado)
      and d.id is distinct from departamento_alvo
  ) then
    raise exception 'Já existe um departamento com este nome' using errcode = '23505';
  end if;

  if departamento_alvo is null then
    insert into public.departamentos (empresa_id, nome, ativo)
    values (perfil_atual.empresa_id, nome_normalizado, coalesce(departamento_ativo, true))
    returning * into salvo;
    return to_jsonb(salvo);
  end if;

  select * into anterior from public.departamentos d
  where d.id = departamento_alvo and d.empresa_id = perfil_atual.empresa_id
  for update;
  if anterior.id is null then
    raise exception 'Departamento indisponível' using errcode = '42501';
  end if;

  update public.departamentos d
  set nome = nome_normalizado,
      ativo = coalesce(departamento_ativo, d.ativo),
      atualizado_em = now()
  where d.id = anterior.id
  returning * into salvo;

  -- Renomear também atualiza os perfis que usavam o nome anterior.
  if anterior.nome <> salvo.nome then
    perform set_config('onsupport.propagando_departamento', 'on', true);
    update public.perfis p
    set departamento = salvo.nome
    where p.empresa_id = salvo.empresa_id
      and lower(btrim(p.departamento)) = lower(btrim(anterior.nome));
    perform set_config('onsupport.propagando_departamento', 'off', true);
  end if;
  return to_jsonb(salvo);
end;
$$;
revoke all on function public.salvar_departamento(uuid, text, boolean) from public, anon;
grant execute on function public.salvar_departamento(uuid, text, boolean) to authenticated;

-- Com catálogo ativo, o perfil precisa usar um departamento cadastrado. O valor
-- é gravado com a grafia oficial. Perfis antigos só são validados quando o
-- departamento for alterado.
create function public.validar_departamento_perfil()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  nome_oficial text;
begin
  if new.departamento is null
    or coalesce(current_setting('onsupport.propagando_departamento', true), 'off') = 'on'
    or (tg_op = 'UPDATE' and new.departamento is not distinct from old.departamento) then
    return new;
  end if;
  if not exists (
    select 1 from public.departamentos d where d.empresa_id = new.empresa_id and d.ativo
  ) then
    return new;
  end if;
  select d.nome into nome_oficial
  from public.departamentos d
  where d.empresa_id = new.empresa_id
    and d.ativo
    and lower(btrim(d.nome)) = lower(btrim(new.departamento));
  if nome_oficial is null then
    raise exception 'Selecione um departamento cadastrado pela empresa'
      using errcode = '22023';
  end if;
  new.departamento := nome_oficial;
  return new;
end;
$$;
revoke all on function public.validar_departamento_perfil() from public, anon, authenticated;

create trigger ab_validar_departamento_perfil
before insert or update of departamento on public.perfis
for each row execute function public.validar_departamento_perfil();

commit;
