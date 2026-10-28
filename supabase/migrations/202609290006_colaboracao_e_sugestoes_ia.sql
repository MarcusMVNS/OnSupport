begin;

-- Centraliza o acesso ao chamado para que mensagens públicas, complementos,
-- anexos e conteúdo técnico usem exatamente o mesmo limite de empresa e área.
create function public.pode_acessar_chamado(
  chamado_alvo_id uuid,
  incluir_requerente boolean default true
) returns boolean
language sql stable security definer set search_path = '' as $$
  select public.pode_acessar_sistema() and exists (
    select 1
    from public.chamados c
    join public.perfis p on p.id = (select auth.uid())
    where c.id = chamado_alvo_id
      and c.empresa_id = p.empresa_id
      and p.estado = 'ativo'
      and (
        (incluir_requerente and c.requerente_id = p.id)
        or (
          c.requerente_id <> p.id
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
      )
  );
$$;
revoke all on function public.pode_acessar_chamado(uuid, boolean)
  from public, anon;
grant execute on function public.pode_acessar_chamado(uuid, boolean)
  to authenticated;

-- Notas internas formam um registro técnico append-only. Elas não dividem
-- tabela, políticas nem retorno público com a conversa do requerente.
create table public.notas_internas_chamado (
  id uuid primary key default gen_random_uuid(),
  chamado_id uuid not null
    references public.chamados(id) on delete cascade,
  autor_id uuid not null
    references public.perfis(id) on delete restrict,
  conteudo text not null,
  criado_em timestamptz not null default now(),

  constraint notas_internas_conteudo_check
    check (length(trim(conteudo)) between 3 and 8000)
);

create index notas_internas_chamado_data_idx
  on public.notas_internas_chamado(chamado_id, criado_em, id);

alter table public.notas_internas_chamado enable row level security;
revoke all on public.notas_internas_chamado from anon, authenticated;
grant select on public.notas_internas_chamado to authenticated;

create policy nota_interna_leitura_tecnica on public.notas_internas_chamado
for select to authenticated
using (public.pode_acessar_chamado(chamado_id, false));

create function public.registrar_nota_interna_chamado(
  chamado_alvo_id uuid,
  novo_conteudo text
) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  nova_nota public.notas_internas_chamado;
  autor_atual public.perfis;
begin
  perform public.exigir_acesso_sistema();

  if not public.pode_acessar_chamado(chamado_alvo_id, false) then
    raise exception 'Acesso técnico ao chamado obrigatório'
      using errcode = '42501';
  end if;
  if novo_conteudo is null
    or length(trim(novo_conteudo)) not between 3 and 8000 then
    raise exception 'A nota interna deve ter entre 3 e 8000 caracteres'
      using errcode = '22023';
  end if;

  select * into autor_atual
  from public.perfis p
  where p.id = (select auth.uid());

  insert into public.notas_internas_chamado(
    chamado_id,
    autor_id,
    conteudo
  ) values (
    chamado_alvo_id,
    autor_atual.id,
    trim(novo_conteudo)
  ) returning * into nova_nota;

  return to_jsonb(nova_nota) || jsonb_build_object(
    'autor_nome', autor_atual.nome_completo,
    'autor_papel', autor_atual.papel
  );
end;
$$;
revoke all on function public.registrar_nota_interna_chamado(uuid, text)
  from public, anon;
grant execute on function public.registrar_nota_interna_chamado(uuid, text)
  to authenticated;

-- Registrar uma nota também representa atuação técnica: atribui o autor e
-- inicia chamados novos sem misturar o conteúdo com a conversa pública.
create trigger ao_tecnico_registrar_nota_interna
after insert on public.notas_internas_chamado
for each row execute function public.atribuir_tecnico_ao_interagir();

-- Complementos são eventos públicos do histórico, criados depois que o
-- requerente informa que as orientações da triagem não resolveram o problema.
create table public.complementos_chamado (
  id uuid primary key default gen_random_uuid(),
  chamado_id uuid not null
    references public.chamados(id) on delete cascade,
  autor_id uuid not null
    references public.perfis(id) on delete restrict,
  conteudo text,
  criado_em timestamptz not null default now(),

  constraint complementos_chamado_conteudo_check
    check (
      conteudo is null
      or length(trim(conteudo)) between 3 and 4000
    )
);

create index complementos_chamado_data_idx
  on public.complementos_chamado(chamado_id, criado_em, id);

alter table public.complementos_chamado enable row level security;
revoke all on public.complementos_chamado from anon, authenticated;
grant select on public.complementos_chamado to authenticated;

create policy complemento_chamado_leitura on public.complementos_chamado
for select to authenticated
using (public.pode_acessar_chamado(chamado_id, true));

create table public.anexos_chamado (
  id uuid primary key default gen_random_uuid(),
  complemento_id uuid not null
    references public.complementos_chamado(id) on delete cascade,
  chamado_id uuid not null
    references public.chamados(id) on delete cascade,
  enviado_por uuid not null
    references public.perfis(id) on delete restrict,
  nome_arquivo text not null,
  caminho_arquivo text not null unique,
  tipo_mime text not null,
  tamanho_bytes integer not null,
  criado_em timestamptz not null default now(),

  constraint anexos_chamado_nome_check
    check (
      length(trim(nome_arquivo)) between 1 and 180
      and nome_arquivo !~ E'[\\n\\r\\t]'
    ),
  constraint anexos_chamado_mime_check
    check (
      tipo_mime in (
        'image/jpeg',
        'image/png',
        'image/webp',
        'application/pdf',
        'text/plain'
      )
    ),
  constraint anexos_chamado_tamanho_check
    check (tamanho_bytes between 1 and 5242880)
);

create index anexos_chamado_complemento_idx
  on public.anexos_chamado(complemento_id, criado_em, id);
create index anexos_chamado_chamado_idx
  on public.anexos_chamado(chamado_id, criado_em, id);

alter table public.anexos_chamado enable row level security;
revoke all on public.anexos_chamado from anon, authenticated;
grant select on public.anexos_chamado to authenticated;

create policy anexo_chamado_leitura on public.anexos_chamado
for select to authenticated
using (public.pode_acessar_chamado(chamado_id, true));

insert into storage.buckets(
  id,
  name,
  public,
  file_size_limit,
  allowed_mime_types
) values (
  'anexos_chamados',
  'anexos_chamados',
  false,
  5242880,
  array[
    'image/jpeg',
    'image/png',
    'image/webp',
    'application/pdf',
    'text/plain'
  ]
)
on conflict (id) do update
set name = excluded.name,
    public = excluded.public,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

create function public.pode_enviar_anexo_chamado(caminho_alvo text)
returns boolean
language plpgsql stable security definer set search_path = '' as $$
declare
  empresa_caminho uuid;
  chamado_caminho uuid;
  usuario_caminho uuid;
begin
  if caminho_alvo is null or caminho_alvo !~ (
    '^[0-9a-f-]{36}/[0-9a-f-]{36}/[0-9a-f-]{36}/'
    || 'anexo_[0-9]{13}_[0-9]{1,2}[.](jpg|jpeg|png|webp|pdf|txt)$'
  ) then
    return false;
  end if;

  empresa_caminho := split_part(caminho_alvo, '/', 1)::uuid;
  chamado_caminho := split_part(caminho_alvo, '/', 2)::uuid;
  usuario_caminho := split_part(caminho_alvo, '/', 3)::uuid;

  return usuario_caminho = (select auth.uid())
    and public.pode_acessar_sistema()
    and exists (
      select 1
      from public.chamados c
      where c.id = chamado_caminho
        and c.empresa_id = empresa_caminho
        and c.requerente_id = usuario_caminho
    );
exception when invalid_text_representation then
  return false;
end;
$$;
revoke all on function public.pode_enviar_anexo_chamado(text)
  from public, anon;
grant execute on function public.pode_enviar_anexo_chamado(text)
  to authenticated;

create function public.pode_ler_anexo_chamado(caminho_alvo text)
returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1
    from public.anexos_chamado a
    where a.caminho_arquivo = caminho_alvo
      and public.pode_acessar_chamado(a.chamado_id, true)
  );
