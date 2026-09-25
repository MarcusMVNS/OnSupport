begin;

-- Técnicos autorizados e super-admins passam pelo mesmo ponto de atribuição.
-- O nome histórico da tabela é mantido para evitar uma migração destrutiva,
-- mas ela agora representa todos os responsáveis técnicos pelo chamado.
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
    or chamado_atual.requerente_id = perfil_autor.id
    or perfil_autor.papel not in ('tecnico', 'super_admin') then
    return new;
  end if;

  if perfil_autor.papel = 'tecnico'
    and not exists (
      select 1
      from public.tecnicos_areas ta
      where ta.tecnico_id = perfil_autor.id
        and ta.area_codigo = chamado_atual.categoria
    ) then
    return new;
  end if;

  insert into public.chamados_tecnicos as atribuicao(
    chamado_id, tecnico_id, atribuido_em, ultima_interacao_em
  ) values (
    new.chamado_id, new.autor_id, new.criado_em, new.criado_em
  )
  on conflict (chamado_id, tecnico_id)
  do update set ultima_interacao_em = greatest(
    atribuicao.ultima_interacao_em,
    excluded.ultima_interacao_em
  );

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

drop trigger if exists ao_tecnico_interagir_chamado
  on public.mensagens_chamado;
create trigger ao_tecnico_interagir_chamado
after insert on public.mensagens_chamado
for each row execute function public.atribuir_tecnico_ao_interagir();

-- Recupera atribuições que não foram registradas pelas versões anteriores.
with interacoes as (
  select m.chamado_id, m.autor_id, m.criado_em as interagiu_em
  from public.mensagens_chamado m
  union all
  select s.chamado_id, s.proposta_por, s.proposta_em
  from public.solucoes_chamado s
), interacoes_validas as (
  select i.chamado_id, i.autor_id, i.interagiu_em
  from interacoes i
  join public.chamados c on c.id = i.chamado_id
  join public.perfis p on p.id = i.autor_id
  where p.empresa_id = c.empresa_id
    and p.id <> c.requerente_id
    and (
      p.papel = 'super_admin'
      or (
        p.papel = 'tecnico'
        and exists (
          select 1
          from public.tecnicos_areas ta
          where ta.tecnico_id = p.id
            and ta.area_codigo = c.categoria
        )
      )
    )
)
insert into public.chamados_tecnicos as atribuicao(
  chamado_id, tecnico_id, atribuido_em, ultima_interacao_em
)
select chamado_id, autor_id, min(interagiu_em), max(interagiu_em)
from interacoes_validas
group by chamado_id, autor_id
on conflict (chamado_id, tecnico_id) do update
set atribuido_em = least(
      atribuicao.atribuido_em,
      excluded.atribuido_em
    ),
    ultima_interacao_em = greatest(
      atribuicao.ultima_interacao_em,
      excluded.ultima_interacao_em
    );

-- Propor uma solução também é uma interação técnica e deve atribuir o autor,
-- inclusive quando ele for super-admin.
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

  insert into public.chamados_tecnicos as atribuicao(
    chamado_id, tecnico_id, atribuido_em, ultima_interacao_em
  ) values (
    chamado_atual.id, perfil_atual.id, now(), now()
  )
  on conflict (chamado_id, tecnico_id)
  do update set ultima_interacao_em = greatest(
    atribuicao.ultima_interacao_em,
    excluded.ultima_interacao_em
  );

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

-- O detalhe expõe quem assumiu o atendimento e distingue técnicos de
-- super-admins. O mesmo retorno é usado pelas duas visões do chamado.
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
          'papel', p.papel,
          'atribuido_em', ct.atribuido_em,
          'ultima_interacao_em', ct.ultima_interacao_em
        ) order by ct.atribuido_em, p.id
      )
      from public.chamados_tecnicos ct
      join public.perfis p on p.id = ct.tecnico_id
      where ct.chamado_id = c.id
    ), '[]'::jsonb),
    'solucoes_ia', coalesce((
      select to_jsonb(t.solucoes)
      from public.triagens_ia t
      where t.chamado_id = c.id
      limit 1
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

-- A paginação acontece no PostgreSQL. A categoria deixa de ser um bloqueio:
-- ela melhora a ordem e funciona como fallback quando não houver palavras em
-- comum. Técnicos recebem somente resultados de suas próprias áreas.
drop function public.buscar_chamados_semelhantes(uuid, integer);

create function public.buscar_chamados_semelhantes(
  chamado_alvo_id uuid,
  limite_resultados integer default 3,
  deslocamento_resultados integer default 0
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
    select count(distinct palavra_candidata.id)::integer
      as palavras_em_comum
    from public.chamados_palavras_chave candidata
    join public.palavras_chave palavra_candidata
      on palavra_candidata.id = candidata.palavra_chave_id
    where candidata.chamado_id = c.id
      and exists (
        select 1
        from public.chamados_palavras_chave alvo
        join public.palavras_chave palavra_alvo
          on palavra_alvo.id = alvo.palavra_chave_id
        where alvo.chamado_id = chamado_atual.id
          and (
            palavra_candidata.termo = palavra_alvo.termo
            or (
              length(palavra_candidata.termo) >= 4
              and length(palavra_alvo.termo) >= 4
              and (
                palavra_candidata.termo like palavra_alvo.termo || '%'
                or palavra_alvo.termo like palavra_candidata.termo || '%'
              )
            )
          )
      )
  ) similaridade
  where c.empresa_id = chamado_atual.empresa_id
    and c.id <> chamado_atual.id
    and c.estado = 'resolvido'
    and (
      perfil_atual.papel = 'super_admin'
      or exists (
        select 1
        from public.tecnicos_areas ta
        where ta.tecnico_id = perfil_atual.id
          and ta.area_codigo = c.categoria
      )
    )
    and (
      similaridade.palavras_em_comum > 0
      or c.categoria = chamado_atual.categoria
    )
  order by
    similaridade.palavras_em_comum desc,
    (c.categoria = chamado_atual.categoria) desc,
    c.resolvido_em desc nulls last,
    c.id
  limit greatest(least(coalesce(limite_resultados, 3), 10), 1)
  offset greatest(coalesce(deslocamento_resultados, 0), 0);
end;
$$;
revoke all on function public.buscar_chamados_semelhantes(
  uuid, integer, integer
) from public, anon;
grant execute on function public.buscar_chamados_semelhantes(
  uuid, integer, integer
) to authenticated;

commit;
