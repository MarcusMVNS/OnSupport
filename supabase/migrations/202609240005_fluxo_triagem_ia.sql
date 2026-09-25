begin;

create function public.iniciar_triagem(novo_relato text)
returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  perfil_atual public.perfis;
  nova_triagem_id uuid;
  triagens_recentes bigint;
  triagens_no_dia bigint;
begin
  select * into perfil_atual
  from public.perfis
  where id = (select auth.uid());

  if perfil_atual.id is null or perfil_atual.estado <> 'ativo' then
    raise exception 'Acesso de usuário ativo obrigatório'
      using errcode = '42501';
  end if;

  if novo_relato is null
    or length(trim(novo_relato)) not between 3 and 4000 then
    raise exception 'O relato deve ter entre 3 e 4000 caracteres'
      using errcode = '22023';
  end if;

  select count(*) into triagens_recentes
  from public.triagens_ia
  where requerente_id = perfil_atual.id
    and criado_em >= now() - interval '1 minute';

  if triagens_recentes >= 5 then
    raise exception 'Aguarde um momento antes de iniciar outra triagem'
      using errcode = '54000';
  end if;

  select count(*) into triagens_no_dia
  from public.triagens_ia
  where requerente_id = perfil_atual.id
    and criado_em >= now() - interval '24 hours';

  if triagens_no_dia >= 50 then
    raise exception 'Limite diário de triagens atingido'
      using errcode = '54000';
  end if;

  insert into public.triagens_ia(
    empresa_id,
    requerente_id,
    relato
  ) values (
    perfil_atual.empresa_id,
    perfil_atual.id,
    trim(novo_relato)
  )
  returning id into nova_triagem_id;

  return nova_triagem_id;
end;
$$;
revoke all on function public.iniciar_triagem(text) from public, anon;
grant execute on function public.iniciar_triagem(text) to authenticated;

-- Esta função é exclusiva da Edge Function. O aplicativo não recebe
-- permissão para gravar ou alterar diretamente a resposta produzida pela IA.
create function public.registrar_resultado_triagem_ia(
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
    raise exception 'Triagem indisponível'
      using errcode = '22023';
  end if;

  if dentro_escopo is null then
    raise exception 'A classificação de escopo é obrigatória'
      using errcode = '22023';
  end if;

  if modelo_utilizado is null or length(trim(modelo_utilizado)) < 2
    or quantidade_tokens_entrada is null or quantidade_tokens_entrada < 0
    or quantidade_tokens_saida is null or quantidade_tokens_saida < 0 then
    raise exception 'Metadados da IA inválidos'
      using errcode = '22023';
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
    or nova_categoria not in (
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
    or novo_titulo is null
    or length(trim(novo_titulo)) not between 3 and 200
    or novo_resumo is null
    or length(trim(novo_resumo)) not between 3 and 2000
    or novas_palavras_chave is null
    or cardinality(novas_palavras_chave) not between 1 and 5
    or novas_solucoes is null
    or cardinality(novas_solucoes) <> 2
    or exists (
      select 1
      from unnest(novas_palavras_chave) as item(palavra)
      where item.palavra is null
        or length(trim(item.palavra)) not between 2 and 50
    )
    or exists (
      select 1
      from unnest(novas_solucoes) as item(solucao)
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
revoke all on function public.registrar_resultado_triagem_ia(
  uuid, boolean, text, text, text[], text, text[], text, integer, integer
) from public, anon, authenticated;
grant execute on function public.registrar_resultado_triagem_ia(
  uuid, boolean, text, text, text[], text, text[], text, integer, integer
) to service_role;

create function public.finalizar_triagem(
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
  from public.perfis
  where id = (select auth.uid());

  if perfil_atual.id is null or perfil_atual.estado <> 'ativo' then
    raise exception 'Acesso de usuário ativo obrigatório'
      using errcode = '42501';
  end if;

  if problema_resolvido is null then
    raise exception 'Informe o resultado da tentativa'
      using errcode = '22023';
  end if;

  select * into triagem_atual
  from public.triagens_ia
  where id = triagem_alvo_id
    and empresa_id = perfil_atual.empresa_id
    and requerente_id = perfil_atual.id
  for update;

  if triagem_atual.id is null then
    raise exception 'Triagem indisponível'
      using errcode = '42501';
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
    resolvido_por,
    resolvido_em
  ) values (
    triagem_atual.empresa_id,
    triagem_atual.requerente_id,
    trim(triagem_atual.titulo_sugerido),
    trim(triagem_atual.resumo),
    case when problema_resolvido then 'resolvido' else 'em_analise' end,
    'triagem_ia',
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
revoke all on function public.finalizar_triagem(uuid, boolean) from public, anon;
grant execute on function public.finalizar_triagem(uuid, boolean) to authenticated;

commit;