$$;
revoke all on function public.pode_ler_anexo_chamado(text)
  from public, anon;
grant execute on function public.pode_ler_anexo_chamado(text)
  to authenticated;

create function public.pode_excluir_anexo_pendente(caminho_alvo text)
returns boolean
language sql stable security definer set search_path = '' as $$
  select public.pode_enviar_anexo_chamado(caminho_alvo)
    and not exists (
      select 1
      from public.anexos_chamado a
      where a.caminho_arquivo = caminho_alvo
    );
$$;
revoke all on function public.pode_excluir_anexo_pendente(text)
  from public, anon;
grant execute on function public.pode_excluir_anexo_pendente(text)
  to authenticated;

drop policy if exists anexo_chamado_storage_leitura on storage.objects;
drop policy if exists anexo_chamado_storage_criacao on storage.objects;
drop policy if exists anexo_chamado_storage_exclusao on storage.objects;

create policy anexo_chamado_storage_leitura on storage.objects
for select to authenticated
using (
  bucket_id = 'anexos_chamados'
  and public.pode_ler_anexo_chamado(name)
);

create policy anexo_chamado_storage_criacao on storage.objects
for insert to authenticated
with check (
  bucket_id = 'anexos_chamados'
  and public.pode_enviar_anexo_chamado(name)
);

