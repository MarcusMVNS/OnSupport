begin;

-- Os dados de onboarding pertencem ao perfil. Foto e ramal são opcionais;
-- nome, departamento, cargo e telefone determinam a conclusão do cadastro.
alter table public.perfis
  add column departamento text,
  add column cargo text,
  add column ramal text,
  add column foto_caminho text,
  add column tema_preferido text not null default 'sistema',
  add column perfil_completo_em timestamptz,
  add column atualizado_em timestamptz not null default now();

-- Telefones antigos podem estar formatados. Apenas separadores usuais são
-- aceitos; valores ambíguos permanecem nulos e exigirão novo preenchimento.
update public.perfis
set telefone = case
  when trim(coalesce(telefone, '')) ~ '^\+?[0-9 ()-]+$'
    and regexp_replace(coalesce(telefone, ''), '[^0-9]', '', 'g')
      ~ '^[0-9]{10,15}$'
    then case
      when trim(telefone) like '+%'
        then '+' || regexp_replace(telefone, '[^0-9]', '', 'g')
      else regexp_replace(telefone, '[^0-9]', '', 'g')
    end
  else null
end;

alter table public.perfis
  add constraint perfis_nome_completo_formato_check check (
    nome_completo !~ E'[\n\r\t]'
  ),
  add constraint perfis_departamento_check check (
    departamento is null
    or (
      length(trim(departamento)) between 2 and 80
      and departamento !~ E'[\n\r\t]'
    )
  ),
  add constraint perfis_cargo_check check (
    cargo is null
    or (
      length(trim(cargo)) between 2 and 80
      and cargo !~ E'[\n\r\t]'
    )
  ),
  add constraint perfis_telefone_check check (
    telefone is null or telefone ~ '^\+?[0-9]{10,15}$'
  ),
  add constraint perfis_ramal_check check (
    ramal is null or ramal ~ '^[0-9]{1,10}$'
  ),
  add constraint perfis_foto_caminho_check check (
    foto_caminho is null
    or foto_caminho ~ (
      '^' || id::text
      || '/avatar_[0-9]{13}\.(jpg|jpeg|png|webp)$'
    )
  ),
  add constraint perfis_tema_preferido_check check (
    tema_preferido in ('claro', 'escuro', 'sistema')
  );

create function public.preparar_perfil_onboarding()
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
  new.cargo := nullif(trim(new.cargo), '');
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
    and new.cargo is not null
    and length(new.cargo) between 2 and 80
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

create trigger ao_preparar_perfil_onboarding
before insert or update on public.perfis
for each row execute function public.preparar_perfil_onboarding();

-- Atualiza os registros existentes pela mesma regra do trigger. Como os novos
-- campos obrigatórios começam nulos, contas antigas serão direcionadas ao
-- onboarding na próxima autenticação.
update public.perfis
set atualizado_em = now();

-- Toda mutação do perfil passa pela RPC abaixo. Isso impede atualizações
-- parciais que deixem o cadastro em um estado incoerente.
revoke update on public.perfis from authenticated;
revoke update (nome_completo, telefone, receber_push, receber_emails)
on public.perfis from authenticated;

drop policy if exists perfil_atualizacao_propria on public.perfis;

create function public.atualizar_meu_perfil(
  novo_nome_completo text,
  novo_departamento text,
  novo_cargo text,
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
  cargo_normalizado text := trim(coalesce(novo_cargo, ''));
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

  if length(cargo_normalizado) not between 2 and 80
    or cargo_normalizado ~ E'[\n\r\t]' then
    raise exception 'O cargo deve ter entre 2 e 80 caracteres, em uma única linha'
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
      cargo = cargo_normalizado,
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
  text, text, text, text, text, text, boolean, boolean
) from public, anon;
grant execute on function public.atualizar_meu_perfil(
  text, text, text, text, text, text, boolean, boolean
) to authenticated;

