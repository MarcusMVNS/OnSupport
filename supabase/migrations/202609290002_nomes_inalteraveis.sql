begin;

-- O nome da empresa representa sua identidade no sistema. A comparação
-- normalizada evita cadastros equivalentes apenas por diferença de caixa ou
-- espaços nas extremidades, sem exigir uma extensão adicional do PostgreSQL.
do $$
begin
  if exists (
    select 1
    from public.empresas
    group by lower(btrim(nome))
    having count(*) > 1
  ) then
    raise exception
      'Existem empresas com nomes duplicados. Corrija os registros antes de aplicar esta migração.'
      using errcode = '23505';
  end if;
end;
$$;

create unique index empresas_nome_normalizado_key
  on public.empresas (lower(btrim(nome)));

create function public.bloquear_alteracao_nome_perfil()
returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if btrim(new.nome_completo) is distinct from btrim(old.nome_completo) then
    raise exception 'O nome de usuário não pode ser alterado'
      using errcode = '22023';
  end if;
  return new;
end;
$$;
revoke all on function public.bloquear_alteracao_nome_perfil()
  from public, anon, authenticated;

-- O prefixo zz faz a proteção rodar depois do trigger de normalização já
-- existente. Assim, atualizações antigas com espaços externos são aceitas
-- somente quando preservam o mesmo nome efetivo.
create trigger zz_bloquear_alteracao_nome_perfil
before update of nome_completo on public.perfis
for each row execute function public.bloquear_alteracao_nome_perfil();

create function public.bloquear_alteracao_nome_empresa()
returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if btrim(new.nome) is distinct from btrim(old.nome) then
    raise exception 'O nome da empresa não pode ser alterado'
      using errcode = '22023';
  end if;
  return new;
end;
$$;
revoke all on function public.bloquear_alteracao_nome_empresa()
  from public, anon, authenticated;

create trigger zz_bloquear_alteracao_nome_empresa
before update of nome on public.empresas
for each row execute function public.bloquear_alteracao_nome_empresa();

commit;
