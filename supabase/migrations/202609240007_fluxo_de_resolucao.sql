begin;

-- As palavras-chave produzidas na triagem acompanham o chamado para permitir
-- a busca de casos semelhantes sem uma nova chamada à IA.
alter table public.chamados
  add column palavras_chave text[] not null default '{}';

update public.chamados c
set palavras_chave = t.palavras_chave
from public.triagens_ia t
where t.chamado_id = c.id;

alter table public.chamados add constraint chamados_palavras_chave_check
check (cardinality(palavras_chave) between 0 and 5);

-- O chamado aguarda a decisão do requerente depois que uma solução é proposta.
alter table public.chamados drop constraint chamados_estado_check;
alter table public.chamados drop constraint chamados_resolucao_check;

update public.chamados
set resolvido_por = coalesce(
      resolvido_por,
      case when origem = 'triagem_ia' then 'ia' else 'super_admin' end
    ),
    resolvido_em = coalesce(resolvido_em, criado_em)
where estado = 'resolvido';

update public.chamados
set resolvido_por = null,
    resolvido_em = null
where estado <> 'resolvido';

alter table public.chamados
  add constraint chamados_estado_check
    check (
      estado in (
        'aberto',
        'em_analise',
        'em_andamento',
        'aguardando_aprovacao',
        'resolvido'
      )
    ),
  add constraint chamados_resolucao_check
    check (
      (
        estado = 'resolvido'
        and resolvido_por is not null
        and resolvido_em is not null
      )
      or (
        estado <> 'resolvido'
        and resolvido_por is null
        and resolvido_em is null
      )
    );

create table public.solucoes_chamado (
  id uuid primary key default gen_random_uuid(),
  chamado_id uuid not null
    references public.chamados(id) on delete cascade,
  proposta_por uuid not null
    references public.perfis(id) on delete restrict,
  conteudo text not null,
  estado text not null default 'aguardando',
  justificativa_recusa text,
  proposta_em timestamptz not null default now(),
  avaliada_em timestamptz,

  constraint solucoes_chamado_conteudo_check
    check (length(trim(conteudo)) between 3 and 4000),
  constraint solucoes_chamado_estado_check
    check (estado in ('aguardando', 'aceita', 'recusada')),
  constraint solucoes_chamado_avaliacao_check
    check (
      (
        estado = 'aguardando'
        and justificativa_recusa is null
        and avaliada_em is null
      )
      or (
        estado = 'aceita'
        and justificativa_recusa is null
        and avaliada_em is not null
      )
      or (
        estado = 'recusada'
        and justificativa_recusa is not null
        and length(trim(justificativa_recusa)) between 3 and 2000
        and avaliada_em is not null
      )
    )
);

create unique index solucoes_chamado_aguardando_idx
  on public.solucoes_chamado(chamado_id)
  where estado = 'aguardando';
create index solucoes_chamado_historico_idx
  on public.solucoes_chamado(chamado_id, proposta_em desc);

alter table public.solucoes_chamado enable row level security;
revoke all on public.solucoes_chamado from anon, authenticated;
grant select on public.solucoes_chamado to authenticated;

create policy solucao_chamado_leitura on public.solucoes_chamado
for select to authenticated
using (
  exists (
    select 1
    from public.chamados c
    where c.id = chamado_id
  )
);

-- Mudanças de estado passam apenas pelas funções do fluxo de resolução.
revoke update (estado) on public.chamados from authenticated;
drop policy if exists chamado_atualizacao on public.chamados;

-- Chamados encerrados permanecem disponíveis para consulta, mas não recebem
-- novas interações. A política continua usando a leitura do chamado para
-- respeitar empresa, autoria e área técnica.
drop policy if exists mensagem_criacao on public.mensagens_chamado;
create policy mensagem_criacao on public.mensagens_chamado
for insert to authenticated
with check (
  autor_id = (select auth.uid())
  and exists (
    select 1
    from public.chamados c
    where c.id = chamado_id
      and c.estado <> 'resolvido'
  )
);

-- Uma resposta técnica também inicia o atendimento e mantém a atribuição.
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
      update public.chamados
      set estado = 'em_andamento'
      where id = chamado_atual.id;
    end if;
    return new;
  end if;

  if perfil_autor.papel <> 'tecnico'
    or perfil_autor.area_atuacao is null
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

  if chamado_atual.estado in ('aberto', 'em_analise') then
    update public.chamados
    set estado = 'em_andamento'
    where id = chamado_atual.id;
  end if;

  return new;
end;
$$;
revoke all on function public.atribuir_tecnico_ao_interagir()
  from public, anon, authenticated;

