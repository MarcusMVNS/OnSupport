begin;

alter table public.perfis
  add column telefone text,
  add column receber_push boolean not null default true,
  add column receber_emails boolean not null default false;

alter table public.empresas
  add column descricao text not null default '';

grant update (nome_completo, telefone, receber_push, receber_emails)
on public.perfis to authenticated;

create policy perfil_atualizacao_propria on public.perfis
for update to authenticated
using (id = (select auth.uid()) and estado = 'ativo')
with check (id = (select auth.uid()) and estado = 'ativo');

create function public.obter_resumo_empresa()
returns table (
  id uuid,
  nome text,
  descricao text,
  email_corporativo text,
  codigo text,
  criado_em timestamptz,
  total_usuarios bigint,
  chamados_ativos bigint
) language plpgsql stable security definer set search_path = '' as $$
declare
  perfil_atual public.perfis;
begin
  select * into perfil_atual from public.perfis
  where perfis.id = (select auth.uid());
  if perfil_atual.id is null
    or perfil_atual.estado <> 'ativo'
    or perfil_atual.papel <> 'super_admin' then
    raise exception 'Acesso de super-admin obrigatório' using errcode = '42501';
  end if;

  return query
  select e.id, e.nome, e.descricao, e.email_corporativo, e.codigo,
    e.criado_em,
    (select count(*) from public.perfis p where p.empresa_id = e.id),
    (select count(*) from public.chamados c
      where c.empresa_id = e.id and c.estado <> 'resolvido')
  from public.empresas e
  where e.id = perfil_atual.empresa_id;
end;
$$;
revoke all on function public.obter_resumo_empresa() from public, anon;
grant execute on function public.obter_resumo_empresa() to authenticated;

create function public.atualizar_empresa(
  novo_nome text,
  nova_descricao text,
  novo_email_corporativo text
) returns void language plpgsql security definer set search_path = '' as $$
declare
  perfil_atual public.perfis;
begin
  select * into perfil_atual from public.perfis
  where perfis.id = (select auth.uid()) for update;
  if perfil_atual.id is null
    or perfil_atual.estado <> 'ativo'
    or perfil_atual.papel <> 'super_admin' then
    raise exception 'Acesso de super-admin obrigatório' using errcode = '42501';
  end if;
  if length(trim(novo_nome)) not between 2 and 120
    or position('@' in novo_email_corporativo) <= 1
    or length(nova_descricao) > 500 then
    raise exception 'Dados da empresa inválidos' using errcode = '22023';
  end if;
  update public.empresas
  set nome = trim(novo_nome),
      descricao = trim(nova_descricao),
      email_corporativo = lower(trim(novo_email_corporativo))
  where empresas.id = perfil_atual.empresa_id;
end;
$$;
revoke all on function public.atualizar_empresa(text, text, text) from public, anon;
grant execute on function public.atualizar_empresa(text, text, text) to authenticated;

commit;
