begin;

-- Metadados da classificação inicial. São opcionais para preservar triagens
-- históricas e permanecem no mesmo registro da triagem, sem duplicar o fluxo.
alter table public.triagens_ia
  add column if not exists area_tecnica text,
  add column if not exists complexidade text,
  add column if not exists prioridade_sugerida text,
  add column if not exists confianca numeric(4,3),
  add column if not exists causas jsonb,
  add column if not exists evidencias jsonb,
  add column if not exists informacoes_pendentes text[] not null default '{}',
  add column if not exists encaminhar_especialista boolean,
  add column if not exists especialidade_recomendada text;

alter table public.triagens_ia
  add constraint triagens_ia_complexidade_check
    check (complexidade is null or complexidade in ('baixa', 'media', 'alta', 'critica')),
  add constraint triagens_ia_prioridade_check
    check (prioridade_sugerida is null or prioridade_sugerida in ('baixa', 'normal', 'alta', 'critica')),
  add constraint triagens_ia_confianca_check
    check (confianca is null or confianca between 0 and 1),
  add constraint triagens_ia_area_tecnica_check
    check (area_tecnica is null or length(btrim(area_tecnica)) between 2 and 80),
  add constraint triagens_ia_especialidade_check
    check (especialidade_recomendada is null or length(btrim(especialidade_recomendada)) between 2 and 120);

create table public.analises_ia_chamado (
  id uuid primary key default gen_random_uuid(),
  empresa_id uuid not null references public.empresas(id) on delete cascade,
  chamado_id uuid not null references public.chamados(id) on delete cascade,
  solicitado_por uuid not null references public.perfis(id) on delete restrict,
  resumo_tecnico text not null,
  causas jsonb not null default '[]'::jsonb,
  evidencias text[] not null default '{}',
  procedimentos text[] not null default '{}',
  solucoes text[] not null default '{}',
  encaminhar_especialista boolean not null default false,
  especialidade_recomendada text,
  confianca numeric(4,3) not null,
  modelo_ia text not null,
  tokens_entrada integer not null default 0,
  tokens_saida integer not null default 0,
  criado_em timestamptz not null default now(),
  constraint analises_ia_resumo_check check (length(btrim(resumo_tecnico)) between 10 and 3000),
  constraint analises_ia_listas_check check (
    cardinality(evidencias) <= 8 and cardinality(procedimentos) between 1 and 8
    and cardinality(solucoes) between 1 and 8
  ),
  constraint analises_ia_confianca_check check (confianca between 0 and 1),
  constraint analises_ia_modelo_check check (length(btrim(modelo_ia)) between 2 and 100),
  constraint analises_ia_tokens_check check (tokens_entrada >= 0 and tokens_saida >= 0),
  constraint analises_ia_especialidade_check check (
    especialidade_recomendada is null or length(btrim(especialidade_recomendada)) between 2 and 120
  )
);
create index analises_ia_chamado_data_idx on public.analises_ia_chamado(chamado_id, criado_em desc);
create index analises_ia_solicitante_data_idx on public.analises_ia_chamado(solicitado_por, criado_em desc);
alter table public.analises_ia_chamado enable row level security;
revoke all on public.analises_ia_chamado from anon, authenticated;
grant select on public.analises_ia_chamado to authenticated;
create policy analises_ia_leitura_tecnica on public.analises_ia_chamado
for select to authenticated using (public.pode_acessar_chamado(chamado_id, false));

create function public.registrar_classificacao_triagem_ia(
  triagem_alvo_id uuid,
  nova_area_tecnica text,
  nova_complexidade text,
  nova_prioridade text,
  nova_confianca numeric,
  novas_causas jsonb,
  novas_evidencias jsonb,
  novas_informacoes_pendentes text[],
  deve_encaminhar boolean,
  nova_especialidade text
) returns void language plpgsql security definer set search_path = '' as $$
begin
  if not exists (select 1 from public.triagens_ia where id = triagem_alvo_id) then
    raise exception 'Triagem indisponível' using errcode = '22023';
  end if;
  if nova_area_tecnica is null or length(btrim(nova_area_tecnica)) not between 2 and 80
    or nova_complexidade not in ('baixa', 'media', 'alta', 'critica')
    or nova_prioridade not in ('baixa', 'normal', 'alta', 'critica')
    or nova_confianca is null or nova_confianca < 0 or nova_confianca > 1
    or jsonb_typeof(coalesce(novas_causas, '[]'::jsonb)) <> 'array'
    or jsonb_typeof(coalesce(novas_evidencias, '[]'::jsonb)) <> 'array'
    or deve_encaminhar is null
    or (nova_especialidade is not null and length(btrim(nova_especialidade)) not between 2 and 120) then
    raise exception 'Classificação da IA inválida' using errcode = '22023';
  end if;
  update public.triagens_ia set
    area_tecnica = btrim(nova_area_tecnica), complexidade = nova_complexidade,
    prioridade_sugerida = nova_prioridade, confianca = nova_confianca,
    causas = novas_causas, evidencias = novas_evidencias,
    informacoes_pendentes = coalesce(novas_informacoes_pendentes, '{}'::text[]),
    encaminhar_especialista = deve_encaminhar,
    especialidade_recomendada = nullif(btrim(coalesce(nova_especialidade, '')), '')
  where id = triagem_alvo_id;
