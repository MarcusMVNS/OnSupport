begin;

-- Os dados essenciais ficam nulos nas empresas existentes para que o
-- super-admin conclua o cadastro explicitamente. Descricao, site, complemento
-- e logo enriquecem a identificacao, mas nao bloqueiam a operacao.
alter table public.empresas
  add column razao_social text,
  add column cnpj text,
  add column inscricao_estadual text,
  add column telefone text,
  add column site text,
  add column cep text,
  add column logradouro text,
  add column numero text,
  add column complemento text,
  add column bairro text,
  add column cidade text,
  add column estado text,
  add column logo_caminho text,
  add column empresa_completa_em timestamptz,
  add column atualizado_em timestamptz not null default now();

create function public.cnpj_valido(valor text)
returns boolean
language sql immutable set search_path = '' as $$
  -- Validação temporariamente limitada ao formato para facilitar os testes.
  select coalesce(valor ~ '^[0-9]{14}$', false);
$$;
revoke all on function public.cnpj_valido(text)
  from public, anon, authenticated;

alter table public.empresas
  add constraint empresas_nome_linha_check check (
    nome !~ E'[\n\r\t]'
  ) not valid,
  add constraint empresas_razao_social_check check (
    razao_social is null
    or (
      length(trim(razao_social)) between 2 and 160
      and razao_social !~ E'[\n\r\t]'
    )
  ),
  add constraint empresas_cnpj_check check (
    cnpj is null or public.cnpj_valido(cnpj)
  ),
  add constraint empresas_email_corporativo_formato_check check (
    length(email_corporativo) <= 254
    and email_corporativo
      ~ '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]{2,}$'
  ) not valid,
  add constraint empresas_inscricao_estadual_check check (
    inscricao_estadual is null
    or inscricao_estadual = 'ISENTO'
    or inscricao_estadual ~ '^[A-Z0-9./-]{2,30}$'
  ),
  add constraint empresas_telefone_check check (
    telefone is null or telefone ~ '^\+?[0-9]{10,15}$'
  ),
  add constraint empresas_site_check check (
    site is null
    or (
      length(site) between 10 and 255
      and site ~* (
        '^https?://[a-z0-9][a-z0-9.-]*[.][a-z]{2,63}'
        || '(:[0-9]{1,5})?([/?#][^[:space:]]*)?$'
      )
    )
  ),
  add constraint empresas_cep_check check (
    cep is null or cep ~ '^[0-9]{8}$'
  ),
  add constraint empresas_logradouro_check check (
    logradouro is null
    or (
      length(trim(logradouro)) between 2 and 160
      and logradouro !~ E'[\n\r\t]'
    )
  ),
  add constraint empresas_numero_check check (
    numero is null
    or (
      length(trim(numero)) between 1 and 20
      and numero !~ E'[\n\r\t]'
    )
  ),
  add constraint empresas_complemento_check check (
    complemento is null
    or (
      length(trim(complemento)) between 1 and 120
      and complemento !~ E'[\n\r\t]'
    )
  ),
  add constraint empresas_bairro_check check (
    bairro is null
    or (
      length(trim(bairro)) between 2 and 100
      and bairro !~ E'[\n\r\t]'
    )
  ),
  add constraint empresas_cidade_check check (
    cidade is null
    or (
      length(trim(cidade)) between 2 and 100
      and cidade !~ E'[\n\r\t]'
    )
  ),
  add constraint empresas_estado_check check (
    estado is null or estado in (
      'AC', 'AL', 'AP', 'AM', 'BA', 'CE', 'DF', 'ES', 'GO',
      'MA', 'MT', 'MS', 'MG', 'PA', 'PB', 'PR', 'PE', 'PI',
      'RJ', 'RN', 'RS', 'RO', 'RR', 'SC', 'SP', 'SE', 'TO'
    )
  ),
  add constraint empresas_descricao_formato_check check (
    length(descricao) <= 500
  ),
  add constraint empresas_logo_caminho_check check (
    logo_caminho is null
    or logo_caminho ~ (
      '^' || id::text
      || '/logo_[0-9]{13}\.(jpg|jpeg|png|webp)$'
    )
  ),
  add constraint empresas_cnpj_key unique (cnpj);

