begin;

-- Cada técnico possui uma área de atuação. Técnicos antigos recebem a área
-- genérica para continuarem ativos até o super-admin refiná-la.
alter table public.perfis add column area_atuacao text;

update public.perfis
set area_atuacao = 'outro_ti'
where papel = 'tecnico';

alter table public.perfis add constraint perfis_area_atuacao_check
check (
  area_atuacao is null
  or (
    papel = 'tecnico'
    and area_atuacao in (
      'hardware',
      'software',
      'rede',
      'acesso',
      'email',
      'impressora',
      'telefonia',
      'seguranca',
      'outro_ti'
    )
  )
);

-- A categoria da triagem passa a acompanhar o chamado e define qual fila
-- técnica poderá visualizá-lo.
alter table public.chamados add column categoria text;

update public.chamados c
set categoria = coalesce(t.categoria, 'outro_ti')
from public.triagens_ia t
where t.chamado_id = c.id;

update public.chamados
set categoria = 'outro_ti'
where categoria is null;

alter table public.chamados
  alter column categoria set default 'outro_ti',
  alter column categoria set not null,
  add constraint chamados_categoria_check
    check (
      categoria in (
        'hardware',
        'software',
        'rede',
        'acesso',
        'email',
        'impressora',
        'telefonia',
        'seguranca',
        'outro_ti'
      )
    );

create index chamados_empresa_categoria_idx
  on public.chamados(empresa_id, categoria, criado_em desc);

create function public.pode_atender_area(
  empresa_alvo uuid,
  categoria_alvo text
) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1
    from public.perfis p
    where p.id = (select auth.uid())
      and p.empresa_id = empresa_alvo
      and p.estado = 'ativo'
      and p.papel = 'tecnico'
      and p.area_atuacao = categoria_alvo
  );
$$;
revoke all on function public.pode_atender_area(uuid, text)
  from public, anon;
grant execute on function public.pode_atender_area(uuid, text)
  to authenticated;

drop policy if exists chamado_leitura on public.chamados;
create policy chamado_leitura on public.chamados
for select to authenticated
using (
  public.eh_membro_empresa(empresa_id, array['super_admin'])
  or (
    requerente_id = (select auth.uid())
    and public.eh_membro_empresa(
      empresa_id,
      array['super_admin', 'tecnico', 'requerente']
    )
  )
  or public.pode_atender_area(empresa_id, categoria)
);

drop policy if exists chamado_atualizacao on public.chamados;
create policy chamado_atualizacao on public.chamados
for update to authenticated
using (
  public.eh_membro_empresa(empresa_id, array['super_admin'])
  or public.pode_atender_area(empresa_id, categoria)
)
with check (
  public.eh_membro_empresa(empresa_id, array['super_admin'])
  or public.pode_atender_area(empresa_id, categoria)
);

drop policy if exists triagem_leitura on public.triagens_ia;
create policy triagem_leitura on public.triagens_ia
for select to authenticated
using (
  public.eh_membro_empresa(empresa_id, array['super_admin'])
  or (
    requerente_id = (select auth.uid())
    and public.eh_membro_empresa(
      empresa_id,
      array['super_admin', 'tecnico', 'requerente']
    )
  )
  or (
    categoria is not null
    and public.pode_atender_area(empresa_id, categoria)
  )
);

