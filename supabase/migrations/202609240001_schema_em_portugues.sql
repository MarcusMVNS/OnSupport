begin;

drop trigger if exists on_auth_user_created on auth.users;

drop policy if exists message_create on public.ticket_messages;
drop policy if exists message_read on public.ticket_messages;
drop policy if exists ticket_update on public.tickets;
drop policy if exists ticket_create on public.tickets;
drop policy if exists ticket_read on public.tickets;
drop policy if exists profile_read on public.profiles;
drop policy if exists company_read on public.companies;

drop function if exists public.review_member(uuid, text, text);
drop function if exists public.is_company_member(uuid, text[]);
drop function if exists public.handle_new_user();

alter table public.companies rename to empresas;
alter table public.empresas rename column name to nome;
alter table public.empresas rename column corporate_email to email_corporativo;
alter table public.empresas rename column code to codigo;
alter table public.empresas rename column created_at to criado_em;
alter table public.empresas rename constraint companies_pkey to empresas_pkey;
alter table public.empresas rename constraint companies_name_check to empresas_nome_check;
alter table public.empresas rename constraint companies_code_key to empresas_codigo_key;

alter table public.profiles rename to perfis;
alter table public.perfis rename column company_id to empresa_id;
alter table public.perfis rename column full_name to nome_completo;
alter table public.perfis rename column role to papel;
alter table public.perfis rename column status to estado;
alter table public.perfis rename column created_at to criado_em;
alter table public.perfis drop constraint profiles_role_check;
alter table public.perfis drop constraint profiles_status_check;
update public.perfis set papel = case papel
  when 'admin' then 'super_admin'
  when 'technician' then 'tecnico'
  else 'requerente'
end;
update public.perfis set estado = case estado
  when 'active' then 'ativo'
  when 'blocked' then 'bloqueado'
  when 'rejected' then 'rejeitado'
  else 'pendente'
end;
alter table public.perfis add constraint perfis_papel_check
  check (papel in ('super_admin', 'tecnico', 'requerente'));
alter table public.perfis add constraint perfis_estado_check
  check (estado in ('pendente', 'ativo', 'bloqueado', 'rejeitado'));
alter table public.perfis alter column papel set default 'requerente';
alter table public.perfis alter column estado set default 'pendente';
alter table public.perfis rename constraint profiles_pkey to perfis_pkey;
alter table public.perfis rename constraint profiles_company_id_fkey to perfis_empresa_id_fkey;
alter table public.perfis rename constraint profiles_full_name_check to perfis_nome_completo_check;
alter table public.perfis rename constraint profiles_id_company_id_key to perfis_id_empresa_id_key;
alter index public.profiles_company_idx rename to perfis_empresa_idx;

alter table public.tickets rename to chamados;
alter table public.chamados rename column company_id to empresa_id;
alter table public.chamados rename column requester_id to requerente_id;
alter table public.chamados rename column title to titulo;
alter table public.chamados rename column description to descricao;
alter table public.chamados rename column status to estado;
alter table public.chamados rename column created_at to criado_em;
alter table public.chamados drop constraint tickets_status_check;
update public.chamados set estado = case estado
  when 'open' then 'aberto'
  when 'in_analysis' then 'em_analise'
  when 'in_progress' then 'em_andamento'
  else 'resolvido'
end;
alter table public.chamados add constraint chamados_estado_check
  check (estado in ('aberto', 'em_analise', 'em_andamento', 'resolvido'));
alter table public.chamados alter column estado set default 'aberto';
alter table public.chamados rename constraint tickets_pkey to chamados_pkey;
alter table public.chamados rename constraint tickets_company_id_fkey to chamados_empresa_id_fkey;
alter table public.chamados rename constraint tickets_requester_id_company_id_fkey to chamados_requerente_empresa_fkey;
alter table public.chamados rename constraint tickets_title_check to chamados_titulo_check;
alter table public.chamados rename constraint tickets_description_check to chamados_descricao_check;
alter index public.tickets_company_idx rename to chamados_empresa_idx;
alter index public.tickets_requester_idx rename to chamados_requerente_idx;