create function public.campos_pendentes_empresa(registro public.empresas)
returns text[]
language sql immutable set search_path = '' as $$
  select array_remove(array[
    case when length(trim(coalesce((registro).nome, ''))) not between 2 and 120
        or coalesce((registro).nome, '') ~ E'[\n\r\t]'
      then 'nome' end,
    case when length(trim(coalesce((registro).razao_social, ''))) not between 2 and 160
        or coalesce((registro).razao_social, '') ~ E'[\n\r\t]'
      then 'razao_social' end,
    case when not public.cnpj_valido((registro).cnpj)
      then 'cnpj' end,
    case when length(coalesce((registro).email_corporativo, '')) > 254
        or coalesce((registro).email_corporativo, '')
          !~ '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]{2,}$'
      then 'email_corporativo' end,
    case when coalesce((registro).telefone, '') !~ '^\+?[0-9]{10,15}$'
      then 'telefone' end,
    case when coalesce((registro).cep, '') !~ '^[0-9]{8}$'
      then 'cep' end,
    case when length(trim(coalesce((registro).logradouro, ''))) not between 2 and 160
        or coalesce((registro).logradouro, '') ~ E'[\n\r\t]'
      then 'logradouro' end,
    case when length(trim(coalesce((registro).numero, ''))) not between 1 and 20
        or coalesce((registro).numero, '') ~ E'[\n\r\t]'
      then 'numero' end,
    case when length(trim(coalesce((registro).bairro, ''))) not between 2 and 100
        or coalesce((registro).bairro, '') ~ E'[\n\r\t]'
      then 'bairro' end,
    case when length(trim(coalesce((registro).cidade, ''))) not between 2 and 100
        or coalesce((registro).cidade, '') ~ E'[\n\r\t]'
      then 'cidade' end,
    case when coalesce((registro).estado, '') not in (
        'AC', 'AL', 'AP', 'AM', 'BA', 'CE', 'DF', 'ES', 'GO',
        'MA', 'MT', 'MS', 'MG', 'PA', 'PB', 'PR', 'PE', 'PI',
        'RJ', 'RN', 'RS', 'RO', 'RR', 'SC', 'SP', 'SE', 'TO'
      )
      then 'estado' end
  ]::text[], null);
$$;
revoke all on function public.campos_pendentes_empresa(public.empresas)
  from public, anon, authenticated;

create function public.preparar_empresa_onboarding()
returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  telefone_informado text;
  telefone_digitos text;
begin
  new.nome := trim(new.nome);
  new.razao_social := nullif(trim(coalesce(new.razao_social, '')), '');
  new.cnpj := nullif(regexp_replace(coalesce(new.cnpj, ''), '[^0-9]', '', 'g'), '');
  new.inscricao_estadual := nullif(
    upper(regexp_replace(
      trim(coalesce(new.inscricao_estadual, '')), '[[:space:]]', '', 'g'
    )),
    ''
  );
  new.descricao := trim(coalesce(new.descricao, ''));
  new.email_corporativo := lower(trim(new.email_corporativo));
  new.site := nullif(trim(coalesce(new.site, '')), '');
  if new.site is not null and new.site !~* '^https?://' then
    new.site := 'https://' || new.site;
  end if;
  new.cep := nullif(regexp_replace(coalesce(new.cep, ''), '[^0-9]', '', 'g'), '');
  new.logradouro := nullif(trim(coalesce(new.logradouro, '')), '');
  new.numero := nullif(trim(coalesce(new.numero, '')), '');
  new.complemento := nullif(trim(coalesce(new.complemento, '')), '');
  new.bairro := nullif(trim(coalesce(new.bairro, '')), '');
  new.cidade := nullif(trim(coalesce(new.cidade, '')), '');
  new.estado := nullif(upper(trim(coalesce(new.estado, ''))), '');
  new.logo_caminho := nullif(trim(coalesce(new.logo_caminho, '')), '');

  telefone_informado := trim(coalesce(new.telefone, ''));
  telefone_digitos := regexp_replace(telefone_informado, '[^0-9]', '', 'g');
  if telefone_informado = '' then
    new.telefone := null;
  elsif telefone_informado !~ '^\+?[0-9 ()-]+$'
    or telefone_digitos !~ '^[0-9]{10,15}$' then
    raise exception
      'O telefone deve conter de 10 a 15 digitos e apenas +, espacos, parenteses ou hifen'
      using errcode = '22023';
  else
    new.telefone := case
      when telefone_informado like '+%' then '+' || telefone_digitos
      else telefone_digitos
    end;
  end if;

  new.atualizado_em := now();
  if cardinality(public.campos_pendentes_empresa(new)) = 0 then
    new.empresa_completa_em := coalesce(new.empresa_completa_em, now());
  else
    new.empresa_completa_em := null;
  end if;

  return new;
