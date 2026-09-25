begin;

-- A triagem existe antes do chamado. Ela registra o relato, a resposta da IA
-- e o resultado informado pelo usuário, inclusive quando o problema é
-- resolvido antes de chegar à fila de atendimento.
create table public.triagens_ia (
  id uuid primary key default gen_random_uuid(),
  empresa_id uuid not null references public.empresas(id) on delete cascade,
  requerente_id uuid not null,
  relato text not null,
  categoria text,
  titulo_sugerido text,
  palavras_chave text[] not null default '{}',
  resumo text,
  solucoes text[] not null default '{}',
  resultado text not null default 'aguardando',
  chamado_id uuid unique references public.chamados(id) on delete set null,
  modelo_ia text,
  tokens_entrada integer,
  tokens_saida integer,
  criado_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now(),
  processado_em timestamptz,

  constraint triagens_ia_requerente_empresa_fkey
    foreign key (requerente_id, empresa_id)
    references public.perfis(id, empresa_id) on delete cascade,
  constraint triagens_ia_relato_check
    check (length(trim(relato)) between 3 and 4000),
  constraint triagens_ia_categoria_check
    check (
      categoria is null or categoria in (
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
    ),
  constraint triagens_ia_titulo_check
    check (
      titulo_sugerido is null
      or length(trim(titulo_sugerido)) between 3 and 200
    ),
  constraint triagens_ia_palavras_chave_check
    check (cardinality(palavras_chave) between 0 and 5),
  constraint triagens_ia_resumo_check
    check (resumo is null or length(trim(resumo)) between 3 and 2000),
  constraint triagens_ia_solucoes_check
    check (cardinality(solucoes) between 0 and 2),
  constraint triagens_ia_resultado_check
    check (
      resultado in (
        'aguardando',
        'resolvido',
        'escalado',
        'fora_escopo',
        'erro'
      )
    ),
  constraint triagens_ia_tokens_entrada_check
    check (tokens_entrada is null or tokens_entrada >= 0),
  constraint triagens_ia_tokens_saida_check
    check (tokens_saida is null or tokens_saida >= 0),
  constraint triagens_ia_chamado_resultado_check
    check (
      (resultado in ('resolvido', 'escalado') and chamado_id is not null)
      or (resultado not in ('resolvido', 'escalado') and chamado_id is null)
    )
);

create index triagens_ia_empresa_idx
  on public.triagens_ia(empresa_id, criado_em desc);
create index triagens_ia_requerente_idx
  on public.triagens_ia(requerente_id, criado_em desc);
create index triagens_ia_resultado_idx
  on public.triagens_ia(resultado, criado_em desc);

create function public.atualizar_data_triagem() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.atualizado_em := now();
  return new;
end;
$$;
revoke all on function public.atualizar_data_triagem() from public, anon, authenticated;

create trigger ao_atualizar_triagem
before update on public.triagens_ia
for each row execute function public.atualizar_data_triagem();

alter table public.chamados
  add column origem text not null default 'manual',
  add column resolvido_por text,
  add column resolvido_em timestamptz,
  add constraint chamados_origem_check
    check (origem in ('manual', 'triagem_ia')),
  add constraint chamados_resolvido_por_check
    check (
      resolvido_por is null
      or resolvido_por in ('ia', 'tecnico', 'super_admin')
    ),
  add constraint chamados_resolucao_check
    check (
      (estado = 'resolvido' and resolvido_por is not null and resolvido_em is not null)
      or (estado <> 'resolvido' and resolvido_por is null and resolvido_em is null)
      or (origem = 'manual' and resolvido_por is null and resolvido_em is null)
    );

alter table public.triagens_ia enable row level security;

revoke all on public.triagens_ia from anon, authenticated;
grant select on public.triagens_ia to authenticated;

create policy triagem_leitura on public.triagens_ia
for select to authenticated
using (
  public.eh_membro_empresa(
    empresa_id,
    array['super_admin', 'tecnico']
  )
  or (
    requerente_id = (select auth.uid())
    and public.eh_membro_empresa(
      empresa_id,
      array['super_admin', 'tecnico', 'requerente']
    )
  )
);

commit;
