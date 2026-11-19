-- 1) Código de acesso remoto (AnyDesk, TeamViewer...) informado pelo usuário.
-- 2) Assistente de IA em conversa para o analista resolver o chamado.
--
-- O código de acesso remoto fica fora de "perfis" para não ampliar quem pode
-- lê-lo: o próprio usuário e o super-admin da empresa leem a tabela; o técnico
-- só o recebe no detalhe de um chamado que ele pode tratar.
begin;

-- ---------------------------------------------------------------------------
-- Acesso remoto

create table public.perfis_acesso_remoto (
  perfil_id uuid primary key references public.perfis(id) on delete cascade,
  plataforma text not null,
  codigo text not null,
  atualizado_em timestamptz not null default now(),
  constraint perfis_acesso_remoto_plataforma_check check (
    plataforma in ('anydesk', 'teamviewer', 'rustdesk', 'chrome_remote_desktop', 'outro')
  ),
  constraint perfis_acesso_remoto_codigo_check check (
    length(btrim(codigo)) between 3 and 60 and codigo ~ '^[A-Za-z0-9@._: -]+$'
  )
);

alter table public.perfis_acesso_remoto enable row level security;
revoke all on public.perfis_acesso_remoto from anon, authenticated;
grant select on public.perfis_acesso_remoto to authenticated;
create policy acesso_remoto_leitura on public.perfis_acesso_remoto
for select to authenticated
using (
  perfil_id = (select auth.uid())
  or exists (
    select 1 from public.perfis p
    where p.id = perfil_id
      and public.eh_membro_empresa(p.empresa_id, array['super_admin'])
  )
);

-- Normaliza e valida o código. AnyDesk, TeamViewer e RustDesk usam IDs
-- numéricos (espaços e hífens são ignorados); o AnyDesk também aceita alias.
create function public.normalizar_acesso_remoto(plataforma_alvo text, codigo_informado text)
returns text language plpgsql immutable set search_path = '' as $$
declare
  codigo_limpo text := regexp_replace(btrim(coalesce(codigo_informado, '')), '\s+', ' ', 'g');
  digitos text := regexp_replace(codigo_limpo, '[\s-]', '', 'g');
begin
  if plataforma_alvo not in ('anydesk', 'teamviewer', 'rustdesk', 'chrome_remote_desktop', 'outro') then
    raise exception 'Plataforma de acesso remoto inválida' using errcode = '22023';
  end if;
  if plataforma_alvo in ('anydesk', 'teamviewer', 'rustdesk') and digitos ~ '^[0-9]{8,12}$' then
    return digitos;
  end if;
  if plataforma_alvo = 'anydesk' and lower(codigo_limpo) ~ '^[a-z0-9._-]+@[a-z0-9._-]+$' then
    return lower(codigo_limpo);
  end if;
  if plataforma_alvo in ('anydesk', 'teamviewer', 'rustdesk') then
    raise exception 'O ID de acesso remoto deve ter de 8 a 12 números' using errcode = '22023';
  end if;
  if length(codigo_limpo) not between 3 and 60 or codigo_limpo !~ '^[A-Za-z0-9@._: -]+$' then
    raise exception 'O código de acesso remoto deve ter de 3 a 60 caracteres, sem símbolos especiais'
      using errcode = '22023';
  end if;
  return codigo_limpo;
end;
$$;
revoke all on function public.normalizar_acesso_remoto(text, text) from public, anon;
grant execute on function public.normalizar_acesso_remoto(text, text) to authenticated;