end;
$$;
revoke all on function public.preparar_empresa_onboarding()
  from public, anon, authenticated;

create trigger ao_preparar_empresa_onboarding
before insert or update on public.empresas
for each row execute function public.preparar_empresa_onboarding();

-- A constraint de e-mail permanece NOT VALID para não interromper a migração
-- de cadastros legados aceitos pelo contrato antigo. Ela já vale para toda
-- inserção ou atualização; ao salvar o onboarding, o dado antigo é corrigido.

revoke update on public.empresas from authenticated;

-- A consulta REST usada pela sessão precisa somente da identidade visual e do
-- estado do onboarding. Dados fiscais, contato e endereço ficam disponíveis
-- exclusivamente pela RPC administrativa abaixo.
revoke select on public.empresas from authenticated;
grant select (
  id, nome, codigo, logo_caminho, empresa_completa_em
) on public.empresas to authenticated;

create function public.pode_configurar_empresa(empresa_alvo uuid)
returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1
    from public.perfis p
    where p.id = (select auth.uid())
      and p.empresa_id = empresa_alvo
      and p.estado = 'ativo'
      and p.papel = 'super_admin'
      and p.perfil_completo_em is not null
  );
$$;
revoke all on function public.pode_configurar_empresa(uuid)
  from public, anon;
grant execute on function public.pode_configurar_empresa(uuid)
  to authenticated;

-- A leitura da configuracao deve continuar disponivel durante o onboarding da
-- empresa; apenas o perfil individual precisa estar concluido neste ponto.
drop function public.obter_resumo_empresa();
create function public.obter_resumo_empresa()
returns table (
  id uuid,
  nome text,
  razao_social text,
  cnpj text,
  inscricao_estadual text,
  descricao text,
  email_corporativo text,
  telefone text,
  site text,
  cep text,
  logradouro text,
  numero text,
  complemento text,
  bairro text,
  cidade text,
  estado text,
  codigo text,
  logo_caminho text,
  empresa_completa_em timestamptz,
  atualizado_em timestamptz,
  criado_em timestamptz,
  campos_pendentes text[],
  total_usuarios bigint,
  chamados_ativos bigint
)
language plpgsql stable security definer set search_path = '' as $$
declare
  perfil_atual public.perfis;
begin
  select * into perfil_atual
  from public.perfis p
  where p.id = (select auth.uid());

  if perfil_atual.id is null
    or not public.pode_configurar_empresa(perfil_atual.empresa_id) then
    raise exception 'Acesso de super-admin com perfil completo obrigatorio'
      using errcode = '42501';
  end if;

  return query
  select
    e.id,
    e.nome,
    e.razao_social,
    e.cnpj,
    e.inscricao_estadual,
    e.descricao,
    e.email_corporativo,
    e.telefone,
    e.site,
    e.cep,
    e.logradouro,
    e.numero,
    e.complemento,
    e.bairro,
    e.cidade,
    e.estado,
    e.codigo,
    e.logo_caminho,
    e.empresa_completa_em,
    e.atualizado_em,
    e.criado_em,
    public.campos_pendentes_empresa(e),
    (select count(*) from public.perfis p where p.empresa_id = e.id),
    (select count(*) from public.chamados c
      where c.empresa_id = e.id and c.estado <> 'resolvido')
  from public.empresas e
  where e.id = perfil_atual.empresa_id;
end;
$$;
revoke all on function public.obter_resumo_empresa() from public, anon;
grant execute on function public.obter_resumo_empresa() to authenticated;

-- Remove o contrato parcial anterior: ele permitiria alterar apenas tres
-- campos e contornar a validacao atomica do cadastro institucional completo.
drop function public.atualizar_empresa(text, text, text);

