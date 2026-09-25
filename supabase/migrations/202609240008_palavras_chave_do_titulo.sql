begin;

-- As palavras-chave passam a representar exatamente os termos relevantes do
-- título. Artigos, preposições e palavras genéricas do fluxo são ignorados.
create function public.extrair_palavras_chave_titulo(titulo_chamado text)
returns text[]
language sql immutable strict set search_path = '' as $$
  select coalesce(
    array_agg(escolhida.palavra order by escolhida.primeira_posicao),
    '{}'::text[]
  )
  from (
    select
      termo.palavra,
      min(termo.posicao) as primeira_posicao
    from (
      select
        btrim(fragmento.palavra, '-') as palavra,
        fragmento.posicao
      from regexp_split_to_table(
        lower(trim(titulo_chamado)),
        '[^a-z0-9áàâãéêíóôõúüç-]+'
      ) with ordinality as fragmento(palavra, posicao)
    ) termo
    where length(termo.palavra) >= 2
      and termo.palavra not in (
        'a', 'o', 'as', 'os',
        'de', 'da', 'do', 'das', 'dos',
        'em', 'na', 'no', 'nas', 'nos',
        'e', 'ou', 'um', 'uma', 'uns', 'umas',
        'ao', 'aos', 'com', 'sem', 'para', 'por',
        'que', 'não', 'nao', 'está', 'esta', 'estão', 'estao',
        'meu', 'minha', 'meus', 'minhas',
        'problema', 'chamado', 'falha', 'erro'
      )
    group by termo.palavra
    order by min(termo.posicao)
    limit 5
  ) escolhida;
$$;
revoke all on function public.extrair_palavras_chave_titulo(text)
  from public, anon, authenticated;

create function public.definir_palavras_chave_chamado()
returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  new.palavras_chave := public.extrair_palavras_chave_titulo(new.titulo);
  return new;
end;
$$;
revoke all on function public.definir_palavras_chave_chamado()
  from public, anon, authenticated;

create trigger ao_definir_palavras_chave_chamado
before insert or update of titulo on public.chamados
for each row execute function public.definir_palavras_chave_chamado();

-- Corrige os chamados que foram criados antes desta regra.
update public.chamados
set palavras_chave = public.extrair_palavras_chave_titulo(titulo);

commit;