create function public.propor_solucao_chamado(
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
        and perfil_atual.area_atuacao = chamado_atual.categoria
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
    chamado_id,
    proposta_por,
    conteudo
  ) values (
    chamado_atual.id,
    perfil_atual.id,
    trim(nova_solucao)
  )
  returning id into solucao_id;

  if perfil_atual.papel = 'tecnico' then
    insert into public.chamados_tecnicos(
      chamado_id,
      tecnico_id,
      atribuido_em,
      ultima_interacao_em
    ) values (
      chamado_atual.id,
      perfil_atual.id,
      now(),
      now()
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
revoke all on function public.propor_solucao_chamado(uuid, text)
  from public, anon;
grant execute on function public.propor_solucao_chamado(uuid, text)
  to authenticated;

create function public.avaliar_solucao_chamado(
  chamado_alvo_id uuid,
  solucao_aceita boolean,
  justificativa text default null
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  perfil_atual public.perfis;
  chamado_atual public.chamados;
  solucao_atual public.solucoes_chamado;
  papel_resolvedor text;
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
    or chamado_atual.requerente_id <> perfil_atual.id then
    raise exception 'Somente o requerente pode avaliar a solução'
      using errcode = '42501';
  end if;

  if chamado_atual.estado <> 'aguardando_aprovacao'
    or solucao_aceita is null then
    raise exception 'Não existe solução aguardando avaliação'
      using errcode = '22023';
  end if;

  select * into solucao_atual
  from public.solucoes_chamado s
  where s.chamado_id = chamado_atual.id
    and s.estado = 'aguardando'
  for update;

  if solucao_atual.id is null then
    raise exception 'Solução indisponível' using errcode = '22023';
  end if;

  if solucao_aceita then
    select case
      when p.papel = 'super_admin' then 'super_admin'
      else 'tecnico'
    end into papel_resolvedor
    from public.perfis p
    where p.id = solucao_atual.proposta_por;

    update public.solucoes_chamado
    set estado = 'aceita',
        avaliada_em = now()
    where id = solucao_atual.id;

    update public.chamados
    set estado = 'resolvido',
        resolvido_por = coalesce(papel_resolvedor, 'tecnico'),
        resolvido_em = now()
    where id = chamado_atual.id;
    return;
  end if;

  if justificativa is null
    or length(trim(justificativa)) not between 3 and 2000 then
    raise exception 'Justifique a recusa com pelo menos 3 caracteres'
      using errcode = '22023';
  end if;

  update public.solucoes_chamado
  set estado = 'recusada',
      justificativa_recusa = trim(justificativa),
      avaliada_em = now()
  where id = solucao_atual.id;

  update public.chamados
  set estado = 'em_andamento',
      resolvido_por = null,
      resolvido_em = null
  where id = chamado_atual.id;
end;
$$;
revoke all on function public.avaliar_solucao_chamado(uuid, boolean, text)
  from public, anon;
grant execute on function public.avaliar_solucao_chamado(uuid, boolean, text)
  to authenticated;

create function public.obter_detalhes_chamado(chamado_alvo_id uuid)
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
      and perfil_atual.area_atuacao = chamado_atual.categoria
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
      'palavras_chave', c.palavras_chave,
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
revoke all on function public.obter_detalhes_chamado(uuid)
  from public, anon;
grant execute on function public.obter_detalhes_chamado(uuid)
  to authenticated;

create function public.buscar_chamados_semelhantes(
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
        and perfil_atual.area_atuacao = chamado_atual.categoria
      )
    ) then
    raise exception 'Acesso técnico ao chamado obrigatório'
      using errcode = '42501';
  end if;

  return query
  select
    c.id,
    c.titulo,
    c.descricao,
    c.categoria,
    c.palavras_chave,
    coalesce(
      (
        select s.conteudo
        from public.solucoes_chamado s
        where s.chamado_id = c.id
          and s.estado = 'aceita'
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
    select count(distinct lower(trim(palavra.valor)))::integer
      as palavras_em_comum
    from unnest(c.palavras_chave) as palavra(valor)
    where exists (
      select 1
      from unnest(chamado_atual.palavras_chave) as alvo(valor)
      where lower(trim(alvo.valor)) = lower(trim(palavra.valor))
    )
  ) similaridade
  where c.empresa_id = chamado_atual.empresa_id
    and c.categoria = chamado_atual.categoria
    and c.id <> chamado_atual.id
    and c.estado = 'resolvido'
    and (
      cardinality(chamado_atual.palavras_chave) = 0
      or similaridade.palavras_em_comum > 0
    )
  order by similaridade.palavras_em_comum desc, c.resolvido_em desc
  limit greatest(least(coalesce(limite_resultados, 5), 10), 1);
end;
$$;
revoke all on function public.buscar_chamados_semelhantes(uuid, integer)
  from public, anon;
grant execute on function public.buscar_chamados_semelhantes(uuid, integer)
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
    palavras_chave,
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
    triagem_atual.palavras_chave,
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