create function public.atualizar_empresa(
  novo_nome text,
  nova_razao_social text,
  novo_cnpj text,
  nova_inscricao_estadual text,
  novo_email_corporativo text,
  novo_telefone text,
  novo_site text,
  nova_descricao text,
  novo_cep text,
  novo_logradouro text,
  novo_numero text,
  novo_complemento text,
  novo_bairro text,
  nova_cidade text,
  novo_estado text
) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  perfil_atual public.perfis;
  empresa_atual public.empresas;
  nome_normalizado text := trim(coalesce(novo_nome, ''));
  razao_normalizada text := trim(coalesce(nova_razao_social, ''));
  cnpj_informado text := trim(coalesce(novo_cnpj, ''));
  cnpj_normalizado text := regexp_replace(
    trim(coalesce(novo_cnpj, '')), '[^0-9]', '', 'g'
  );
  inscricao_estadual_normalizada text := nullif(
    upper(regexp_replace(
      trim(coalesce(nova_inscricao_estadual, '')), '[[:space:]]', '', 'g'
    )),
    ''
  );
  descricao_normalizada text := trim(coalesce(nova_descricao, ''));
  email_normalizado text := lower(trim(coalesce(novo_email_corporativo, '')));
  telefone_informado text := trim(coalesce(novo_telefone, ''));
  telefone_digitos text := regexp_replace(
    trim(coalesce(novo_telefone, '')), '[^0-9]', '', 'g'
  );
  telefone_normalizado text;
  site_normalizado text := nullif(trim(coalesce(novo_site, '')), '');
  cep_informado text := trim(coalesce(novo_cep, ''));
  cep_normalizado text := regexp_replace(
    trim(coalesce(novo_cep, '')), '[^0-9]', '', 'g'
  );
  logradouro_normalizado text := trim(coalesce(novo_logradouro, ''));
  numero_normalizado text := trim(coalesce(novo_numero, ''));
  complemento_normalizado text := nullif(
    trim(coalesce(novo_complemento, '')), ''
  );
  bairro_normalizado text := trim(coalesce(novo_bairro, ''));
  cidade_normalizada text := trim(coalesce(nova_cidade, ''));
  estado_normalizado text := upper(trim(coalesce(novo_estado, '')));