create policy anexo_chamado_storage_exclusao on storage.objects
for delete to authenticated
using (
  bucket_id = 'anexos_chamados'
  and public.pode_excluir_anexo_pendente(name)
);

create function public.finalizar_triagem_com_complemento(
  triagem_alvo_id uuid,
  novo_complemento text default null
) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  chamado_criado_id uuid;
  complemento_criado public.complementos_chamado;
  perfil_atual public.perfis;
  empresa_atual_id uuid;
  complemento_normalizado text := nullif(trim(coalesce(novo_complemento, '')), '');
begin
  perform public.exigir_acesso_sistema();

  if complemento_normalizado is not null
    and length(complemento_normalizado) not between 3 and 4000 then
    raise exception 'O complemento deve ter entre 3 e 4000 caracteres'
      using errcode = '22023';
  end if;

  select * into perfil_atual
  from public.perfis p
  where p.id = (select auth.uid());

  chamado_criado_id := public.finalizar_triagem(triagem_alvo_id, false);

  select c.empresa_id into empresa_atual_id
  from public.chamados c
  where c.id = chamado_criado_id;

  insert into public.complementos_chamado(
    chamado_id,
    autor_id,
    conteudo
  ) values (
    chamado_criado_id,
    perfil_atual.id,
    complemento_normalizado
  ) returning * into complemento_criado;

  return jsonb_build_object(
    'chamado_id', chamado_criado_id,
    'complemento_id', complemento_criado.id,
    'empresa_id', empresa_atual_id
  );
end;
$$;
revoke all on function public.finalizar_triagem_com_complemento(uuid, text)
  from public, anon;
grant execute on function public.finalizar_triagem_com_complemento(uuid, text)
  to authenticated;

create function public.registrar_anexo_chamado(
  complemento_alvo_id uuid,
  chamado_alvo_id uuid,
  novo_nome_arquivo text,
  novo_caminho_arquivo text,
  novo_tipo_mime text,
  novo_tamanho_bytes integer
) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  perfil_atual public.perfis;
  chamado_atual public.chamados;
  complemento_atual public.complementos_chamado;
  metadados_arquivo jsonb;
  mime_arquivo text;
  tamanho_arquivo_texto text;
  tamanho_arquivo integer;
  extensao_arquivo text;
  novo_anexo public.anexos_chamado;
