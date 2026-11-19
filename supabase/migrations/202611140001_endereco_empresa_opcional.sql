-- Endereço da empresa deixa de ser obrigatório.
--
-- O cadastro institucional passa a ser considerado completo sem CEP,
-- logradouro, número, bairro, cidade e UF. Quando informados, esses campos
-- continuam validados (formato, tamanho e UF brasileira); vazios são gravados
-- como null, o que as constraints da tabela já permitem.
begin;

CREATE OR REPLACE FUNCTION public.campos_pendentes_empresa(registro empresas)
 RETURNS text[]
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$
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
      then 'telefone' end
  ]::text[], null);
$function$;

CREATE OR REPLACE FUNCTION public.atualizar_empresa(novo_nome text, nova_razao_social text, novo_cnpj text, nova_inscricao_estadual text, novo_email_corporativo text, novo_telefone text, novo_site text, nova_descricao text, novo_cep text, novo_logradouro text, novo_numero text, novo_complemento text, novo_bairro text, nova_cidade text, novo_estado text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
    raise exception 'Informe um CNPJ valido'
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
  -- Endereço opcional: cada campo só é validado quando informado.
  if cep_informado <> ''
    and (
      cep_informado !~ '^([0-9]{8}|[0-9]{5}-[0-9]{3})$'
      or cep_normalizado !~ '^[0-9]{8}$'
    ) then
    raise exception 'O CEP deve conter 8 digitos'
      using errcode = '22023';
  end if;
  if logradouro_normalizado <> ''
    and (
      length(logradouro_normalizado) not between 2 and 160
      or logradouro_normalizado ~ E'[\n\r\t]'
    ) then
    raise exception 'O logradouro deve ter entre 2 e 160 caracteres, em uma unica linha'
      using errcode = '22023';
  end if;
  if numero_normalizado <> ''
    and (
      length(numero_normalizado) > 20
      or numero_normalizado ~ E'[\n\r\t]'
    ) then
    raise exception 'O numero deve ter no maximo 20 caracteres, em uma unica linha'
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
  if bairro_normalizado <> ''
    and (
      length(bairro_normalizado) not between 2 and 100
      or bairro_normalizado ~ E'[\n\r\t]'
    ) then
    raise exception 'O bairro deve ter entre 2 e 100 caracteres, em uma unica linha'
      using errcode = '22023';
  end if;
  if cidade_normalizada <> ''
    and (
      length(cidade_normalizada) not between 2 and 100
      or cidade_normalizada ~ E'[\n\r\t]'
    ) then
    raise exception 'A cidade deve ter entre 2 e 100 caracteres, em uma unica linha'
      using errcode = '22023';
  end if;
  if estado_normalizado <> '' and estado_normalizado not in (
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
      cep = nullif(cep_normalizado, ''),
      logradouro = nullif(logradouro_normalizado, ''),
      numero = nullif(numero_normalizado, ''),
      complemento = complemento_normalizado,
      bairro = nullif(bairro_normalizado, ''),
      cidade = nullif(cidade_normalizada, ''),
      estado = nullif(estado_normalizado, '')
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
      where c.empresa_id = empresa_atual.id and c.estado <> 'encerrado'
    )
  );
end;
$function$;

-- Libera empresas que estavam bloqueadas somente pela falta de endereço.
-- O gatilho preparar_empresa_onboarding recalcula empresa_completa_em.
update public.empresas e
set atualizado_em = now()
where e.empresa_completa_em is null
  and cardinality(public.campos_pendentes_empresa(e)) = 0;

commit;
