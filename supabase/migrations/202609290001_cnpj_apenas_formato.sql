begin;

-- Regra temporária para testes: mantém obrigatoriedade, máscara, normalização e
-- unicidade, mas não calcula os dígitos verificadores do CNPJ.
create or replace function public.cnpj_valido(valor text)
returns boolean
language sql immutable set search_path = '' as $$
  select coalesce(valor ~ '^[0-9]{14}$', false);
$$;
revoke all on function public.cnpj_valido(text)
  from public, anon, authenticated;

commit;