begin
  perform public.exigir_acesso_sistema();

  select * into perfil_atual
  from public.perfis p
  where p.id = (select auth.uid());
  select * into chamado_atual
  from public.chamados c
  where c.id = chamado_alvo_id;
  select * into complemento_atual
  from public.complementos_chamado cp
  where cp.id = complemento_alvo_id;

  if perfil_atual.id is null
    or chamado_atual.id is null
    or complemento_atual.id is null
    or chamado_atual.requerente_id <> perfil_atual.id
    or chamado_atual.empresa_id <> perfil_atual.empresa_id
    or complemento_atual.chamado_id <> chamado_atual.id
    or complemento_atual.autor_id <> perfil_atual.id then
    raise exception 'Complemento do chamado indisponível'
      using errcode = '42501';
  end if;

  if novo_nome_arquivo is null
    or length(trim(novo_nome_arquivo)) not between 1 and 180
    or novo_nome_arquivo ~ E'[\\n\\r\\t]' then
    raise exception 'Nome do anexo inválido' using errcode = '22023';
  end if;
  if novo_caminho_arquivo is null
    or not public.pode_enviar_anexo_chamado(novo_caminho_arquivo) then
    raise exception 'Caminho do anexo inválido' using errcode = '22023';
  end if;
  if novo_tipo_mime not in (
      'image/jpeg', 'image/png', 'image/webp', 'application/pdf', 'text/plain'
    )
    or novo_tamanho_bytes is null
    or novo_tamanho_bytes not between 1 and 5242880 then
    raise exception 'Formato ou tamanho do anexo inválido'
      using errcode = '22023';
  end if;

  select o.metadata into metadados_arquivo
  from storage.objects o
  where o.bucket_id = 'anexos_chamados'
    and o.name = novo_caminho_arquivo;
  if not found then
    raise exception 'Envie o anexo antes de registrá-lo'
      using errcode = '22023';
  end if;

  mime_arquivo := lower(coalesce(metadados_arquivo->>'mimetype', ''));
  tamanho_arquivo_texto := metadados_arquivo->>'size';
  extensao_arquivo := lower(substring(novo_caminho_arquivo from '[.]([^.]+)$'));

  if tamanho_arquivo_texto is null
    or tamanho_arquivo_texto !~ '^[0-9]+$' then
    raise exception 'Metadados do anexo inválidos' using errcode = '22023';
  end if;
  tamanho_arquivo := tamanho_arquivo_texto::integer;

  if mime_arquivo <> novo_tipo_mime
    or tamanho_arquivo <> novo_tamanho_bytes
    or not (
      (novo_tipo_mime = 'image/jpeg' and extensao_arquivo in ('jpg', 'jpeg'))
      or (novo_tipo_mime = 'image/png' and extensao_arquivo = 'png')
      or (novo_tipo_mime = 'image/webp' and extensao_arquivo = 'webp')
      or (novo_tipo_mime = 'application/pdf' and extensao_arquivo = 'pdf')
      or (novo_tipo_mime = 'text/plain' and extensao_arquivo = 'txt')
    ) then
    raise exception 'O conteúdo do anexo não corresponde ao arquivo informado'
      using errcode = '22023';
  end if;

  insert into public.anexos_chamado(
    complemento_id,
    chamado_id,
    enviado_por,
    nome_arquivo,
    caminho_arquivo,
    tipo_mime,
    tamanho_bytes
  ) values (
    complemento_atual.id,
    chamado_atual.id,
    perfil_atual.id,
    trim(novo_nome_arquivo),
    novo_caminho_arquivo,
    novo_tipo_mime,
    novo_tamanho_bytes
  ) returning * into novo_anexo;

  return to_jsonb(novo_anexo);
end;
$$;
revoke all on function public.registrar_anexo_chamado(
  uuid, uuid, text, text, text, integer
) from public, anon;
grant execute on function public.registrar_anexo_chamado(
  uuid, uuid, text, text, text, integer
) to authenticated;

-- Sugestões adicionais são suporte interno à equipe. As duas orientações
-- originais continuam vinculadas à triagem e visíveis também ao requerente.
create table public.sugestoes_ia_chamado (
  id uuid primary key default gen_random_uuid(),
  chamado_id uuid not null
    references public.chamados(id) on delete cascade,
  solicitado_por uuid not null
    references public.perfis(id) on delete restrict,
  sugestoes text[] not null,
  modelo_ia text not null,
  tokens_entrada integer not null default 0,
  tokens_saida integer not null default 0,
  criado_em timestamptz not null default now(),

  constraint sugestoes_ia_quantidade_check
    check (
      cardinality(sugestoes) = 2
      and array_lower(sugestoes, 1) = 1
      and array_upper(sugestoes, 1) = 2
    ),
  constraint sugestoes_ia_conteudo_check
    check (
      array_position(sugestoes, null) is null
      and length(trim(sugestoes[1])) between 3 and 700
      and length(trim(sugestoes[2])) between 3 and 700
      and lower(trim(sugestoes[1])) <> lower(trim(sugestoes[2]))
    ),
  constraint sugestoes_ia_modelo_check
    check (length(trim(modelo_ia)) between 2 and 100),
  constraint sugestoes_ia_tokens_check
    check (tokens_entrada >= 0 and tokens_saida >= 0)
);

