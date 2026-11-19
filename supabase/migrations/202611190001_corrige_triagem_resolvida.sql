begin;

-- A migração 202609290003_ciclo_vida_chamados trocou todo literal
-- 'resolvido' por 'encerrado' no corpo desta função. A troca era correta para
-- o estado do chamado, mas também atingiu o resultado da triagem
-- (triagens_ia.resultado), que continua aceitando apenas 'aguardando',
-- 'resolvido', 'escalado', 'fora_escopo' e 'erro'. Com isso, "Deu certo"
-- violava triagens_ia_resultado_check e a finalização inteira era desfeita.
--
-- Esta versão mantém a assinatura, as permissões e todas as regras: o chamado
-- nasce 'encerrado' (resolvido pela IA) ou 'novo'; a triagem fica 'resolvido'
-- ou 'escalado'.
create or replace function public.finalizar_triagem_sem_onboarding(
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
    case when problema_resolvido then 'encerrado' else 'novo' end,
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

revoke all on function public.finalizar_triagem_sem_onboarding(uuid, boolean)
  from public, anon, authenticated;

commit;