-- A foto usa caminho versionado para que o upload termine antes da troca no
-- perfil. A RPC devolve o caminho anterior, que pode ser removido com segurança
-- somente depois do swap atômico.
create function public.definir_foto_perfil(novo_caminho text)
returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  perfil_atual public.perfis;
  caminho_normalizado text := nullif(trim(coalesce(novo_caminho, '')), '');
  caminho_anterior text;
  metadados_arquivo jsonb;
  mime_arquivo text;
  tamanho_arquivo_texto text;
  tamanho_arquivo bigint;
  extensao_arquivo text;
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

  if caminho_normalizado is not null and caminho_normalizado !~ (
    '^' || perfil_atual.id::text
    || '/avatar_[0-9]{13}\.(jpg|jpeg|png|webp)$'
  ) then
    raise exception 'Caminho da foto inválido' using errcode = '22023';
  end if;

  if caminho_normalizado is not null then
    select o.metadata into metadados_arquivo
    from storage.objects o
    where o.bucket_id = 'avatares'
      and o.name = caminho_normalizado;

    if not found then
      raise exception 'Envie a foto antes de vinculá-la ao perfil'
        using errcode = '22023';
    end if;

    mime_arquivo := lower(coalesce(metadados_arquivo->>'mimetype', ''));
    tamanho_arquivo_texto := metadados_arquivo->>'size';
    extensao_arquivo := lower(
      substring(caminho_normalizado from '\.([^.]+)$')
    );

    if tamanho_arquivo_texto is null
      or tamanho_arquivo_texto !~ '^[0-9]{1,7}$' then
      raise exception 'Metadados de tamanho da foto inválidos'
        using errcode = '22023';
    end if;
    tamanho_arquivo := tamanho_arquivo_texto::bigint;

    if mime_arquivo not in ('image/jpeg', 'image/png', 'image/webp')
      or tamanho_arquivo not between 1 and 2097152
      or (extensao_arquivo in ('jpg', 'jpeg') and mime_arquivo <> 'image/jpeg')
      or (extensao_arquivo = 'png' and mime_arquivo <> 'image/png')
      or (extensao_arquivo = 'webp' and mime_arquivo <> 'image/webp') then
      raise exception 'A foto deve ser JPG, PNG ou WebP e ter no máximo 2 MB'
        using errcode = '22023';
    end if;
  end if;

  caminho_anterior := perfil_atual.foto_caminho;
  update public.perfis
  set foto_caminho = caminho_normalizado
  where id = perfil_atual.id
  returning * into perfil_atual;

  return to_jsonb(perfil_atual) || jsonb_build_object(
    'cadastro_completo', perfil_atual.perfil_completo_em is not null,
    'foto_anterior_caminho', caminho_anterior
  );
end;
$$;
revoke all on function public.definir_foto_perfil(text)
  from public, anon;
grant execute on function public.definir_foto_perfil(text)
  to authenticated;

insert into storage.buckets(
  id,
  name,
  public,
  file_size_limit,
  allowed_mime_types
) values (
  'avatares',
  'avatares',
  false,
  2097152,
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update
set name = excluded.name,
    public = excluded.public,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

create function public.pode_editar_proprio_perfil()
returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1
    from public.perfis p
    where p.id = (select auth.uid())
      and p.estado in ('pendente', 'ativo')
  );
$$;
revoke all on function public.pode_editar_proprio_perfil()
  from public, anon;
grant execute on function public.pode_editar_proprio_perfil()
  to authenticated;

create function public.pode_acessar_sistema()
returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1
    from public.perfis p
    where p.id = (select auth.uid())
      and p.estado = 'ativo'
      and p.perfil_completo_em is not null
  );
$$;
revoke all on function public.pode_acessar_sistema()
  from public, anon;
grant execute on function public.pode_acessar_sistema()
  to authenticated;

-- Catálogos técnicos alimentam telas de negócio e também obedecem ao lock.
drop policy if exists dominio_suporte_leitura on public.dominios_suporte;
create policy dominio_suporte_leitura on public.dominios_suporte
for select to authenticated
using (public.pode_acessar_sistema());

drop policy if exists area_suporte_leitura on public.areas_suporte;
create policy area_suporte_leitura on public.areas_suporte
for select to authenticated
using (public.pode_acessar_sistema());

drop policy if exists avatar_leitura_propria on storage.objects;
drop policy if exists avatar_criacao_propria on storage.objects;
drop policy if exists avatar_atualizacao_propria on storage.objects;
drop policy if exists avatar_exclusao_propria on storage.objects;

create policy avatar_leitura_propria on storage.objects
for select to authenticated
using (
  bucket_id = 'avatares'
  and name ~ (
    '^' || (select auth.uid())::text
    || '/avatar_[0-9]{13}\.(jpg|jpeg|png|webp)$'
  )
  and public.pode_editar_proprio_perfil()
);

create policy avatar_criacao_propria on storage.objects
for insert to authenticated
with check (
  bucket_id = 'avatares'
  and name ~ (
    '^' || (select auth.uid())::text
    || '/avatar_[0-9]{13}\.(jpg|jpeg|png|webp)$'
  )
  and public.pode_editar_proprio_perfil()
);