create index sugestoes_ia_chamado_data_idx
  on public.sugestoes_ia_chamado(chamado_id, criado_em, id);
create index sugestoes_ia_solicitante_data_idx
  on public.sugestoes_ia_chamado(solicitado_por, criado_em desc);

alter table public.sugestoes_ia_chamado enable row level security;
revoke all on public.sugestoes_ia_chamado from anon, authenticated;
grant select on public.sugestoes_ia_chamado to authenticated;

create policy sugestoes_ia_leitura_tecnica on public.sugestoes_ia_chamado
for select to authenticated
using (public.pode_acessar_chamado(chamado_id, false));

create function public.preparar_contexto_sugestoes_ia(
  chamado_alvo_id uuid
) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  chamado_atual public.chamados;
  perfil_atual public.perfis;
  solicitacoes_recentes bigint;
  solicitacoes_dia bigint;
begin
  perform public.exigir_acesso_sistema();

  if not public.pode_acessar_chamado(chamado_alvo_id, false) then
    raise exception 'Acesso técnico ao chamado obrigatório'
      using errcode = '42501';
  end if;

  select * into perfil_atual
  from public.perfis p
  where p.id = (select auth.uid());
  select * into chamado_atual
  from public.chamados c
  where c.id = chamado_alvo_id;

  if chamado_atual.estado = 'encerrado' then
    raise exception 'Chamado encerrado não aceita novas sugestões'
      using errcode = '22023';
  end if;

  select count(*) into solicitacoes_recentes
  from public.sugestoes_ia_chamado s
  where s.solicitado_por = perfil_atual.id
    and s.criado_em >= now() - interval '1 minute';
  if solicitacoes_recentes >= 3 then
    raise exception 'Aguarde um momento antes de solicitar novas sugestões'
      using errcode = '54000';
  end if;

  select count(*) into solicitacoes_dia
  from public.sugestoes_ia_chamado s
  where s.solicitado_por = perfil_atual.id
    and s.criado_em >= now() - interval '24 hours';
  if solicitacoes_dia >= 20 then
    raise exception 'Limite diário de sugestões atingido'
      using errcode = '54000';
  end if;

  return jsonb_build_object(
    'chamado', jsonb_build_object(
      'id', chamado_atual.id,
      'titulo', chamado_atual.titulo,
      'descricao', chamado_atual.descricao,
      'relato_original_triagem', (
        select t.relato
        from public.triagens_ia t
        where t.chamado_id = chamado_atual.id
        limit 1
      ),
      'resumo_triagem', (
        select t.resumo
        from public.triagens_ia t
        where t.chamado_id = chamado_atual.id
        limit 1
      ),
      'categoria', chamado_atual.categoria,
      'estado', chamado_atual.estado,
      'palavras_chave', public.obter_palavras_chave_chamado(chamado_atual.id)
    ),
    'mensagens_publicas', coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'autor_papel', p.papel,
          'conteudo', m.conteudo,
          'criado_em', m.criado_em
        ) order by m.criado_em, m.id
      )
      from public.mensagens_chamado m
      join public.perfis p on p.id = m.autor_id
      where m.chamado_id = chamado_atual.id
    ), '[]'::jsonb),
    'complementos', coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'conteudo', cp.conteudo,
          'criado_em', cp.criado_em,
          'anexos', coalesce((
            select jsonb_agg(a.nome_arquivo order by a.criado_em, a.id)
            from public.anexos_chamado a
            where a.complemento_id = cp.id
          ), '[]'::jsonb)
        ) order by cp.criado_em, cp.id
      )
      from public.complementos_chamado cp
      where cp.chamado_id = chamado_atual.id
    ), '[]'::jsonb),
    'notas_internas', coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'conteudo', n.conteudo,
          'criado_em', n.criado_em
        ) order by n.criado_em, n.id
      )
      from public.notas_internas_chamado n
      where n.chamado_id = chamado_atual.id
    ), '[]'::jsonb),
    'solucoes_humanas', coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'conteudo', s.conteudo,
          'estado', s.estado,
          'justificativa_recusa', s.justificativa_recusa
        ) order by s.proposta_em, s.id
      )
      from public.solucoes_chamado s
      where s.chamado_id = chamado_atual.id
    ), '[]'::jsonb),
    'sugestoes_existentes', coalesce((
      select jsonb_agg(valor order by origem_ordem, lote_ordem, item_ordem)
      from (
        select sugestao as valor, 0 as origem_ordem,
          t.criado_em as lote_ordem, ordem as item_ordem
        from public.triagens_ia t
        cross join lateral unnest(t.solucoes) with ordinality item(sugestao, ordem)
        where t.chamado_id = chamado_atual.id
        union all
        select sugestao, 1, s.criado_em, ordem
        from public.sugestoes_ia_chamado s
        cross join lateral unnest(s.sugestoes) with ordinality item(sugestao, ordem)
        where s.chamado_id = chamado_atual.id
      ) todas
    ), '[]'::jsonb)
  );
