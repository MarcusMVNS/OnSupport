begin;

alter table public.perfis add column email text;
update public.perfis p
set email = u.email
from auth.users u
where u.id = p.id;

create or replace function public.processar_novo_usuario() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  empresa_encontrada_id uuid;
  papel_membro text := 'requerente';
  estado_membro text := 'pendente';
  metadados jsonb := new.raw_user_meta_data;
begin
  if metadados->>'tipo_cadastro' = 'empresa' then
    if coalesce(trim(metadados->>'email_corporativo'), '') = '' then
      raise exception 'O e-mail corporativo é obrigatório';
    end if;
    insert into public.empresas(nome, email_corporativo)
    values (trim(metadados->>'nome_empresa'), trim(metadados->>'email_corporativo'))
    returning id into empresa_encontrada_id;
    papel_membro := 'super_admin';
    estado_membro := 'ativo';
  elsif metadados->>'tipo_cadastro' = 'membro' then
    select id into empresa_encontrada_id from public.empresas
    where codigo = upper(trim(metadados->>'codigo_empresa'));
    if empresa_encontrada_id is null then
      raise exception 'Código da empresa inválido';
    end if;
    if metadados->>'papel_solicitado' = 'tecnico' then
      papel_membro := 'tecnico';
    end if;
  else
    raise exception 'O tipo de cadastro é obrigatório';
  end if;
  insert into public.perfis(
    id, empresa_id, nome_completo, email, papel, estado
  ) values (
    new.id, empresa_encontrada_id, trim(metadados->>'nome_completo'),
    new.email, papel_membro, estado_membro
  );
  return new;
end;
$$;
revoke all on function public.processar_novo_usuario() from public, anon, authenticated;

create or replace function public.revisar_membro(
  membro_id uuid,
  novo_estado text,
  novo_papel text default 'requerente'
) returns void language plpgsql security definer set search_path = '' as $$
declare
  solicitante public.perfis;
  alvo public.perfis;
  outros_super_admins bigint;
begin
  select * into solicitante from public.perfis
  where id = (select auth.uid()) for update;

  if solicitante.id is null
    or solicitante.estado <> 'ativo'
    or solicitante.papel <> 'super_admin' then
    raise exception 'Acesso de super-admin obrigatório' using errcode = '42501';
  end if;

  if novo_estado not in ('ativo', 'bloqueado', 'rejeitado')
    or novo_estado is null
    or novo_papel not in ('requerente', 'tecnico', 'super_admin')
    or novo_papel is null then
    raise exception 'Valores de membro inválidos' using errcode = '22023';
  end if;

  select * into alvo from public.perfis
  where id = membro_id and empresa_id = solicitante.empresa_id
  for update;
  if alvo.id is null then
    raise exception 'Membro indisponível' using errcode = '42501';
  end if;

  if alvo.papel = 'super_admin'
    and alvo.estado = 'ativo'
    and (novo_papel <> 'super_admin' or novo_estado <> 'ativo') then
    select count(*) into outros_super_admins
    from public.perfis
    where empresa_id = solicitante.empresa_id
      and papel = 'super_admin'
      and estado = 'ativo'
      and id <> alvo.id;
    if outros_super_admins = 0 then
      raise exception 'A empresa precisa manter ao menos um super-admin ativo'
        using errcode = '23514';
    end if;
  end if;

  update public.perfis
  set estado = novo_estado, papel = novo_papel
  where id = alvo.id;
end;
$$;
revoke all on function public.revisar_membro(uuid, text, text) from public, anon;
grant execute on function public.revisar_membro(uuid, text, text) to authenticated;

commit;