create policy avatar_atualizacao_propria on storage.objects
for update to authenticated
using (
  bucket_id = 'avatares'
  and name ~ (
    '^' || (select auth.uid())::text
    || '/avatar_[0-9]{13}\.(jpg|jpeg|png|webp)$'
  )
  and public.pode_editar_proprio_perfil()
)
with check (
  bucket_id = 'avatares'
  and name ~ (
    '^' || (select auth.uid())::text
    || '/avatar_[0-9]{13}\.(jpg|jpeg|png|webp)$'
  )
  and public.pode_editar_proprio_perfil()
);

create policy avatar_exclusao_propria on storage.objects
for delete to authenticated
using (
  bucket_id = 'avatares'
  and name ~ (
    '^' || (select auth.uid())::text
    || '/avatar_[0-9]{13}\.(jpg|jpeg|png|webp)$'
  )
  and public.pode_editar_proprio_perfil()
);

-- As políticas existentes usam estes helpers. Exigir perfil completo aqui
-- bloqueia SELECT/INSERT/UPDATE das entidades do sistema sem impedir a leitura
-- e a conclusão do próprio perfil.
create or replace function public.eh_membro_empresa(
  empresa_alvo uuid,
  papeis_permitidos text[]
) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1
    from public.perfis p
    where p.id = (select auth.uid())
      and p.empresa_id = empresa_alvo
      and p.estado = 'ativo'
      and p.perfil_completo_em is not null
      and p.papel = any(papeis_permitidos)
  );
$$;
revoke all on function public.eh_membro_empresa(uuid, text[])
  from public, anon;
grant execute on function public.eh_membro_empresa(uuid, text[])
  to authenticated;

create or replace function public.pode_atender_area(
  empresa_alvo uuid,
  categoria_alvo text
) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1
    from public.perfis p
    join public.tecnicos_areas ta on ta.tecnico_id = p.id
    where p.id = (select auth.uid())
      and p.empresa_id = empresa_alvo
      and p.estado = 'ativo'
      and p.perfil_completo_em is not null
      and p.papel = 'tecnico'
      and ta.area_codigo = categoria_alvo
  );
$$;
revoke all on function public.pode_atender_area(uuid, text)
  from public, anon;
grant execute on function public.pode_atender_area(uuid, text)
  to authenticated;

create or replace function public.pode_ler_areas_tecnico(tecnico_alvo uuid)
returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1
    from public.perfis alvo
    join public.perfis leitor on leitor.id = (select auth.uid())
    where alvo.id = tecnico_alvo
      and (
        leitor.id = alvo.id
        or (
          leitor.estado = 'ativo'
          and leitor.perfil_completo_em is not null
          and leitor.papel = 'super_admin'
          and leitor.empresa_id = alvo.empresa_id
        )
      )
  );
$$;
revoke all on function public.pode_ler_areas_tecnico(uuid)
  from public, anon;
grant execute on function public.pode_ler_areas_tecnico(uuid)
  to authenticated;

create function public.exigir_acesso_sistema()
returns void
language plpgsql stable security definer set search_path = '' as $$
declare
  perfil_atual public.perfis;
begin
  select * into perfil_atual
  from public.perfis p
  where p.id = (select auth.uid());

  if perfil_atual.id is null or perfil_atual.estado <> 'ativo' then
    raise exception 'Acesso de usuário ativo obrigatório'
      using errcode = '42501';
  end if;

  if perfil_atual.perfil_completo_em is null then
    raise exception 'Conclua seu perfil para acessar o sistema'
      using errcode = '42501';
  end if;
end;
$$;
revoke all on function public.exigir_acesso_sistema()
  from public, anon, authenticated;

-- RPCs SECURITY DEFINER não obedecem às RLS do chamador. As implementações
-- atuais são preservadas com nomes internos e recebem wrappers com o mesmo
-- contrato público, adicionando o guard de onboarding em um único ponto.
do $$
declare
  assinatura text;
  funcoes_protegidas constant text[] := array[
    'public.obter_resumo_empresa()',
    'public.atualizar_empresa(text,text,text)',
    'public.iniciar_triagem(text)',
    'public.finalizar_triagem(uuid,boolean)',
    'public.listar_fila_chamados(integer,integer)',
    'public.listar_tecnicos_chamado(uuid)',
    'public.revisar_membro(uuid,text,text,text[])',
    'public.propor_solucao_chamado(uuid,text)',
    'public.avaliar_solucao_chamado(uuid,boolean,text)',
    'public.obter_detalhes_chamado(uuid)',
    'public.buscar_chamados_semelhantes(uuid,integer,integer)',
    'public.obter_dashboard(integer)'
  ];