end;
$$;
revoke all on function public.registrar_classificacao_triagem_ia(uuid, text, text, text, numeric, jsonb, jsonb, text[], boolean, text) from public, anon, authenticated;
grant execute on function public.registrar_classificacao_triagem_ia(uuid, text, text, text, numeric, jsonb, jsonb, text[], boolean, text) to service_role;

create function public.preparar_contexto_analise_ia(chamado_alvo_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare
  perfil_atual public.perfis;
  solicitacoes_recentes bigint;
  solicitacoes_dia bigint;
  contexto jsonb;
begin
  perform public.exigir_acesso_sistema();
  if not public.pode_acessar_chamado(chamado_alvo_id, false) then
    raise exception 'Acesso técnico ao chamado obrigatório' using errcode = '42501';
  end if;
  select * into perfil_atual from public.perfis where id = (select auth.uid());
  select count(*) into solicitacoes_recentes from public.analises_ia_chamado
   where solicitado_por = perfil_atual.id and criado_em >= now() - interval '1 minute';
  if solicitacoes_recentes >= 2 then raise exception 'Aguarde antes de solicitar nova análise' using errcode = '54000'; end if;
  select count(*) into solicitacoes_dia from public.analises_ia_chamado
   where solicitado_por = perfil_atual.id and criado_em >= now() - interval '24 hours';
  if solicitacoes_dia >= 12 then raise exception 'Limite diário de análises atingido' using errcode = '54000'; end if;
  -- Não reutiliza a RPC de sugestões: ela possui uma cota própria e não deve
  -- consumir nem bloquear a cota independente de análises técnicas.
  select jsonb_build_object(
    'chamado', jsonb_build_object(
      'id', c.id, 'titulo', c.titulo, 'descricao', c.descricao,
      'categoria', c.categoria, 'estado', c.estado,
      'palavras_chave', public.obter_palavras_chave_chamado(c.id),
      'relato_original_triagem', (select t.relato from public.triagens_ia t where t.chamado_id = c.id limit 1),
      'resumo_triagem', (select t.resumo from public.triagens_ia t where t.chamado_id = c.id limit 1)
    ),
    'mensagens_publicas', coalesce((select jsonb_agg(jsonb_build_object('autor_papel',p.papel,'conteudo',m.conteudo,'criado_em',m.criado_em) order by m.criado_em,m.id) from public.mensagens_chamado m join public.perfis p on p.id=m.autor_id where m.chamado_id=c.id),'[]'::jsonb),
    'complementos', coalesce((select jsonb_agg(jsonb_build_object('conteudo',cp.conteudo,'criado_em',cp.criado_em) order by cp.criado_em,cp.id) from public.complementos_chamado cp where cp.chamado_id=c.id),'[]'::jsonb),
    'notas_internas', coalesce((select jsonb_agg(jsonb_build_object('conteudo',n.conteudo,'criado_em',n.criado_em) order by n.criado_em,n.id) from public.notas_internas_chamado n where n.chamado_id=c.id),'[]'::jsonb),
    'solucoes_humanas', coalesce((select jsonb_agg(jsonb_build_object('conteudo',s.conteudo,'estado',s.estado,'justificativa_recusa',s.justificativa_recusa) order by s.proposta_em,s.id) from public.solucoes_chamado s where s.chamado_id=c.id),'[]'::jsonb),
    'sugestoes_existentes', coalesce((select jsonb_agg(sugestao) from public.sugestoes_ia_chamado s cross join lateral unnest(s.sugestoes) sugestao where s.chamado_id=c.id),'[]'::jsonb)
  ) into contexto from public.chamados c where c.id = chamado_alvo_id;
  return contexto || jsonb_build_object('classificacao_inicial', coalesce((
    select jsonb_build_object('area_tecnica', t.area_tecnica, 'complexidade', t.complexidade,
      'prioridade_sugerida', t.prioridade_sugerida, 'confianca', t.confianca,
      'causas', t.causas, 'evidencias', t.evidencias,
      'informacoes_pendentes', t.informacoes_pendentes,
      'encaminhar_especialista', t.encaminhar_especialista,
      'especialidade_recomendada', t.especialidade_recomendada)
    from public.triagens_ia t where t.chamado_id = chamado_alvo_id limit 1
  ), '{}'::jsonb));
end;
$$;
revoke all on function public.preparar_contexto_analise_ia(uuid) from public, anon;
grant execute on function public.preparar_contexto_analise_ia(uuid) to authenticated;

create function public.registrar_analise_ia_chamado(
  chamado_alvo_id uuid, solicitante_id uuid, novo_resumo text, novas_causas jsonb,
  novas_evidencias text[], novos_procedimentos text[], novas_solucoes text[],
  deve_encaminhar boolean, nova_especialidade text, nova_confianca numeric,
  modelo_utilizado text, quantidade_tokens_entrada integer, quantidade_tokens_saida integer
) returns uuid language plpgsql security definer set search_path = '' as $$
declare chamado_atual public.chamados; solicitante public.perfis; analise_id uuid;
begin
  select * into chamado_atual from public.chamados where id = chamado_alvo_id for update;
  select * into solicitante from public.perfis where id = solicitante_id;
  if chamado_atual.id is null or solicitante.id is null or solicitante.estado <> 'ativo'
    or solicitante.empresa_id <> chamado_atual.empresa_id or chamado_atual.estado = 'encerrado'
    or not (solicitante.papel = 'super_admin' or (solicitante.papel = 'tecnico' and exists (
      select 1 from public.tecnicos_areas ta where ta.tecnico_id = solicitante.id and ta.area_codigo = chamado_atual.categoria
    ))) then raise exception 'Chamado indisponível para análise da IA' using errcode = '42501'; end if;
  if length(btrim(coalesce(novo_resumo, ''))) not between 10 and 3000
    or jsonb_typeof(coalesce(novas_causas, '[]'::jsonb)) <> 'array'
    or cardinality(coalesce(novas_evidencias, '{}'::text[])) > 8
    or cardinality(coalesce(novos_procedimentos, '{}'::text[])) not between 1 and 8
    or cardinality(coalesce(novas_solucoes, '{}'::text[])) not between 1 and 8
    or nova_confianca is null or nova_confianca < 0 or nova_confianca > 1
    or length(btrim(coalesce(modelo_utilizado, ''))) not between 2 and 100
    or coalesce(quantidade_tokens_entrada, -1) < 0 or coalesce(quantidade_tokens_saida, -1) < 0 then
    raise exception 'Análise da IA inválida' using errcode = '22023'; end if;
  insert into public.analises_ia_chamado(empresa_id,chamado_id,solicitado_por,resumo_tecnico,causas,evidencias,procedimentos,solucoes,encaminhar_especialista,especialidade_recomendada,confianca,modelo_ia,tokens_entrada,tokens_saida)
  values (chamado_atual.empresa_id,chamado_atual.id,solicitante.id,btrim(novo_resumo),novas_causas,coalesce(novas_evidencias,'{}'),novos_procedimentos,novas_solucoes,deve_encaminhar,nullif(btrim(coalesce(nova_especialidade,'')),''),nova_confianca,btrim(modelo_utilizado),quantidade_tokens_entrada,quantidade_tokens_saida)
  returning id into analise_id;
  return analise_id;
end;
$$;
revoke all on function public.registrar_analise_ia_chamado(uuid,uuid,text,jsonb,text[],text[],text[],boolean,text,numeric,text,integer,integer) from public, anon, authenticated;
grant execute on function public.registrar_analise_ia_chamado(uuid,uuid,text,jsonb,text[],text[],text[],boolean,text,numeric,text,integer,integer) to service_role;

alter function public.obter_detalhes_chamado_sem_onboarding(uuid) rename to obter_detalhes_chamado_antes_ia_gratuita;
revoke all on function public.obter_detalhes_chamado_antes_ia_gratuita(uuid) from public, anon, authenticated;
create function public.obter_detalhes_chamado_sem_onboarding(chamado_alvo_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare resultado jsonb; pode_tratar boolean; analises jsonb := '[]'::jsonb; classificacao jsonb := '{}'::jsonb;
begin
  resultado := public.obter_detalhes_chamado_antes_ia_gratuita(chamado_alvo_id);
  pode_tratar := coalesce((resultado->>'pode_tratar')::boolean, false);
  if pode_tratar then
    select coalesce(jsonb_agg(jsonb_build_object('id',a.id,'resumo_tecnico',a.resumo_tecnico,'causas',a.causas,'evidencias',a.evidencias,'procedimentos',a.procedimentos,'solucoes',a.solucoes,'encaminhar_especialista',a.encaminhar_especialista,'especialidade_recomendada',a.especialidade_recomendada,'confianca',a.confianca,'modelo_ia',a.modelo_ia,'criado_em',a.criado_em,'solicitado_por_nome',p.nome_completo) order by a.criado_em desc,a.id desc),'[]'::jsonb)
    into analises from public.analises_ia_chamado a join public.perfis p on p.id=a.solicitado_por where a.chamado_id=chamado_alvo_id;
    select coalesce(jsonb_build_object('area_tecnica',t.area_tecnica,'complexidade',t.complexidade,'prioridade_sugerida',t.prioridade_sugerida,'confianca',t.confianca,'causas',t.causas,'evidencias',t.evidencias,'informacoes_pendentes',t.informacoes_pendentes,'encaminhar_especialista',t.encaminhar_especialista,'especialidade_recomendada',t.especialidade_recomendada),'{}'::jsonb) into classificacao from public.triagens_ia t where t.chamado_id=chamado_alvo_id limit 1;
  end if;
  return resultado || jsonb_build_object('classificacao_ia', classificacao, 'analises_ia', analises);
end;
$$;
revoke all on function public.obter_detalhes_chamado_sem_onboarding(uuid) from public, anon, authenticated;

commit;