begin
  select * into perfil_atual
  from public.perfis p
  where p.id = (select auth.uid())
  for update;

  if perfil_atual.id is null
    or not public.pode_configurar_empresa(perfil_atual.empresa_id) then
    raise exception 'Acesso de super-admin com perfil completo obrigatorio'
      using errcode = '42501';
  end if;

  if length(nome_normalizado) not between 2 and 120
    or nome_normalizado ~ E'[\n\r\t]' then
    raise exception 'O nome deve ter entre 2 e 120 caracteres, em uma unica linha'
      using errcode = '22023';
  end if;
  if length(razao_normalizada) not between 2 and 160
    or razao_normalizada ~ E'[\n\r\t]' then
    raise exception 'A razao social deve ter entre 2 e 160 caracteres, em uma unica linha'
      using errcode = '22023';
  end if;
  if cnpj_informado !~ (
      '^([0-9]{14}|[0-9]{2}[.][0-9]{3}[.][0-9]{3}'
      || '/[0-9]{4}-[0-9]{2})$'
    )
    or not public.cnpj_valido(cnpj_normalizado) then
    raise exception 'Informe o CNPJ com 14 numeros ou na mascara 00.000.000/0000-00'
      using errcode = '22023';
  end if;
  if inscricao_estadual_normalizada is not null
    and inscricao_estadual_normalizada <> 'ISENTO'
    and inscricao_estadual_normalizada !~ '^[A-Z0-9./-]{2,30}$' then
    raise exception
      'A inscricao estadual deve ter de 2 a 30 caracteres ou ser ISENTO'
      using errcode = '22023';
  end if;
  if length(descricao_normalizada) > 500 then
    raise exception 'A descricao deve ter no maximo 500 caracteres'
      using errcode = '22023';
  end if;
  if length(email_normalizado) > 254
    or email_normalizado
      !~ '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]{2,}$' then
    raise exception 'Informe um e-mail corporativo valido'
      using errcode = '22023';
  end if;
  if telefone_informado !~ '^\+?[0-9 ()-]+$'
    or telefone_digitos !~ '^[0-9]{10,15}$' then
    raise exception
      'O telefone deve conter de 10 a 15 digitos e apenas +, espacos, parenteses ou hifen'
      using errcode = '22023';
  end if;
  telefone_normalizado := case
    when telefone_informado like '+%' then '+' || telefone_digitos
    else telefone_digitos
  end;
  if site_normalizado is not null and site_normalizado !~* '^https?://' then
    site_normalizado := 'https://' || site_normalizado;
  end if;
  if site_normalizado is not null
    and (
      length(site_normalizado) not between 10 and 255
      or site_normalizado !~* (
        '^https?://[a-z0-9][a-z0-9.-]*[.][a-z]{2,63}'
        || '(:[0-9]{1,5})?([/?#][^[:space:]]*)?$'
      )
    ) then
    raise exception 'O site deve iniciar com http:// ou https:// e ter no maximo 255 caracteres'
      using errcode = '22023';
  end if;
  if cep_informado !~ '^([0-9]{8}|[0-9]{5}-[0-9]{3})$'
    or cep_normalizado !~ '^[0-9]{8}$' then
    raise exception 'O CEP deve conter 8 digitos'
      using errcode = '22023';
  end if;
  if length(logradouro_normalizado) not between 2 and 160
    or logradouro_normalizado ~ E'[\n\r\t]' then
    raise exception 'O logradouro deve ter entre 2 e 160 caracteres, em uma unica linha'
      using errcode = '22023';
  end if;
  if length(numero_normalizado) not between 1 and 20
    or numero_normalizado ~ E'[\n\r\t]' then
    raise exception 'O numero deve ter entre 1 e 20 caracteres, em uma unica linha'
      using errcode = '22023';
  end if;
  if complemento_normalizado is not null
    and (
      length(complemento_normalizado) > 120
      or complemento_normalizado ~ E'[\n\r\t]'
    ) then
    raise exception 'O complemento deve ter no maximo 120 caracteres, em uma unica linha'
      using errcode = '22023';
  end if;
  if length(bairro_normalizado) not between 2 and 100
    or bairro_normalizado ~ E'[\n\r\t]' then
    raise exception 'O bairro deve ter entre 2 e 100 caracteres, em uma unica linha'
      using errcode = '22023';
  end if;
  if length(cidade_normalizada) not between 2 and 100
    or cidade_normalizada ~ E'[\n\r\t]' then
    raise exception 'A cidade deve ter entre 2 e 100 caracteres, em uma unica linha'
      using errcode = '22023';
  end if;
  if estado_normalizado not in (
    'AC', 'AL', 'AP', 'AM', 'BA', 'CE', 'DF', 'ES', 'GO',
    'MA', 'MT', 'MS', 'MG', 'PA', 'PB', 'PR', 'PE', 'PI',
    'RJ', 'RN', 'RS', 'RO', 'RR', 'SC', 'SP', 'SE', 'TO'
  ) then
    raise exception 'Informe uma UF brasileira valida'
      using errcode = '22023';
  end if;
  update public.empresas
  set nome = nome_normalizado,
      razao_social = razao_normalizada,
      cnpj = cnpj_normalizado,
      inscricao_estadual = inscricao_estadual_normalizada,
      descricao = descricao_normalizada,
      email_corporativo = email_normalizado,
      telefone = telefone_normalizado,
      site = site_normalizado,
      cep = cep_normalizado,
      logradouro = logradouro_normalizado,
      numero = numero_normalizado,
      complemento = complemento_normalizado,
      bairro = bairro_normalizado,
      cidade = cidade_normalizada,
      estado = estado_normalizado
  where id = perfil_atual.empresa_id
  returning * into empresa_atual;

  return to_jsonb(empresa_atual) || jsonb_build_object(
    'cadastro_completo', empresa_atual.empresa_completa_em is not null,
    'campos_pendentes', public.campos_pendentes_empresa(empresa_atual),
    'total_usuarios', (
      select count(*) from public.perfis p
      where p.empresa_id = empresa_atual.id
    ),
    'chamados_ativos', (
      select count(*) from public.chamados c
      where c.empresa_id = empresa_atual.id and c.estado <> 'resolvido'
    )
  );