begin
  foreach assinatura in array funcoes_protegidas loop
    if to_regprocedure(assinatura) is null then
      raise exception 'Contrato de função ausente antes do onboarding: %',
        assinatura using errcode = '42883';
    end if;

    if not exists (
      select 1
      from pg_catalog.pg_proc p
      where p.oid = to_regprocedure(assinatura)
        and p.prosecdef
    ) then
      raise exception 'A função protegida deve ser SECURITY DEFINER: %',
        assinatura using errcode = '42501';
    end if;
  end loop;
end;
$$;

alter function public.obter_resumo_empresa()
  rename to obter_resumo_empresa_sem_onboarding;
revoke all on function public.obter_resumo_empresa_sem_onboarding()
  from public, anon, authenticated;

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
)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform public.exigir_acesso_sistema();
  return query select * from public.obter_resumo_empresa_sem_onboarding();
end;
$$;
revoke all on function public.obter_resumo_empresa() from public, anon;
grant execute on function public.obter_resumo_empresa() to authenticated;

alter function public.atualizar_empresa(text, text, text)
  rename to atualizar_empresa_sem_onboarding;
revoke all on function public.atualizar_empresa_sem_onboarding(text, text, text)
  from public, anon, authenticated;

create function public.atualizar_empresa(
  novo_nome text,
  nova_descricao text,
  novo_email_corporativo text
) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform public.exigir_acesso_sistema();
  perform public.atualizar_empresa_sem_onboarding(
    novo_nome,
    nova_descricao,
    novo_email_corporativo
  );
end;
$$;
revoke all on function public.atualizar_empresa(text, text, text)
  from public, anon;
grant execute on function public.atualizar_empresa(text, text, text)
  to authenticated;

alter function public.iniciar_triagem(text)
  rename to iniciar_triagem_sem_onboarding;
revoke all on function public.iniciar_triagem_sem_onboarding(text)
  from public, anon, authenticated;

create function public.iniciar_triagem(novo_relato text)
returns uuid
language plpgsql security definer set search_path = '' as $$
begin
  perform public.exigir_acesso_sistema();
  return public.iniciar_triagem_sem_onboarding(novo_relato);
end;
$$;
revoke all on function public.iniciar_triagem(text) from public, anon;
grant execute on function public.iniciar_triagem(text) to authenticated;

alter function public.finalizar_triagem(uuid, boolean)
  rename to finalizar_triagem_sem_onboarding;
revoke all on function public.finalizar_triagem_sem_onboarding(uuid, boolean)
  from public, anon, authenticated;

create function public.finalizar_triagem(
  triagem_alvo_id uuid,
  problema_resolvido boolean
) returns uuid
language plpgsql security definer set search_path = '' as $$
begin
  perform public.exigir_acesso_sistema();
  return public.finalizar_triagem_sem_onboarding(
    triagem_alvo_id,
    problema_resolvido
  );
end;
$$;
revoke all on function public.finalizar_triagem(uuid, boolean)
  from public, anon;
grant execute on function public.finalizar_triagem(uuid, boolean)
  to authenticated;

alter function public.listar_fila_chamados(integer, integer)
  rename to listar_fila_chamados_sem_onboarding;
revoke all on function public.listar_fila_chamados_sem_onboarding(
  integer, integer
) from public, anon, authenticated;

create function public.listar_fila_chamados(
  limite_resultados integer default 50,
  deslocamento integer default 0
) returns setof public.chamados
language plpgsql stable security definer set search_path = '' as $$
begin
  perform public.exigir_acesso_sistema();
  return query
  select *
  from public.listar_fila_chamados_sem_onboarding(
    limite_resultados,
    deslocamento
  );
end;
$$;
revoke all on function public.listar_fila_chamados(integer, integer)
  from public, anon;
grant execute on function public.listar_fila_chamados(integer, integer)
  to authenticated;

alter function public.listar_tecnicos_chamado(uuid)
  rename to listar_tecnicos_chamado_sem_onboarding;
revoke all on function public.listar_tecnicos_chamado_sem_onboarding(uuid)
  from public, anon, authenticated;

create function public.listar_tecnicos_chamado(chamado_alvo_id uuid)
returns table (
  tecnico_id uuid,
  nome_completo text,
  atribuido_em timestamptz,
  ultima_interacao_em timestamptz
)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform public.exigir_acesso_sistema();
  return query
  select *
  from public.listar_tecnicos_chamado_sem_onboarding(chamado_alvo_id);
end;
$$;
revoke all on function public.listar_tecnicos_chamado(uuid)
  from public, anon;
grant execute on function public.listar_tecnicos_chamado(uuid)
  to authenticated;