-- A fila usa uma função própria para que o técnico receba somente chamados
-- da área definida em seu perfil. O super-admin continua vendo toda a empresa.
create function public.listar_fila_chamados(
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
    or perfil_atual.area_atuacao is null then
    raise exception 'Área de atuação técnica obrigatória'
      using errcode = '42501';
  end if;

  return query
  select c.*
  from public.chamados c
  where c.empresa_id = perfil_atual.empresa_id
    and c.categoria = perfil_atual.area_atuacao
    and c.estado <> 'resolvido'
  order by c.criado_em desc
  limit greatest(least(coalesce(limite_resultados, 50), 100), 1)
  offset greatest(coalesce(deslocamento, 0), 0);
end;
$$;
revoke all on function public.listar_fila_chamados(integer, integer)
  from public, anon;
grant execute on function public.listar_fila_chamados(integer, integer)
  to authenticated;

-- Um chamado pode ter vários técnicos. A aplicação não grava nesta tabela
-- diretamente: o vínculo nasce da mensagem enviada pelo técnico.
create table public.chamados_tecnicos (
  chamado_id uuid not null
    references public.chamados(id) on delete cascade,
  tecnico_id uuid not null
    references public.perfis(id) on delete cascade,
  atribuido_em timestamptz not null default now(),
  ultima_interacao_em timestamptz not null default now(),
  primary key (chamado_id, tecnico_id)
);

create index chamados_tecnicos_tecnico_idx
  on public.chamados_tecnicos(tecnico_id, ultima_interacao_em desc);

alter table public.chamados_tecnicos enable row level security;
revoke all on public.chamados_tecnicos from anon, authenticated;
grant select on public.chamados_tecnicos to authenticated;

create policy chamados_tecnicos_leitura on public.chamados_tecnicos
for select to authenticated
using (
  exists (
    select 1
    from public.chamados c
    where c.id = chamado_id
  )
);

create function public.atribuir_tecnico_ao_interagir()
returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  perfil_autor public.perfis;
  chamado_atual public.chamados;
begin
  select * into perfil_autor
  from public.perfis p
  where p.id = new.autor_id;

  if perfil_autor.id is null
    or perfil_autor.estado <> 'ativo'
    or perfil_autor.papel <> 'tecnico'
    or perfil_autor.area_atuacao is null then
    return new;
  end if;

  select * into chamado_atual
  from public.chamados c
  where c.id = new.chamado_id;

  if chamado_atual.id is null
    or chamado_atual.empresa_id <> perfil_autor.empresa_id
    or chamado_atual.categoria <> perfil_autor.area_atuacao then
    return new;
  end if;

  insert into public.chamados_tecnicos(
    chamado_id,
    tecnico_id,
    atribuido_em,
    ultima_interacao_em
  ) values (
    new.chamado_id,
    new.autor_id,
    now(),
    now()
  )
  on conflict (chamado_id, tecnico_id)
  do update set ultima_interacao_em = excluded.ultima_interacao_em;

  return new;
end;
$$;
revoke all on function public.atribuir_tecnico_ao_interagir()
  from public, anon, authenticated;

create trigger ao_tecnico_interagir_chamado
after insert on public.mensagens_chamado
for each row execute function public.atribuir_tecnico_ao_interagir();

-- Registra atribuições correspondentes a mensagens técnicas anteriores.
insert into public.chamados_tecnicos(
  chamado_id,
  tecnico_id,
  atribuido_em,
  ultima_interacao_em
)
select
  m.chamado_id,
  m.autor_id,
  min(m.criado_em),
  max(m.criado_em)
from public.mensagens_chamado m
join public.perfis p on p.id = m.autor_id
join public.chamados c on c.id = m.chamado_id
where p.papel = 'tecnico'
  and p.empresa_id = c.empresa_id
  and p.area_atuacao = c.categoria
group by m.chamado_id, m.autor_id
on conflict (chamado_id, tecnico_id) do nothing;

create function public.listar_tecnicos_chamado(chamado_alvo_id uuid)
returns table (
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
        and perfil_atual.area_atuacao = chamado_atual.categoria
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
revoke all on function public.listar_tecnicos_chamado(uuid)
  from public, anon;
grant execute on function public.listar_tecnicos_chamado(uuid)
  to authenticated;

drop function public.revisar_membro(uuid, text, text);

create function public.revisar_membro(
  membro_id uuid,
  novo_estado text,
  novo_papel text default 'requerente',
  nova_area_atuacao text default null
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  solicitante public.perfis;
  alvo public.perfis;
  outros_super_admins bigint;
  area_normalizada text := nullif(trim(nova_area_atuacao), '');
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

  if novo_papel = 'tecnico' and novo_estado = 'ativo' and (
    area_normalizada is null
    or area_normalizada not in (
      'hardware',
      'software',
      'rede',
      'acesso',
      'email',
      'impressora',
      'telefonia',
      'seguranca',
      'outro_ti'
    )
  ) then
    raise exception 'Defina uma área de atuação para o técnico'
      using errcode = '22023';
  end if;

  if novo_papel <> 'tecnico' then
    area_normalizada := null;
  end if;

  select * into alvo
  from public.perfis p
  where p.id = membro_id
    and p.empresa_id = solicitante.empresa_id
  for update;

  if alvo.id is null then
    raise exception 'Membro indisponível' using errcode = '42501';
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
      papel = novo_papel,
      area_atuacao = area_normalizada
  where id = alvo.id;
end;
$$;
revoke all on function public.revisar_membro(uuid, text, text, text)
  from public, anon;
grant execute on function public.revisar_membro(uuid, text, text, text)
  to authenticated;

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
    empresa_id,
    requerente_id,
    titulo,
    descricao,
    estado,
    origem,
    categoria,
    resolvido_por,
    resolvido_em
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
  )
  returning id into novo_chamado_id;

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

commit;