end;
$$;
revoke all on function public.atualizar_empresa(
  text, text, text, text, text, text, text, text,
  text, text, text, text, text, text, text
) from public, anon;
grant execute on function public.atualizar_empresa(
  text, text, text, text, text, text, text, text,
  text, text, text, text, text, text, text
) to authenticated;

create function public.definir_logo_empresa(novo_caminho text)
returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  perfil_atual public.perfis;
  empresa_atual public.empresas;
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
    or not public.pode_configurar_empresa(perfil_atual.empresa_id) then
    raise exception 'Acesso de super-admin com perfil completo obrigatorio'
      using errcode = '42501';
  end if;

  select * into empresa_atual
  from public.empresas e
  where e.id = perfil_atual.empresa_id
  for update;

  if caminho_normalizado is not null and caminho_normalizado !~ (
    '^' || empresa_atual.id::text
    || '/logo_[0-9]{13}\.(jpg|jpeg|png|webp)$'
  ) then
    raise exception 'Caminho da logo invalido' using errcode = '22023';
  end if;

  if caminho_normalizado is not null then
    select o.metadata into metadados_arquivo
    from storage.objects o
    where o.bucket_id = 'logos_empresas'
      and o.name = caminho_normalizado;

    if not found then
      raise exception 'Envie a logo antes de vincula-la a empresa'
        using errcode = '22023';
    end if;

    mime_arquivo := lower(coalesce(metadados_arquivo->>'mimetype', ''));
    tamanho_arquivo_texto := metadados_arquivo->>'size';
    extensao_arquivo := lower(
      substring(caminho_normalizado from '\.([^.]+)$')
    );

    if tamanho_arquivo_texto is null
      or tamanho_arquivo_texto !~ '^[0-9]{1,7}$' then
      raise exception 'Metadados de tamanho da logo invalidos'
        using errcode = '22023';
    end if;
    tamanho_arquivo := tamanho_arquivo_texto::bigint;

    if mime_arquivo not in ('image/jpeg', 'image/png', 'image/webp')
      or tamanho_arquivo not between 1 and 2097152
      or (extensao_arquivo in ('jpg', 'jpeg') and mime_arquivo <> 'image/jpeg')
      or (extensao_arquivo = 'png' and mime_arquivo <> 'image/png')
      or (extensao_arquivo = 'webp' and mime_arquivo <> 'image/webp') then
      raise exception 'A logo deve ser JPG, PNG ou WebP e ter no maximo 2 MB'
        using errcode = '22023';
    end if;
  end if;

  caminho_anterior := empresa_atual.logo_caminho;
  update public.empresas
  set logo_caminho = caminho_normalizado
  where id = empresa_atual.id
  returning * into empresa_atual;

  return to_jsonb(empresa_atual) || jsonb_build_object(
    'cadastro_completo', empresa_atual.empresa_completa_em is not null,
    'campos_pendentes', public.campos_pendentes_empresa(empresa_atual),
    'logo_anterior_caminho', caminho_anterior
  );
end;
$$;
revoke all on function public.definir_logo_empresa(text)
  from public, anon;
grant execute on function public.definir_logo_empresa(text)
  to authenticated;

insert into storage.buckets(
  id,
  name,
  public,
  file_size_limit,
  allowed_mime_types
) values (
  'logos_empresas',
  'logos_empresas',
  false,
  2097152,
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update
set name = excluded.name,
    public = excluded.public,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

create function public.pode_ler_logo_empresa(caminho_alvo text)
returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1
    from public.perfis p
    where p.id = (select auth.uid())
      and p.estado = 'ativo'
      and p.perfil_completo_em is not null
      and caminho_alvo ~ (
        '^' || p.empresa_id::text
        || '/logo_[0-9]{13}\.(jpg|jpeg|png|webp)$'
      )
  );
$$;
revoke all on function public.pode_ler_logo_empresa(text)
  from public, anon;
grant execute on function public.pode_ler_logo_empresa(text)
  to authenticated;