alter function public.revisar_membro(uuid, text, text, text[])
  rename to revisar_membro_sem_onboarding;
revoke all on function public.revisar_membro_sem_onboarding(
  uuid, text, text, text[]
) from public, anon, authenticated;

create function public.revisar_membro(
  membro_id uuid,
  novo_estado text,
  novo_papel text default 'requerente',
  novas_areas_atuacao text[] default null
) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform public.exigir_acesso_sistema();
  perform public.revisar_membro_sem_onboarding(
    membro_id,
    novo_estado,
    novo_papel,
    novas_areas_atuacao
  );
end;
$$;
revoke all on function public.revisar_membro(uuid, text, text, text[])
  from public, anon;
grant execute on function public.revisar_membro(uuid, text, text, text[])
  to authenticated;

alter function public.propor_solucao_chamado(uuid, text)
  rename to propor_solucao_chamado_sem_onboarding;
revoke all on function public.propor_solucao_chamado_sem_onboarding(uuid, text)
  from public, anon, authenticated;

create function public.propor_solucao_chamado(
  chamado_alvo_id uuid,
  nova_solucao text
) returns uuid
language plpgsql security definer set search_path = '' as $$
begin
  perform public.exigir_acesso_sistema();
  return public.propor_solucao_chamado_sem_onboarding(
    chamado_alvo_id,
    nova_solucao
  );
end;
$$;
revoke all on function public.propor_solucao_chamado(uuid, text)
  from public, anon;
grant execute on function public.propor_solucao_chamado(uuid, text)
  to authenticated;

alter function public.avaliar_solucao_chamado(uuid, boolean, text)
  rename to avaliar_solucao_chamado_sem_onboarding;
revoke all on function public.avaliar_solucao_chamado_sem_onboarding(
  uuid, boolean, text
) from public, anon, authenticated;

create function public.avaliar_solucao_chamado(
  chamado_alvo_id uuid,
  solucao_aceita boolean,
  justificativa text default null
) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform public.exigir_acesso_sistema();
  perform public.avaliar_solucao_chamado_sem_onboarding(
    chamado_alvo_id,
    solucao_aceita,
    justificativa
  );
end;
$$;
revoke all on function public.avaliar_solucao_chamado(uuid, boolean, text)
  from public, anon;
grant execute on function public.avaliar_solucao_chamado(uuid, boolean, text)
  to authenticated;

alter function public.obter_detalhes_chamado(uuid)
  rename to obter_detalhes_chamado_sem_onboarding;
revoke all on function public.obter_detalhes_chamado_sem_onboarding(uuid)
  from public, anon, authenticated;

create function public.obter_detalhes_chamado(chamado_alvo_id uuid)
returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  perform public.exigir_acesso_sistema();
  return public.obter_detalhes_chamado_sem_onboarding(chamado_alvo_id);
end;
$$;
revoke all on function public.obter_detalhes_chamado(uuid)
  from public, anon;
grant execute on function public.obter_detalhes_chamado(uuid)
  to authenticated;

alter function public.buscar_chamados_semelhantes(uuid, integer, integer)
  rename to buscar_chamados_semelhantes_sem_onboarding;
revoke all on function public.buscar_chamados_semelhantes_sem_onboarding(
  uuid, integer, integer
) from public, anon, authenticated;

create function public.buscar_chamados_semelhantes(
  chamado_alvo_id uuid,
  limite_resultados integer default 3,
  deslocamento_resultados integer default 0
) returns table (
  id uuid,
  titulo text,
  descricao text,
  categoria text,
  palavras_chave text[],
  solucao_registrada text,
  resolvido_em timestamptz,
  palavras_em_comum integer
)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform public.exigir_acesso_sistema();
  return query
  select *
  from public.buscar_chamados_semelhantes_sem_onboarding(
    chamado_alvo_id,
    limite_resultados,
    deslocamento_resultados
  );
end;
$$;
revoke all on function public.buscar_chamados_semelhantes(
  uuid, integer, integer
) from public, anon;
grant execute on function public.buscar_chamados_semelhantes(
  uuid, integer, integer
) to authenticated;

alter function public.obter_dashboard(integer)
  rename to obter_dashboard_sem_onboarding;
revoke all on function public.obter_dashboard_sem_onboarding(integer)
  from public, anon, authenticated;

create function public.obter_dashboard(periodo_dias integer default 30)
returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  perform public.exigir_acesso_sistema();
  return public.obter_dashboard_sem_onboarding(periodo_dias);
end;
$$;
revoke all on function public.obter_dashboard(integer)
  from public, anon;
grant execute on function public.obter_dashboard(integer)
  to authenticated;

commit;