alter table public.ticket_messages rename to mensagens_chamado;
alter table public.mensagens_chamado rename column ticket_id to chamado_id;
alter table public.mensagens_chamado rename column author_id to autor_id;
alter table public.mensagens_chamado rename column body to conteudo;
alter table public.mensagens_chamado rename column created_at to criado_em;
alter table public.mensagens_chamado rename constraint ticket_messages_pkey to mensagens_chamado_pkey;
alter table public.mensagens_chamado rename constraint ticket_messages_ticket_id_fkey to mensagens_chamado_chamado_id_fkey;
alter table public.mensagens_chamado rename constraint ticket_messages_author_id_fkey to mensagens_chamado_autor_id_fkey;
alter table public.mensagens_chamado rename constraint ticket_messages_body_check to mensagens_chamado_conteudo_check;
alter index public.ticket_messages_ticket_idx rename to mensagens_chamado_chamado_idx;

create function public.processar_novo_usuario() returns trigger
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
  insert into public.perfis(id, empresa_id, nome_completo, papel, estado)
  values (new.id, empresa_encontrada_id, trim(metadados->>'nome_completo'), papel_membro, estado_membro);
  return new;
end;
$$;
revoke all on function public.processar_novo_usuario() from public, anon, authenticated;
create trigger ao_criar_usuario_auth after insert on auth.users
for each row execute function public.processar_novo_usuario();

create function public.eh_membro_empresa(empresa_alvo uuid, papeis_permitidos text[])
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.perfis
    where id = (select auth.uid()) and empresa_id = empresa_alvo
      and estado = 'ativo' and papel = any(papeis_permitidos));
$$;
revoke all on function public.eh_membro_empresa(uuid, text[]) from public, anon;
grant execute on function public.eh_membro_empresa(uuid, text[]) to authenticated;

create policy empresa_leitura on public.empresas for select to authenticated
using (exists (select 1 from public.perfis where id = (select auth.uid()) and empresa_id = empresas.id));
create policy perfil_leitura on public.perfis for select to authenticated
using (id = (select auth.uid()) or public.eh_membro_empresa(empresa_id, array['super_admin']));
create policy chamado_leitura on public.chamados for select to authenticated
using (public.eh_membro_empresa(empresa_id, array['super_admin', 'tecnico'])
  or (requerente_id = (select auth.uid()) and public.eh_membro_empresa(empresa_id, array['requerente'])));
create policy chamado_criacao on public.chamados for insert to authenticated
with check (requerente_id = (select auth.uid())
  and public.eh_membro_empresa(empresa_id, array['super_admin', 'tecnico', 'requerente']));
create policy chamado_atualizacao on public.chamados for update to authenticated
using (public.eh_membro_empresa(empresa_id, array['super_admin', 'tecnico']))
with check (public.eh_membro_empresa(empresa_id, array['super_admin', 'tecnico']));
create policy mensagem_leitura on public.mensagens_chamado for select to authenticated
using (exists (select 1 from public.chamados where id = chamado_id));
create policy mensagem_criacao on public.mensagens_chamado for insert to authenticated
with check (autor_id = (select auth.uid()) and exists (select 1 from public.chamados where id = chamado_id));

create function public.revisar_membro(
  membro_id uuid,
  novo_estado text,
  novo_papel text default 'requerente'
) returns void language plpgsql security definer set search_path = '' as $$
declare
  solicitante public.perfis;
begin
  select * into solicitante from public.perfis where id = (select auth.uid()) for update;
  if solicitante.id is null or solicitante.estado <> 'ativo' or solicitante.papel <> 'super_admin' then
    raise exception 'Acesso de super-admin obrigatório' using errcode = '42501';
  end if;
  if novo_estado not in ('ativo', 'bloqueado', 'rejeitado') or novo_estado is null
    or novo_papel not in ('requerente', 'tecnico') or novo_papel is null then
    raise exception 'Valores de membro inválidos' using errcode = '22023';
  end if;
  update public.perfis set estado = novo_estado, papel = novo_papel
  where id = membro_id and empresa_id = solicitante.empresa_id and papel <> 'super_admin';
  if not found then
    raise exception 'Membro indisponível' using errcode = '42501';
  end if;
end;
$$;
revoke all on function public.revisar_membro(uuid, text, text) from public, anon;
grant execute on function public.revisar_membro(uuid, text, text) to authenticated;

commit;