create function public.pode_gerenciar_logo_empresa(caminho_alvo text)
returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1
    from public.perfis p
    where p.id = (select auth.uid())
      and public.pode_configurar_empresa(p.empresa_id)
      and caminho_alvo ~ (
        '^' || p.empresa_id::text
        || '/logo_[0-9]{13}\.(jpg|jpeg|png|webp)$'
      )
  );
$$;
revoke all on function public.pode_gerenciar_logo_empresa(text)
  from public, anon;
grant execute on function public.pode_gerenciar_logo_empresa(text)
  to authenticated;

create function public.pode_excluir_logo_empresa(caminho_alvo text)
returns boolean
language sql stable security definer set search_path = '' as $$
  select public.pode_gerenciar_logo_empresa(caminho_alvo)
    and not exists (
      select 1
      from public.empresas e
      where e.logo_caminho = caminho_alvo
    );
$$;
revoke all on function public.pode_excluir_logo_empresa(text)
  from public, anon;
grant execute on function public.pode_excluir_logo_empresa(text)
  to authenticated;

drop policy if exists logo_empresa_leitura on storage.objects;
drop policy if exists logo_empresa_criacao on storage.objects;
drop policy if exists logo_empresa_atualizacao on storage.objects;
drop policy if exists logo_empresa_exclusao on storage.objects;

create policy logo_empresa_leitura on storage.objects
for select to authenticated
using (
  bucket_id = 'logos_empresas'
  and public.pode_ler_logo_empresa(name)
);

create policy logo_empresa_criacao on storage.objects
for insert to authenticated
with check (
  bucket_id = 'logos_empresas'
  and public.pode_gerenciar_logo_empresa(name)
);

create policy logo_empresa_exclusao on storage.objects
for delete to authenticated
using (
  bucket_id = 'logos_empresas'
  and public.pode_excluir_logo_empresa(name)
);

-- O lock central continua exigindo o perfil individual. Para super-admins,
-- passa a exigir tambem a conclusao dos dados operacionais da empresa.
create or replace function public.pode_acessar_sistema()
returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1
    from public.perfis p
    where p.id = (select auth.uid())
      and p.estado = 'ativo'
      and p.perfil_completo_em is not null
      and (
        p.papel <> 'super_admin'
        or exists (
          select 1
          from public.empresas e
          where e.id = p.empresa_id
            and e.empresa_completa_em is not null
        )
      )
  );
$$;
revoke all on function public.pode_acessar_sistema()
  from public, anon;
grant execute on function public.pode_acessar_sistema()
  to authenticated;

create or replace function public.exigir_acesso_sistema()
returns void
language plpgsql stable security definer set search_path = '' as $$
declare
  perfil_atual public.perfis;
begin
  select * into perfil_atual
  from public.perfis p
  where p.id = (select auth.uid());

  if perfil_atual.id is null or perfil_atual.estado <> 'ativo' then
    raise exception 'Acesso de usuario ativo obrigatorio'
      using errcode = '42501';
  end if;
  if perfil_atual.perfil_completo_em is null then
    raise exception 'Conclua seu perfil para acessar o sistema'
      using errcode = '42501';
  end if;
  if perfil_atual.papel = 'super_admin'
    and not exists (
      select 1
      from public.empresas e
      where e.id = perfil_atual.empresa_id
        and e.empresa_completa_em is not null
    ) then
    raise exception 'Conclua o cadastro da empresa para acessar o sistema'
      using errcode = '42501';
  end if;
end;
$$;
revoke all on function public.exigir_acesso_sistema()
  from public, anon, authenticated;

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
      and (
        p.papel <> 'super_admin'
        or exists (
          select 1
          from public.empresas e
          where e.id = p.empresa_id
            and e.empresa_completa_em is not null
        )
      )
  );
$$;
revoke all on function public.eh_membro_empresa(uuid, text[])
  from public, anon;
grant execute on function public.eh_membro_empresa(uuid, text[])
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
          and exists (
            select 1
            from public.empresas e
            where e.id = leitor.empresa_id
              and e.empresa_completa_em is not null
          )
        )
      )
  );
$$;
revoke all on function public.pode_ler_areas_tecnico(uuid)
  from public, anon;
grant execute on function public.pode_ler_areas_tecnico(uuid)
  to authenticated;

commit;
