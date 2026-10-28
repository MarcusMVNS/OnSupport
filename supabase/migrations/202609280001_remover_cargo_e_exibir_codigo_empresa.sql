begin;

-- Cargo deixou de fazer parte do cadastro. A migração é corretiva e deve ser
-- executada depois de 202609250002_perfil_onboarding_tema_avatar.sql.
drop trigger if exists ao_preparar_perfil_onboarding on public.perfis;

drop function if exists public.atualizar_meu_perfil(
  text, text, text, text, text, text, boolean, boolean
);

create or replace function public.preparar_perfil_onboarding()
returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  telefone_informado text;
  telefone_digitos text;
  telefone_normalizado text;
  ramal_normalizado text;
begin
  new.nome_completo := trim(new.nome_completo);
  new.departamento := nullif(trim(new.departamento), '');
  new.foto_caminho := nullif(trim(new.foto_caminho), '');
  new.tema_preferido := lower(trim(new.tema_preferido));

  telefone_informado := trim(coalesce(new.telefone, ''));
  telefone_digitos := regexp_replace(telefone_informado, '[^0-9]', '', 'g');
  if telefone_informado = '' then
    new.telefone := null;
  elsif telefone_informado !~ '^\+?[0-9 ()-]+$'
    or telefone_digitos !~ '^[0-9]{10,15}$' then
    raise exception
      'O telefone deve conter de 10 a 15 dígitos e apenas +, espaços, parênteses ou hífen'
      using errcode = '22023';
  else
    telefone_normalizado := case
      when telefone_informado like '+%' then '+' || telefone_digitos
      else telefone_digitos
    end;
    new.telefone := telefone_normalizado;
  end if;

  ramal_normalizado := nullif(trim(coalesce(new.ramal, '')), '');
  if ramal_normalizado is not null
    and ramal_normalizado !~ '^[0-9]{1,10}$' then
    raise exception 'O ramal deve conter de 1 a 10 dígitos'
      using errcode = '22023';
  end if;
  new.ramal := ramal_normalizado;
  new.atualizado_em := now();

  if length(new.nome_completo) between 2 and 120
    and new.email is not null
    and position('@' in new.email) > 1
    and new.departamento is not null
    and length(new.departamento) between 2 and 80
    and new.telefone is not null
    and new.telefone ~ '^\+?[0-9]{10,15}$' then
    new.perfil_completo_em := coalesce(new.perfil_completo_em, now());
  else
    new.perfil_completo_em := null;
  end if;

  return new;
end;
$$;
revoke all on function public.preparar_perfil_onboarding()
  from public, anon, authenticated;

alter table public.perfis
  drop constraint if exists perfis_cargo_check,
  drop column if exists cargo;

create trigger ao_preparar_perfil_onboarding
before insert or update on public.perfis
for each row execute function public.preparar_perfil_onboarding();

-- Recalcula a completude das contas que estavam bloqueadas somente por não
-- possuírem cargo.
update public.perfis
set atualizado_em = now();

create function public.atualizar_meu_perfil(
  novo_nome_completo text,
  novo_departamento text,
  novo_telefone text,
  novo_ramal text,
  novo_tema_preferido text,
  receber_notificacoes_push boolean,
  receber_notificacoes_email boolean
) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  perfil_atual public.perfis;
  nome_normalizado text := trim(coalesce(novo_nome_completo, ''));
  departamento_normalizado text := trim(coalesce(novo_departamento, ''));
  telefone_informado text := trim(coalesce(novo_telefone, ''));
  telefone_digitos text := regexp_replace(
    trim(coalesce(novo_telefone, '')), '[^0-9]', '', 'g'
  );
  telefone_normalizado text;
  ramal_normalizado text := nullif(trim(coalesce(novo_ramal, '')), '');
  tema_normalizado text := lower(trim(coalesce(novo_tema_preferido, '')));
begin
  select * into perfil_atual
  from public.perfis p
  where p.id = (select auth.uid())
  for update;

  if perfil_atual.id is null
    or perfil_atual.estado not in ('pendente', 'ativo') then
    raise exception 'Perfil indisponível para atualização'
      using errcode = '42501';
  end if;

  if length(nome_normalizado) not between 2 and 120
    or nome_normalizado ~ E'[\n\r\t]' then
    raise exception 'O nome deve ter entre 2 e 120 caracteres, em uma única linha'
      using errcode = '22023';
  end if;

  if length(departamento_normalizado) not between 2 and 80
    or departamento_normalizado ~ E'[\n\r\t]' then
    raise exception 'O departamento deve ter entre 2 e 80 caracteres, em uma única linha'
      using errcode = '22023';
  end if;

  if telefone_informado !~ '^\+?[0-9 ()-]+$'
    or telefone_digitos !~ '^[0-9]{10,15}$' then
    raise exception
      'O telefone deve conter de 10 a 15 dígitos e apenas +, espaços, parênteses ou hífen'
      using errcode = '22023';
  end if;
  telefone_normalizado := case
    when telefone_informado like '+%' then '+' || telefone_digitos
    else telefone_digitos
  end;

  if ramal_normalizado is not null
    and ramal_normalizado !~ '^[0-9]{1,10}$' then
    raise exception 'O ramal deve conter de 1 a 10 dígitos'
      using errcode = '22023';
  end if;

  if tema_normalizado not in ('claro', 'escuro', 'sistema') then
    raise exception 'O tema deve ser claro, escuro ou sistema'
      using errcode = '22023';
  end if;

  if receber_notificacoes_push is null
    or receber_notificacoes_email is null then
    raise exception 'As preferências de notificação são obrigatórias'
      using errcode = '22023';
  end if;

  update public.perfis
  set nome_completo = nome_normalizado,
      departamento = departamento_normalizado,
      telefone = telefone_normalizado,
      ramal = ramal_normalizado,
      tema_preferido = tema_normalizado,
      receber_push = receber_notificacoes_push,
      receber_emails = receber_notificacoes_email
  where id = perfil_atual.id
  returning * into perfil_atual;

  return to_jsonb(perfil_atual) || jsonb_build_object(
    'cadastro_completo', perfil_atual.perfil_completo_em is not null
  );
end;
$$;
revoke all on function public.atualizar_meu_perfil(
  text, text, text, text, text, boolean, boolean
) from public, anon;
grant execute on function public.atualizar_meu_perfil(
  text, text, text, text, text, boolean, boolean
) to authenticated;

-- O código é conhecido pelo cliente antes do sign-up para poder ser exibido
-- mesmo quando a confirmação de e-mail impede uma sessão imediata.
create or replace function public.processar_novo_usuario() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  empresa_encontrada_id uuid;
  codigo_nova_empresa text;
  papel_membro text := 'requerente';
  estado_membro text := 'pendente';
  metadados jsonb := new.raw_user_meta_data;
begin
  if metadados->>'tipo_cadastro' = 'empresa' then
    if coalesce(trim(metadados->>'email_corporativo'), '') = '' then
      raise exception 'O e-mail corporativo é obrigatório';
    end if;

    codigo_nova_empresa := upper(trim(coalesce(
      metadados->>'codigo_empresa', ''
    )));
    if codigo_nova_empresa !~ '^ORG-[A-Z0-9]{12}$' then
      raise exception 'O código da empresa é inválido'
        using errcode = '22023';
    end if;

    insert into public.empresas(nome, email_corporativo, codigo)
    values (
      trim(metadados->>'nome_empresa'),
      trim(metadados->>'email_corporativo'),
      codigo_nova_empresa
    )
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
revoke all on function public.processar_novo_usuario()
  from public, anon, authenticated;

commit;