-- Salva (ou remove, com os dois campos vazios) o acesso remoto do próprio usuário.
create function public.salvar_acesso_remoto(nova_plataforma text, novo_codigo text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  perfil_atual public.perfis;
  plataforma_normalizada text := nullif(lower(btrim(coalesce(nova_plataforma, ''))), '');
  codigo_informado text := nullif(btrim(coalesce(novo_codigo, '')), '');
  salvo public.perfis_acesso_remoto;
begin
  select * into perfil_atual from public.perfis p where p.id = (select auth.uid());
  if perfil_atual.id is null or perfil_atual.estado <> 'ativo' then
    raise exception 'Acesso de usuário ativo obrigatório' using errcode = '42501';
  end if;
  if plataforma_normalizada is null and codigo_informado is null then
    delete from public.perfis_acesso_remoto where perfil_id = perfil_atual.id;
    return '{}'::jsonb;
  end if;
  if plataforma_normalizada is null or codigo_informado is null then
    raise exception 'Informe a plataforma e o código de acesso remoto' using errcode = '22023';
  end if;
  insert into public.perfis_acesso_remoto (perfil_id, plataforma, codigo)
  values (
    perfil_atual.id,
    plataforma_normalizada,
    public.normalizar_acesso_remoto(plataforma_normalizada, codigo_informado)
  )
  on conflict (perfil_id) do update
    set plataforma = excluded.plataforma, codigo = excluded.codigo, atualizado_em = now()
  returning * into salvo;
  return to_jsonb(salvo);
end;
$$;
revoke all on function public.salvar_acesso_remoto(text, text) from public, anon;
grant execute on function public.salvar_acesso_remoto(text, text) to authenticated;

-- No cadastro, o app envia o acesso remoto nos metadados da conta. Um valor
-- inválido é ignorado para nunca impedir a criação da conta.
create function public.registrar_acesso_remoto_cadastro()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  metadados jsonb;
  plataforma_informada text;
  codigo_informado text;
begin
  select u.raw_user_meta_data into metadados from auth.users u where u.id = new.id;
  plataforma_informada := nullif(lower(btrim(coalesce(metadados->>'acesso_remoto_plataforma', ''))), '');
  codigo_informado := nullif(btrim(coalesce(metadados->>'acesso_remoto_codigo', '')), '');
  if plataforma_informada is null or codigo_informado is null then
    return new;
  end if;
  begin
    insert into public.perfis_acesso_remoto (perfil_id, plataforma, codigo)
    values (new.id, plataforma_informada, public.normalizar_acesso_remoto(plataforma_informada, codigo_informado))
    on conflict (perfil_id) do nothing;
  exception when others then
    raise warning 'Acesso remoto do cadastro ignorado: %', sqlerrm;
  end;
  return new;
end;
$$;
revoke all on function public.registrar_acesso_remoto_cadastro() from public, anon, authenticated;

create trigger zz_registrar_acesso_remoto_cadastro
after insert on public.perfis
for each row execute function public.registrar_acesso_remoto_cadastro();

-- ---------------------------------------------------------------------------
-- Assistente de IA do analista

create table public.assistente_ia_chamado (
  id uuid primary key default gen_random_uuid(),
  empresa_id uuid not null references public.empresas(id) on delete cascade,
  chamado_id uuid not null references public.chamados(id) on delete cascade,
  autor_id uuid not null references public.perfis(id) on delete restrict,
  pergunta text not null,
  resposta text not null,
  hipotese text,
  passos text[] not null,
  verificacao text,
  encaminhar_especialista boolean not null default false,
  especialidade_recomendada text,
  confianca numeric(4,3) not null,
  modelo_ia text not null,
  tokens_entrada integer not null default 0,
  tokens_saida integer not null default 0,
  criado_em timestamptz not null default now(),
  constraint assistente_ia_pergunta_check check (length(btrim(pergunta)) between 3 and 2000),
  constraint assistente_ia_resposta_check check (length(btrim(resposta)) between 10 and 3000),
  constraint assistente_ia_hipotese_check check (hipotese is null or length(btrim(hipotese)) between 3 and 700),
  constraint assistente_ia_verificacao_check check (verificacao is null or length(btrim(verificacao)) between 3 and 700),
  constraint assistente_ia_passos_check check (cardinality(passos) between 1 and 8),
  constraint assistente_ia_confianca_check check (confianca between 0 and 1),
  constraint assistente_ia_modelo_check check (length(btrim(modelo_ia)) between 2 and 100),
  constraint assistente_ia_tokens_check check (tokens_entrada >= 0 and tokens_saida >= 0),
  constraint assistente_ia_especialidade_check check (
    especialidade_recomendada is null or length(btrim(especialidade_recomendada)) between 2 and 120
  )
);
create index assistente_ia_chamado_data_idx on public.assistente_ia_chamado(chamado_id, criado_em);
create index assistente_ia_autor_data_idx on public.assistente_ia_chamado(autor_id, criado_em desc);
alter table public.assistente_ia_chamado enable row level security;
revoke all on public.assistente_ia_chamado from anon, authenticated;
grant select on public.assistente_ia_chamado to authenticated;
create policy assistente_ia_leitura_tecnica on public.assistente_ia_chamado
for select to authenticated using (public.pode_acessar_chamado(chamado_id, false));

-- Contexto completo para o assistente, incluindo todas as orientações já
-- dadas no chamado (para a IA propor algo diferente) e a conversa anterior.
create function public.preparar_contexto_assistente_ia(chamado_alvo_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare
  perfil_atual public.perfis;
  chamado_atual public.chamados;
  recentes bigint;
  no_dia bigint;
begin
  perform public.exigir_acesso_sistema();
  if not public.pode_acessar_chamado(chamado_alvo_id, false) then
    raise exception 'Acesso técnico ao chamado obrigatório' using errcode = '42501';
  end if;
  select * into chamado_atual from public.chamados c where c.id = chamado_alvo_id;
  if chamado_atual.estado = 'encerrado' then
    raise exception 'Chamado encerrado não aceita novas consultas ao assistente' using errcode = '22023';
  end if;
  select * into perfil_atual from public.perfis where id = (select auth.uid());
  select count(*) into recentes from public.assistente_ia_chamado
   where autor_id = perfil_atual.id and criado_em >= now() - interval '1 minute';
  if recentes >= 4 then
    raise exception 'Aguarde alguns segundos antes de consultar o assistente novamente' using errcode = '54000';
  end if;
  select count(*) into no_dia from public.assistente_ia_chamado
   where autor_id = perfil_atual.id and criado_em >= now() - interval '24 hours';
  if no_dia >= 80 then
    raise exception 'Limite diário de consultas ao assistente atingido' using errcode = '54000';
  end if;

  return jsonb_build_object(
    'chamado', jsonb_build_object(
      'titulo', chamado_atual.titulo,
      'descricao', chamado_atual.descricao,
      'categoria', chamado_atual.categoria,
      'area', (select a.nome from public.areas_suporte a where a.codigo = chamado_atual.categoria),
      'estado', chamado_atual.estado,
      'palavras_chave', public.obter_palavras_chave_chamado(chamado_atual.id),
      'relato_original_triagem', (select t.relato from public.triagens_ia t where t.chamado_id = chamado_atual.id limit 1)
    ),
    'mensagens_publicas', coalesce((
      select jsonb_agg(jsonb_build_object('autor_papel', p.papel, 'conteudo', m.conteudo) order by m.criado_em, m.id)
      from public.mensagens_chamado m join public.perfis p on p.id = m.autor_id
      where m.chamado_id = chamado_atual.id), '[]'::jsonb),
    'complementos', coalesce((
      select jsonb_agg(cp.conteudo order by cp.criado_em, cp.id)
      from public.complementos_chamado cp where cp.chamado_id = chamado_atual.id), '[]'::jsonb),
    'notas_internas', coalesce((
      select jsonb_agg(n.conteudo order by n.criado_em, n.id)
      from public.notas_internas_chamado n where n.chamado_id = chamado_atual.id), '[]'::jsonb),
    'solucoes_humanas', coalesce((
      select jsonb_agg(jsonb_build_object('conteudo', s.conteudo, 'estado', s.estado, 'justificativa_recusa', s.justificativa_recusa) order by s.proposta_em, s.id)
      from public.solucoes_chamado s where s.chamado_id = chamado_atual.id), '[]'::jsonb),
    'orientacoes_anteriores', coalesce((
      select jsonb_agg(item)
      from (
        select unnest(t.solucoes) as item from public.triagens_ia t where t.chamado_id = chamado_atual.id
        union all
        select unnest(s.sugestoes) from public.sugestoes_ia_chamado s where s.chamado_id = chamado_atual.id
        union all
        select unnest(a.procedimentos || a.solucoes) from public.analises_ia_chamado a where a.chamado_id = chamado_atual.id
        union all
        select unnest(ai.passos) from public.assistente_ia_chamado ai where ai.chamado_id = chamado_atual.id
      ) todas), '[]'::jsonb),
    'conversa_anterior', coalesce((
      select jsonb_agg(jsonb_build_object('tecnico', ultimas.pergunta, 'assistente', ultimas.resposta, 'hipotese', ultimas.hipotese) order by ultimas.criado_em)
      from (
        select ai.pergunta, ai.resposta, ai.hipotese, ai.criado_em
        from public.assistente_ia_chamado ai
        where ai.chamado_id = chamado_atual.id
        order by ai.criado_em desc
        limit 6
      ) ultimas), '[]'::jsonb)
  );
end;
$$;
revoke all on function public.preparar_contexto_assistente_ia(uuid) from public, anon;
grant execute on function public.preparar_contexto_assistente_ia(uuid) to authenticated;

create function public.registrar_resposta_assistente_ia(
  chamado_alvo_id uuid, solicitante_id uuid, nova_pergunta text, nova_resposta text,
  nova_hipotese text, novos_passos text[], nova_verificacao text, deve_encaminhar boolean,
  nova_especialidade text, nova_confianca numeric, modelo_utilizado text,
  quantidade_tokens_entrada integer, quantidade_tokens_saida integer
) returns uuid language plpgsql security definer set search_path = '' as $$
declare
  chamado_atual public.chamados;
  solicitante public.perfis;
  novo_id uuid;
begin
  select * into chamado_atual from public.chamados where id = chamado_alvo_id for update;
  select * into solicitante from public.perfis where id = solicitante_id;
  if chamado_atual.id is null or solicitante.id is null or solicitante.estado <> 'ativo'
    or solicitante.empresa_id <> chamado_atual.empresa_id or chamado_atual.estado = 'encerrado'
    or not (solicitante.papel = 'super_admin' or (solicitante.papel = 'tecnico' and exists (
      select 1 from public.tecnicos_areas ta
      where ta.tecnico_id = solicitante.id and ta.area_codigo = chamado_atual.categoria
    ))) then
    raise exception 'Chamado indisponível para o assistente de IA' using errcode = '42501';
  end if;
  insert into public.assistente_ia_chamado (
    empresa_id, chamado_id, autor_id, pergunta, resposta, hipotese, passos, verificacao,
    encaminhar_especialista, especialidade_recomendada, confianca, modelo_ia, tokens_entrada, tokens_saida
  ) values (
    chamado_atual.empresa_id, chamado_atual.id, solicitante.id, btrim(nova_pergunta), btrim(nova_resposta),
    nullif(btrim(coalesce(nova_hipotese, '')), ''), novos_passos, nullif(btrim(coalesce(nova_verificacao, '')), ''),
    coalesce(deve_encaminhar, false), nullif(btrim(coalesce(nova_especialidade, '')), ''),
    nova_confianca, btrim(modelo_utilizado), coalesce(quantidade_tokens_entrada, 0), coalesce(quantidade_tokens_saida, 0)
  ) returning id into novo_id;
  return novo_id;
end;
$$;
revoke all on function public.registrar_resposta_assistente_ia(uuid, uuid, text, text, text, text[], text, boolean, text, numeric, text, integer, integer) from public, anon, authenticated;
grant execute on function public.registrar_resposta_assistente_ia(uuid, uuid, text, text, text, text[], text, boolean, text, numeric, text, integer, integer) to service_role;

-- ---------------------------------------------------------------------------
-- Detalhe do chamado: acrescenta a conversa com o assistente e o acesso remoto
-- do requerente somente para quem pode tratar o chamado.

alter function public.obter_detalhes_chamado_sem_onboarding(uuid) rename to obter_detalhes_chamado_antes_assistente_ia;
revoke all on function public.obter_detalhes_chamado_antes_assistente_ia(uuid) from public, anon, authenticated;

create function public.obter_detalhes_chamado_sem_onboarding(chamado_alvo_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare
  resultado jsonb;
  conversa jsonb := '[]'::jsonb;
  acesso jsonb := null;
begin
  resultado := public.obter_detalhes_chamado_antes_assistente_ia(chamado_alvo_id);
  if coalesce((resultado->>'pode_tratar')::boolean, false) then
    select coalesce(jsonb_agg(jsonb_build_object(
      'id', ai.id, 'pergunta', ai.pergunta, 'resposta', ai.resposta, 'hipotese', ai.hipotese,
      'passos', ai.passos, 'verificacao', ai.verificacao,
      'encaminhar_especialista', ai.encaminhar_especialista,
      'especialidade_recomendada', ai.especialidade_recomendada,
      'confianca', ai.confianca, 'modelo_ia', ai.modelo_ia, 'criado_em', ai.criado_em,
      'autor_nome', p.nome_completo
    ) order by ai.criado_em, ai.id), '[]'::jsonb)
    into conversa
    from public.assistente_ia_chamado ai join public.perfis p on p.id = ai.autor_id
    where ai.chamado_id = chamado_alvo_id;

    select jsonb_build_object('plataforma', ar.plataforma, 'codigo', ar.codigo, 'atualizado_em', ar.atualizado_em)
    into acesso
    from public.chamados c join public.perfis_acesso_remoto ar on ar.perfil_id = c.requerente_id
    where c.id = chamado_alvo_id;
  end if;
  return resultado || jsonb_build_object(
    'assistente_ia', conversa,
    'acesso_remoto_requerente', acesso
  );
end;
$$;
revoke all on function public.obter_detalhes_chamado_sem_onboarding(uuid) from public, anon, authenticated;

commit;