end;
$$;
revoke all on function public.preparar_contexto_sugestoes_ia(uuid)
  from public, anon;
grant execute on function public.preparar_contexto_sugestoes_ia(uuid)
  to authenticated;

create function public.registrar_sugestoes_ia_chamado(
  chamado_alvo_id uuid,
  solicitante_id uuid,
  novas_sugestoes text[],
  modelo_utilizado text,
  quantidade_tokens_entrada integer,
  quantidade_tokens_saida integer
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  chamado_atual public.chamados;
  solicitante public.perfis;
  sugestao_id uuid;
begin
  select * into chamado_atual
  from public.chamados c
  where c.id = chamado_alvo_id
  for update;
  select * into solicitante
  from public.perfis p
  where p.id = solicitante_id;

  if chamado_atual.id is null
    or solicitante.id is null
    or solicitante.estado <> 'ativo'
    or solicitante.empresa_id <> chamado_atual.empresa_id
    or solicitante.id = chamado_atual.requerente_id
    or chamado_atual.estado = 'encerrado'
    or not (
      solicitante.papel = 'super_admin'
      or (
        solicitante.papel = 'tecnico'
        and exists (
          select 1
          from public.tecnicos_areas ta
          where ta.tecnico_id = solicitante.id
            and ta.area_codigo = chamado_atual.categoria
        )
      )
    ) then
    raise exception 'Chamado indisponível para sugestões da IA'
      using errcode = '42501';
  end if;

  if novas_sugestoes is null
    or cardinality(novas_sugestoes) <> 2
    or exists (
      select 1
      from unnest(novas_sugestoes) item(sugestao)
      where item.sugestao is null
        or length(trim(item.sugestao)) not between 3 and 700
    )
    or lower(trim(novas_sugestoes[1])) = lower(trim(novas_sugestoes[2]))
    or modelo_utilizado is null
    or length(trim(modelo_utilizado)) not between 2 and 100
    or quantidade_tokens_entrada is null
    or quantidade_tokens_entrada < 0
    or quantidade_tokens_saida is null
    or quantidade_tokens_saida < 0 then
    raise exception 'Resposta de sugestões da IA inválida'
      using errcode = '22023';
  end if;

  if exists (
    select 1
    from unnest(novas_sugestoes) nova(sugestao)
    join (
      select unnest(t.solucoes) as sugestao
      from public.triagens_ia t
      where t.chamado_id = chamado_atual.id
      union all
      select unnest(s.sugestoes)
      from public.sugestoes_ia_chamado s
      where s.chamado_id = chamado_atual.id
    ) existente
      on lower(trim(existente.sugestao)) = lower(trim(nova.sugestao))
  ) then
    raise exception 'As novas sugestões não podem repetir orientações anteriores'
      using errcode = '22023';
  end if;

  insert into public.sugestoes_ia_chamado(
    chamado_id,
    solicitado_por,
    sugestoes,
    modelo_ia,
    tokens_entrada,
    tokens_saida
  ) values (
    chamado_atual.id,
    solicitante.id,
    array[
      trim(novas_sugestoes[1]),
      trim(novas_sugestoes[2])
    ],
    trim(modelo_utilizado),
    quantidade_tokens_entrada,
    quantidade_tokens_saida
  ) returning id into sugestao_id;

  return sugestao_id;
end;
$$;
revoke all on function public.registrar_sugestoes_ia_chamado(
  uuid, uuid, text[], text, integer, integer
) from public, anon, authenticated;
grant execute on function public.registrar_sugestoes_ia_chamado(
  uuid, uuid, text[], text, integer, integer
) to service_role;

-- Preserva todas as camadas anteriores do detalhe e acrescenta os novos
-- históricos sem expor notas nem sugestões técnicas ao requerente.
alter function public.obter_detalhes_chamado_sem_onboarding(uuid)
  rename to obter_detalhes_chamado_antes_colaboracao;
revoke all on function public.obter_detalhes_chamado_antes_colaboracao(uuid)
  from public, anon, authenticated;

create function public.obter_detalhes_chamado_sem_onboarding(
  chamado_alvo_id uuid
) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  resultado jsonb;
  pode_tratar boolean;
  complementos jsonb;
  notas jsonb := '[]'::jsonb;
  sugestoes_adicionais jsonb := '[]'::jsonb;
begin
  resultado := public.obter_detalhes_chamado_antes_colaboracao(
    chamado_alvo_id
  );
  pode_tratar := coalesce((resultado->>'pode_tratar')::boolean, false);

  select coalesce(jsonb_agg(
    jsonb_build_object(
      'id', cp.id,
      'autor_id', cp.autor_id,
      'autor_nome', p.nome_completo,
      'conteudo', cp.conteudo,
      'criado_em', cp.criado_em,
      'anexos', coalesce((
        select jsonb_agg(
          jsonb_build_object(
            'id', a.id,
            'nome_arquivo', a.nome_arquivo,
            'caminho_arquivo', a.caminho_arquivo,
            'tipo_mime', a.tipo_mime,
            'tamanho_bytes', a.tamanho_bytes,
            'criado_em', a.criado_em
          ) order by a.criado_em, a.id
        )
        from public.anexos_chamado a
        where a.complemento_id = cp.id
      ), '[]'::jsonb)
    ) order by cp.criado_em, cp.id
  ), '[]'::jsonb) into complementos
  from public.complementos_chamado cp
  join public.perfis p on p.id = cp.autor_id
  where cp.chamado_id = chamado_alvo_id;

  if pode_tratar then
    select coalesce(jsonb_agg(
      jsonb_build_object(
        'id', n.id,
        'autor_id', n.autor_id,
        'autor_nome', p.nome_completo,
        'autor_papel', p.papel,
        'conteudo', n.conteudo,
        'criado_em', n.criado_em
      ) order by n.criado_em, n.id
    ), '[]'::jsonb) into notas
    from public.notas_internas_chamado n
    join public.perfis p on p.id = n.autor_id
    where n.chamado_id = chamado_alvo_id;

    select coalesce(jsonb_agg(
      jsonb_build_object(
        'id', s.id,
        'solicitado_por_id', s.solicitado_por,
        'solicitado_por_nome', p.nome_completo,
        'sugestoes', s.sugestoes,
        'modelo_ia', s.modelo_ia,
        'criado_em', s.criado_em
      ) order by s.criado_em, s.id
    ), '[]'::jsonb) into sugestoes_adicionais
    from public.sugestoes_ia_chamado s
    join public.perfis p on p.id = s.solicitado_por
    where s.chamado_id = chamado_alvo_id;
  end if;

  return resultado || jsonb_build_object(
    'complementos', complementos,
    'notas_internas', notas,
    'sugestoes_ia_adicionais', sugestoes_adicionais
  );
end;
$$;
revoke all on function public.obter_detalhes_chamado_sem_onboarding(uuid)
  from public, anon, authenticated;

commit;
