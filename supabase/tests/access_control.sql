-- Execute depois de todas as migrações, em um banco Supabase descartável.
-- Todos os dados de teste são revertidos ao final.
begin;

do $$ begin
  if exists (
    select 1
    from information_schema.columns
    where table_schema = 'public'
      and table_name = 'perfis'
      and column_name = 'cargo'
  ) then
    raise exception 'FALHA: cargo ainda existe no perfil';
  end if;
end $$;

insert into auth.users(id, email, raw_user_meta_data) values
('00000000-0000-0000-0000-000000000001', 'admin-a@test.invalid',
 '{"tipo_cadastro":"empresa","nome_empresa":"Teste A","email_corporativo":"a@test.invalid","nome_completo":"Admin A","codigo_empresa":"ORG-ADMINTEST001"}'),
('00000000-0000-0000-0000-000000000002', 'admin-b@test.invalid',
 '{"tipo_cadastro":"empresa","nome_empresa":"Teste B","email_corporativo":"b@test.invalid","nome_completo":"Admin B","codigo_empresa":"ORG-ADMINTEST002"}');

do $$ begin
  if not exists (
    select 1 from public.empresas where codigo = 'ORG-ADMINTEST001'
  ) or not exists (
    select 1 from public.empresas where codigo = 'ORG-ADMINTEST002'
  ) then
    raise exception 'FALHA: o cadastro não preservou o código exibido ao usuário';
  end if;

  begin
    insert into public.empresas(nome, email_corporativo, codigo)
    values ('  tEsTe A  ', 'duplicada@test.invalid', 'ORG-DUPENAMET001');
    raise exception 'FALHA: nome equivalente de empresa foi aceito';
  exception when unique_violation then null;
  end;
end $$;

-- Mantém os identificadores fora do alcance das políticas RLS para exercitar
-- tentativas entre empresas sem depender de uma leitura que já seria negada.
select set_config(
  'test.empresa_a_id',
  (select empresa_id::text from public.perfis
    where id = '00000000-0000-0000-0000-000000000001'),
  true
);
select set_config(
  'test.empresa_b_id',
  (select empresa_id::text from public.perfis
    where id = '00000000-0000-0000-0000-000000000002'),
  true
);

insert into auth.users(id, email, raw_user_meta_data)
select '00000000-0000-0000-0000-000000000003', 'tecnico@test.invalid',
 jsonb_build_object('tipo_cadastro','membro','codigo_empresa',e.codigo,
 'nome_completo','Técnico A','papel_solicitado','tecnico')
from public.empresas e join public.perfis p on p.empresa_id = e.id
where p.id = '00000000-0000-0000-0000-000000000001';

insert into auth.users(id, email, raw_user_meta_data)
select '00000000-0000-0000-0000-000000000004', 'tecnico-2@test.invalid',
 jsonb_build_object('tipo_cadastro','membro','codigo_empresa',e.codigo,
 'nome_completo','Técnico B','papel_solicitado','tecnico')
from public.empresas e join public.perfis p on p.empresa_id = e.id
where p.id = '00000000-0000-0000-0000-000000000001';

insert into auth.users(id, email, raw_user_meta_data)
select '00000000-0000-0000-0000-000000000005', 'requerente@test.invalid',
 jsonb_build_object('tipo_cadastro','membro','codigo_empresa',e.codigo,
 'nome_completo','Requerente A','papel_solicitado','requerente')
from public.empresas e join public.perfis p on p.empresa_id = e.id
where p.id = '00000000-0000-0000-0000-000000000001';

do $$ begin
  if not exists (select 1 from public.perfis where
    id = '00000000-0000-0000-0000-000000000003'
    and papel = 'tecnico' and estado = 'pendente') then
    raise exception 'FALHA: papel solicitado não foi salvo como pendente';
  end if;
end $$;

insert into public.chamados(empresa_id, requerente_id, titulo, descricao)
select empresa_id, id, 'Chamado privado', 'Visível apenas na organização'
from public.perfis where id in (
  '00000000-0000-0000-0000-000000000001',
  '00000000-0000-0000-0000-000000000002'
);

set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000003',true);
do $$ begin
  if (select count(*) from public.perfis) <> 1 then
    raise exception 'FALHA: isolamento do perfil pendente';
  end if;
  if exists (select 1 from public.chamados) then
    raise exception 'FALHA: pendente acessou chamados';
  end if;
  begin
    perform public.revisar_membro(
      '00000000-0000-0000-0000-000000000003', 'ativo', 'tecnico'
    );
    raise exception 'FALHA: autoaprovação';
  exception when insufficient_privilege then null;
  end;
end $$;

-- Mesmo ainda pendente de aprovação, o usuário pode preencher apenas o seu
-- próprio perfil. Isso evita um segundo bloqueio depois da aprovação.
select public.atualizar_meu_perfil(
  'Técnico A',
  'Tecnologia da Informação',
  '+55 (11) 98888-0003',
  '3003',
  'escuro',
  true,
  true
);

select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000004',true);
select public.atualizar_meu_perfil(
  'Técnico B',
  'Tecnologia da Informação',
  '+55 (11) 98888-0004',
  null,
  'claro',
  true,
  false
);

select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000005',true);
select public.atualizar_meu_perfil(
  'Requerente A',
  'Financeiro',
  '+55 (11) 98888-0005',
  null,
  'sistema',
  true,
  false
);

select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000001',true);
do $$
declare
  perfil_atualizado jsonb;
begin
  if public.pode_acessar_sistema() then
    raise exception 'FALHA: cadastro incompleto foi liberado';
  end if;
  if exists (select 1 from public.chamados) then
    raise exception 'FALHA: cadastro incompleto acessou chamados';
  end if;
  if exists (select 1 from public.areas_suporte) then
    raise exception 'FALHA: cadastro incompleto acessou catálogo técnico';
  end if;
  begin
    insert into public.chamados(
      empresa_id, requerente_id, titulo, descricao
    )
    select empresa_id, id, 'Chamado indevido', 'Onboarding incompleto'
    from public.perfis
    where id = '00000000-0000-0000-0000-000000000001';
    raise exception 'FALHA: cadastro incompleto criou chamado';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.obter_dashboard(30);
    raise exception 'FALHA: cadastro incompleto acessou o dashboard';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.atualizar_meu_perfil(
      'Admin A', 'TI', 'telefone inválido', null,
      'sistema', true, false
    );
    raise exception 'FALHA: telefone inválido foi aceito';
  exception when invalid_parameter_value then null;
  end;
  begin
    update public.perfis
    set nome_completo = 'Atualização fora da RPC'
    where id = '00000000-0000-0000-0000-000000000001';
    raise exception 'FALHA: atualização direta do perfil foi aceita';
  exception when insufficient_privilege then null;
  end;

  perfil_atualizado := public.atualizar_meu_perfil(
    'Admin A',
    'Tecnologia da Informação',
    '+55 (11) 98888-0001',
    '1001',
    'sistema',
    true,
    true
  );
  if coalesce((perfil_atualizado->>'cadastro_completo')::boolean, false)
      is not true
    or perfil_atualizado->>'telefone' <> '+5511988880001'
    or perfil_atualizado->>'tema_preferido' <> 'sistema'
    or public.pode_acessar_sistema() then
    raise exception 'FALHA: perfil válido ignorou o onboarding da empresa';
  end if;

  begin
    perform public.atualizar_meu_perfil(
      'Outro nome', 'Tecnologia da Informação', '+55 (11) 98888-0001',
      '1001', 'sistema', true, true
    );
    raise exception 'FALHA: nome do usuário foi alterado pela RPC';
  exception when invalid_parameter_value then null;
  end;
  if (select nome_completo from public.perfis
      where id = '00000000-0000-0000-0000-000000000001') <> 'Admin A' then
    raise exception 'FALHA: nome do usuário não permaneceu inalterado';
  end if;

  if (select count(*) from public.chamados) <> 0 then
    raise exception 'FALHA: super-admin com empresa incompleta acessou chamados';
  end if;
  if not (
    select campos_pendentes @> array[
      'razao_social', 'cnpj', 'telefone', 'cep', 'logradouro',
      'numero', 'bairro', 'cidade', 'estado'
    ]::text[]
    from public.obter_resumo_empresa()
  ) then
    raise exception 'FALHA: resumo não informou os campos pendentes da empresa';
  end if;
  begin
    perform public.obter_dashboard(30);
    raise exception 'FALHA: empresa incompleta acessou o dashboard';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.atualizar_empresa(
      'Teste A', 'Teste A Tecnologia Ltda', '11.111.111/1111-1', null,
      'a@test.invalid', '+55 (11) 4000-0001', 'empresa-a.test',
      'Empresa A de testes', '01001-000', 'Praça da Sé', '100', null,
      'Sé', 'São Paulo', 'SP'
    );
    raise exception 'FALHA: CNPJ fora do formato foi aceito';
  exception when invalid_parameter_value then null;
  end;
  begin
    perform public.atualizar_empresa(
      'Teste A', 'Teste A Tecnologia Ltda', '11.222.333/0001-81', null,
      'a@test.invalid', '+55 (11) 4000-0001', 'empresa-a.test',
      'Empresa A de testes', '01001-000', 'Praça da Sé', '100', null,
      'Sé', 'São Paulo', 'ZZ'
    );
    raise exception 'FALHA: UF inexistente foi aceita';
  exception when invalid_parameter_value then null;
  end;
  begin
    perform public.atualizar_empresa(
      'Teste A', 'Teste A Tecnologia Ltda', '11-222-333/0001.81', null,
      'a@test.invalid', '+55 (11) 4000-0001', 'empresa-a.test',
      'Empresa A de testes', '0-1-0-0-1-0-0-0', 'Praça da Sé', '100', null,
      'Sé', 'São Paulo', 'SP'
    );
    raise exception 'FALHA: máscaras fiscais fora do padrão foram aceitas';
  exception when invalid_parameter_value then null;
  end;
end $$;

-- A logo e as RPCs de configuração permanecem disponíveis durante o
-- onboarding da empresa, antes da liberação das demais funcionalidades.
reset role;
insert into storage.objects(bucket_id, name, metadata)
select 'logos_empresas', e.id::text || '/logo_1700000000000.png',
  '{"mimetype":"image/png","size":1024}'::jsonb
from public.empresas e
join public.perfis p on p.empresa_id = e.id
where p.id = '00000000-0000-0000-0000-000000000001';

insert into storage.objects(bucket_id, name, metadata)
select 'logos_empresas', e.id::text || '/logo_1700000000001.webp',
  '{"mimetype":"image/webp","size":2048}'::jsonb
from public.empresas e
join public.perfis p on p.empresa_id = e.id
where p.id = '00000000-0000-0000-0000-000000000001';

insert into storage.objects(bucket_id, name, metadata)
select 'logos_empresas', e.id::text || '/logo_1700000000002.png',
  '{"mimetype":"application/pdf","size":1024}'::jsonb
from public.empresas e
join public.perfis p on p.empresa_id = e.id
where p.id = '00000000-0000-0000-0000-000000000001';

insert into storage.objects(bucket_id, name, metadata)
select 'logos_empresas', e.id::text || '/logo_1700000000003.png',
  '{"mimetype":"image/png","size":3000000}'::jsonb
from public.empresas e
join public.perfis p on p.empresa_id = e.id
where p.id = '00000000-0000-0000-0000-000000000001';

insert into storage.objects(bucket_id, name, metadata)
select 'logos_empresas', e.id::text || '/logo_1700000000000.jpg',
  '{"mimetype":"image/jpeg","size":1024}'::jsonb
from public.empresas e
join public.perfis p on p.empresa_id = e.id
where p.id = '00000000-0000-0000-0000-000000000002';

set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000001',true);
do $$
declare
  empresa_a_id uuid := current_setting('test.empresa_a_id')::uuid;
  empresa_b_id uuid := current_setting('test.empresa_b_id')::uuid;
  resultado jsonb;
begin
  if (
    select count(*) from storage.objects
    where bucket_id = 'logos_empresas'
  ) <> 4 then
    raise exception 'FALHA: super-admin visualizou logo de outra empresa';
  end if;

  resultado := public.definir_logo_empresa(
    empresa_a_id::text || '/logo_1700000000000.png'
  );
  if resultado->>'logo_caminho'
      <> empresa_a_id::text || '/logo_1700000000000.png'
    or public.pode_acessar_sistema() then
    raise exception 'FALHA: logo não funcionou durante onboarding da empresa';
  end if;

  resultado := public.definir_logo_empresa(
    empresa_a_id::text || '/logo_1700000000001.webp'
  );
  if resultado->>'logo_anterior_caminho'
      <> empresa_a_id::text || '/logo_1700000000000.png'
    or resultado->>'logo_caminho'
      <> empresa_a_id::text || '/logo_1700000000001.webp' then
    raise exception 'FALHA: substituição atômica da logo está incorreta';
  end if;

  resultado := public.definir_logo_empresa(null);
  if resultado->>'logo_anterior_caminho'
      <> empresa_a_id::text || '/logo_1700000000001.webp'
    or resultado->'logo_caminho' <> 'null'::jsonb then
    raise exception 'FALHA: remoção da logo não restaurou a identidade padrão';
  end if;

  perform public.definir_logo_empresa(
    empresa_a_id::text || '/logo_1700000000000.png'
  );

  begin
    perform public.definir_logo_empresa(
      empresa_a_id::text || '/logo_1700000000002.png'
    );
    raise exception 'FALHA: logo com MIME inválido foi aceita';
  exception when invalid_parameter_value then null;
  end;

  begin
    perform public.definir_logo_empresa(
      empresa_a_id::text || '/logo_1700000000003.png'
    );
    raise exception 'FALHA: logo maior que 2 MB foi aceita';
  exception when invalid_parameter_value then null;
  end;

  begin
    perform public.definir_logo_empresa(
      empresa_b_id::text || '/logo_1700000000000.jpg'
    );
    raise exception 'FALHA: empresa vinculou logo de outra organização';
  exception when invalid_parameter_value then null;
  end;
end $$;

do $$
declare
  empresa_atualizada jsonb;
begin
  empresa_atualizada := public.atualizar_empresa(
    'Teste A',
    'Teste A Tecnologia Ltda',
    '11.222.333/0001-81',
    'ISENTO',
    'a@test.invalid',
    '+55 (11) 4000-0001',
    'empresa-a.test',
    'Empresa A de testes',
    '01001-000',
    'Praça da Sé',
    '100',
    'Sala 1',
    'Sé',
    'São Paulo',
    'sp'
  );

  if coalesce((empresa_atualizada->>'cadastro_completo')::boolean, false)
      is not true
    or empresa_atualizada->>'cnpj' <> '11222333000181'
    or empresa_atualizada->>'telefone' <> '+551140000001'
    or empresa_atualizada->>'cep' <> '01001000'
    or empresa_atualizada->>'estado' <> 'SP'
    or empresa_atualizada->>'site' <> 'https://empresa-a.test'
    or coalesce(jsonb_array_length(
      empresa_atualizada->'campos_pendentes'
    ), -1) <> 0
    or not public.pode_acessar_sistema() then
    raise exception 'FALHA: empresa válida não concluiu o onboarding';
  end if;

  begin
    perform public.atualizar_empresa(
      'Outro nome', 'Teste A Tecnologia Ltda', '11.222.333/0001-81',
      'ISENTO', 'a@test.invalid', '+55 (11) 4000-0001',
      'empresa-a.test', 'Empresa A de testes', '01001-000',
      'Praça da Sé', '100', 'Sala 1', 'Sé', 'São Paulo', 'SP'
    );
    raise exception 'FALHA: nome da empresa foi alterado pela RPC';
  exception when invalid_parameter_value then null;
  end;
  if (select nome from public.empresas
      where id = current_setting('test.empresa_a_id')::uuid) <> 'Teste A' then
    raise exception 'FALHA: nome da empresa não permaneceu inalterado';
  end if;

  if (select count(*) from public.chamados) <> 1 then
    raise exception 'FALHA: acesso entre empresas';
  end if;
  begin
    update public.empresas
    set nome = 'Atualização direta indevida';
    raise exception 'FALHA: atualização direta da empresa foi aceita';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.revisar_membro(
      '00000000-0000-0000-0000-000000000002', 'bloqueado'
    );
    raise exception 'FALHA: alteração entre empresas';
  exception when insufficient_privilege then null;
  end;
end $$;

-- A policy do Storage aceita operações apenas no prefixo da própria empresa e
-- nunca permite apagar o objeto que ainda está vinculado como logo ativa.
insert into storage.objects(bucket_id, name, metadata)
select 'logos_empresas', p.empresa_id::text || '/logo_1700000000010.png',
  '{"mimetype":"image/png","size":512}'::jsonb
from public.perfis p
where p.id = '00000000-0000-0000-0000-000000000001';

do $$ begin
  if (
    select count(*)
    from storage.objects o
    where o.bucket_id = 'logos_empresas'
      and o.name = current_setting('test.empresa_a_id')
        || '/logo_1700000000010.png'
  ) <> 1 then
    raise exception 'FALHA: super-admin não criou logo na própria empresa';
  end if;

  begin
    update storage.objects
    set metadata = '{"mimetype":"image/png","size":1024}'::jsonb
    where bucket_id = 'logos_empresas'
      and name = (
        select p.empresa_id::text || '/logo_1700000000010.png'
        from public.perfis p
        where p.id = '00000000-0000-0000-0000-000000000001'
      );
  exception when insufficient_privilege then null;
  end;

  if not exists (
    select 1
    from storage.objects o
    where o.bucket_id = 'logos_empresas'
      and o.name = current_setting('test.empresa_a_id')
        || '/logo_1700000000010.png'
      and o.metadata->>'size' = '512'
  ) then
    raise exception 'FALHA: objeto da logo foi alterado sem criar nova versão';
  end if;
end $$;

delete from storage.objects
where bucket_id = 'logos_empresas'
  and name = (
    select p.empresa_id::text || '/logo_1700000000010.png'
    from public.perfis p
    where p.id = '00000000-0000-0000-0000-000000000001'
  );

do $$
declare
  logo_ativa text := (
    select e.logo_caminho
    from public.perfis p
    join public.empresas e on e.id = p.empresa_id
    where p.id = '00000000-0000-0000-0000-000000000001'
  );
begin
  if exists (
    select 1 from storage.objects
    where bucket_id = 'logos_empresas'
      and name like '%/logo_1700000000010.png'
  ) then
    raise exception 'FALHA: super-admin não removeu logo órfã da própria empresa';
  end if;

  delete from storage.objects
  where bucket_id = 'logos_empresas' and name = logo_ativa;
  if not exists (
    select 1 from storage.objects
    where bucket_id = 'logos_empresas' and name = logo_ativa
  ) then
    raise exception 'FALHA: Storage apagou a logo ainda vinculada à empresa';
  end if;

  begin
    insert into storage.objects(bucket_id, name, metadata) values (
      'logos_empresas',
      current_setting('test.empresa_b_id') || '/logo_1700000000011.png',
      '{"mimetype":"image/png","size":512}'::jsonb
    );
    raise exception 'FALHA: super-admin gravou logo em outra empresa';
  exception when insufficient_privilege then null;
  end;
end $$;

select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000002',true);
select public.atualizar_meu_perfil(
  'Admin B',
  'Tecnologia da Informação',
  '+55 (11) 98888-0002',
  null,
  'sistema',
  true,
  false
);

do $$ begin
  begin
    perform public.atualizar_empresa(
      'Teste B', 'Teste B Serviços Ltda', '11.222.333/0001-81', null,
      'b@test.invalid', '+55 (11) 4000-0002', 'empresa-b.test', '',
      '20040-020', 'Rua da Assembleia', '200', null, 'Centro',
      'Rio de Janeiro', 'RJ'
    );
    raise exception 'FALHA: CNPJ duplicado foi aceito';
  exception when unique_violation then null;
  end;
end $$;

select public.atualizar_empresa(
  'Teste B',
  'Teste B Serviços Ltda',
  '11.444.777/0001-61',
  null,
  'b@test.invalid',
  '+55 (11) 4000-0002',
  'https://empresa-b.test',
  '',
  '20040-020',
  'Rua da Assembleia',
  '200',
  null,
  'Centro',
  'Rio de Janeiro',
  'RJ'
);

reset role;
do $$ begin
  if not exists (
    select 1
    from storage.buckets b
    where b.id = 'avatares'
      and b.public = false
      and b.file_size_limit = 2097152
      and b.allowed_mime_types @> array[
        'image/jpeg', 'image/png', 'image/webp'
      ]::text[]
      and cardinality(b.allowed_mime_types) = 3
  ) then
    raise exception 'FALHA: bucket privado de avatares está incorreto';
  end if;

  if not exists (
    select 1
    from storage.buckets b
    where b.id = 'logos_empresas'
      and b.public = false
      and b.file_size_limit = 2097152
      and b.allowed_mime_types @> array[
        'image/jpeg', 'image/png', 'image/webp'
      ]::text[]
      and cardinality(b.allowed_mime_types) = 3
  ) then
    raise exception 'FALHA: bucket privado de logos está incorreto';
  end if;

  if has_function_privilege(
      'authenticated',
      'public.obter_dashboard_sem_onboarding(integer)',
      'EXECUTE'
    )
    or has_function_privilege(
      'authenticated',
      'public.revisar_membro_sem_onboarding(uuid,text,text,text[])',
      'EXECUTE'
    )
    or has_function_privilege(
      'authenticated',
      'public.obter_resumo_empresa_sem_onboarding()',
      'EXECUTE'
    )
    or has_function_privilege(
      'authenticated',
      'public.atualizar_empresa_sem_onboarding(text,text,text)',
      'EXECUTE'
    ) then
    raise exception 'FALHA: RPC interna permite contornar o onboarding';
  end if;
end $$;

insert into storage.objects(bucket_id, name, metadata) values
(
  'avatares',
  '00000000-0000-0000-0000-000000000001/avatar_1700000000000.png',
  '{"mimetype":"image/png","size":1024}'::jsonb
),
(
  'avatares',
  '00000000-0000-0000-0000-000000000001/avatar_1700000000001.webp',
  '{"mimetype":"image/webp","size":2048}'::jsonb
),
(
  'avatares',
  '00000000-0000-0000-0000-000000000002/avatar_1700000000000.jpg',
  '{"mimetype":"image/jpeg","size":1024}'::jsonb
);

set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000001',true);
do $$
declare
  resultado jsonb;
begin
  if (
    select count(*)
    from storage.objects o
    where o.bucket_id = 'avatares'
  ) <> 2 then
    raise exception 'FALHA: usuário visualizou avatar de outro perfil';
  end if;

  resultado := public.definir_foto_perfil(
    '00000000-0000-0000-0000-000000000001/avatar_1700000000000.png'
  );
  if resultado->>'foto_caminho'
      <> '00000000-0000-0000-0000-000000000001/avatar_1700000000000.png'
    or resultado->>'foto_anterior_caminho' is not null then
    raise exception 'FALHA: primeira foto não foi vinculada';
  end if;

  resultado := public.definir_foto_perfil(
    '00000000-0000-0000-0000-000000000001/avatar_1700000000001.webp'
  );
  if resultado->>'foto_anterior_caminho'
      <> '00000000-0000-0000-0000-000000000001/avatar_1700000000000.png'
    or resultado->>'foto_caminho'
      <> '00000000-0000-0000-0000-000000000001/avatar_1700000000001.webp' then
    raise exception 'FALHA: substituição atômica da foto está incorreta';
  end if;

  begin
    perform public.definir_foto_perfil(
      '00000000-0000-0000-0000-000000000002/avatar_1700000000000.jpg'
    );
    raise exception 'FALHA: perfil vinculou foto de outro usuário';
  exception when invalid_parameter_value then null;
  end;

  resultado := public.definir_foto_perfil(null);
  if resultado->>'foto_anterior_caminho'
      <> '00000000-0000-0000-0000-000000000001/avatar_1700000000001.webp'
    or resultado->'foto_caminho' <> 'null'::jsonb then
    raise exception 'FALHA: remoção da foto não restaurou o avatar padrão';
  end if;
end $$;

select public.revisar_membro(
  '00000000-0000-0000-0000-000000000003', 'ativo', 'tecnico',
  array['hardware', 'software', 'hardware']
);

select public.revisar_membro(
  '00000000-0000-0000-0000-000000000004', 'ativo', 'tecnico',
  array['hardware']
);

select public.revisar_membro(
  '00000000-0000-0000-0000-000000000005', 'ativo', 'requerente'
);

do $$ begin
  if (
    select count(*) from public.tecnicos_areas
    where tecnico_id = '00000000-0000-0000-0000-000000000003'
  ) <> 2 then
    raise exception 'FALHA: áreas repetidas não foram normalizadas';
  end if;
  if not exists (
    select 1 from public.tecnicos_areas
    where tecnico_id = '00000000-0000-0000-0000-000000000003'
      and area_codigo = 'hardware'
  ) or not exists (
    select 1 from public.tecnicos_areas
    where tecnico_id = '00000000-0000-0000-0000-000000000003'
      and area_codigo = 'software'
  ) then
    raise exception 'FALHA: técnico não recebeu múltiplas áreas';
  end if;

  begin
    perform public.revisar_membro(
      '00000000-0000-0000-0000-000000000003', 'ativo', 'tecnico',
      '{}'::text[]
    );
    raise exception 'FALHA: técnico ativo ficou sem área';
  exception when invalid_parameter_value then null;
  end;

  begin
    perform public.revisar_membro(
      '00000000-0000-0000-0000-000000000003', 'ativo', 'tecnico',
      array['area_inexistente']
    );
    raise exception 'FALHA: área inexistente foi aceita';
  exception when invalid_parameter_value then null;
  end;
end $$;

select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000003',true);
do $$ begin
  begin
    perform public.obter_resumo_empresa();
    raise exception 'FALHA: técnico consultou dados administrativos da empresa';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.atualizar_empresa(
      'Teste A', 'Teste A Tecnologia Ltda', '11.222.333/0001-81', null,
      'a@test.invalid', '+55 (11) 4000-0001', null, '', '01001-000',
      'Praça da Sé', '100', null, 'Sé', 'São Paulo', 'SP'
    );
    raise exception 'FALHA: técnico alterou dados administrativos da empresa';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.definir_logo_empresa(null);
    raise exception 'FALHA: técnico removeu a logo da empresa';
  exception when insufficient_privilege then null;
  end;
  begin
    perform e.cnpj
    from public.empresas e
    join public.perfis p on p.empresa_id = e.id
    where p.id = '00000000-0000-0000-0000-000000000003';
    raise exception 'FALHA: técnico leu dados fiscais diretamente';
  exception when insufficient_privilege then null;
  end;
  begin
    insert into storage.objects(bucket_id, name, metadata)
    select 'logos_empresas', p.empresa_id::text || '/logo_1700000000012.png',
      '{"mimetype":"image/png","size":512}'::jsonb
    from public.perfis p
    where p.id = '00000000-0000-0000-0000-000000000003';
    raise exception 'FALHA: técnico enviou logo para a empresa';
  exception when insufficient_privilege then null;
  end;
end $$;

-- O quarto argumento opcional preserva as áreas ao bloquear e reativar.
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000001',true);
select public.revisar_membro(
  '00000000-0000-0000-0000-000000000003', 'bloqueado', 'tecnico'
);
select public.revisar_membro(
  '00000000-0000-0000-0000-000000000003', 'ativo', 'tecnico'
);

do $$ begin
  if (
    select count(*) from public.tecnicos_areas
    where tecnico_id = '00000000-0000-0000-0000-000000000003'
  ) <> 2 then
    raise exception 'FALHA: bloqueio removeu áreas do técnico';
  end if;
end $$;

reset role;
insert into public.chamados(
  empresa_id, requerente_id, titulo, descricao, categoria
)
select empresa_id, id, 'Computador sem energia', 'Chamado da área de hardware',
  'hardware'
from public.perfis
where id = '00000000-0000-0000-0000-000000000001';

insert into public.chamados(
  empresa_id, requerente_id, titulo, descricao, categoria
)
select empresa_id, id, 'Falha de software', 'Chamado da área de software',
  'software'
from public.perfis
where id = '00000000-0000-0000-0000-000000000001';

set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000005',true);
insert into public.chamados(
  empresa_id, requerente_id, titulo, descricao
)
select empresa_id, id, 'VPN indisponível', 'Falha de acesso à rede corporativa'
from public.perfis
where id = '00000000-0000-0000-0000-000000000005';

do $$
declare
  painel jsonb := public.obter_dashboard(30);
begin
  if painel #>> '{perfil,papel}' is distinct from 'requerente'
    or coalesce((painel #>> '{metricas,0,valor}')::integer, -1) <> 1 then
    raise exception 'FALHA: dashboard do requerente não respeitou a autoria';
  end if;
end $$;

select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000001',true);
insert into public.mensagens_chamado(chamado_id, autor_id, conteudo)
select id, '00000000-0000-0000-0000-000000000001', 'Informação do requerente'
from public.chamados where titulo = 'Computador sem energia';

-- A primeira resposta de um super-admin em um chamado de outro requerente
-- também deve atribuir o atendimento e expor o responsável nos detalhes.
insert into public.mensagens_chamado(chamado_id, autor_id, conteudo)
select id, '00000000-0000-0000-0000-000000000001',
  'Primeira análise do super-admin'
from public.chamados where titulo = 'VPN indisponível';

do $$
declare
  detalhes jsonb := public.obter_detalhes_chamado(
    (select id from public.chamados where titulo = 'VPN indisponível')
  );
begin
  if coalesce(jsonb_array_length(detalhes->'tecnicos'), -1) <> 1
    or detalhes #>> '{tecnicos,0,id}'
      is distinct from '00000000-0000-0000-0000-000000000001'
    or detalhes #>> '{tecnicos,0,nome_completo}' is distinct from 'Admin A'
    or detalhes #>> '{tecnicos,0,papel}' is distinct from 'super_admin' then
    raise exception 'FALHA: primeira interação do super-admin não atribuiu o chamado';
  end if;
  if not exists (
    select 1 from public.chamados
    where titulo = 'VPN indisponível' and estado = 'em_andamento'
  ) then
    raise exception 'FALHA: interação do super-admin não iniciou o atendimento';
  end if;
end $$;

do $$ begin
  if not exists (
    select 1 from public.chamados
    where titulo = 'Computador sem energia' and estado = 'novo'
  ) then
    raise exception 'FALHA: requerente iniciou o atendimento do próprio chamado';
  end if;
end $$;

select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000003',true);
do $$ begin
  if (select count(*) from public.listar_fila_chamados()) <> 2 then
    raise exception 'FALHA: fila técnica não reuniu as múltiplas áreas';
  end if;
  if (
    select count(*)
    from public.listar_fila_chamados_filtrada('aguardando_atribuicao')
  ) <> 2
    or exists (
      select 1
      from public.listar_fila_chamados_filtrada('atribuidos_a_mim')
    ) then
    raise exception 'FALHA: filtros iniciais da fila técnica estão incorretos';
  end if;
  if (select count(*) from public.listar_fila_chamados_detalhada()) <> 2
    or exists (
      select 1
      from public.listar_fila_chamados_detalhada() f
      where f.requerente_nome is distinct from 'Admin A'
        or f.requerente_departamento
          is distinct from 'Tecnologia da Informação'
    ) then
    raise exception 'FALHA: fila detalhada não retornou requerente e departamento';
  end if;
end $$;

do $$
declare
  painel jsonb := public.obter_dashboard(30);
begin
  if painel #>> '{perfil,papel}' is distinct from 'tecnico'
    or coalesce(jsonb_array_length(painel #> '{perfil,areas}'), -1) <> 2
    or coalesce((painel #>> '{metricas,0,valor}')::integer, -1) <> 2 then
    raise exception 'FALHA: dashboard técnico não respeitou suas áreas';
  end if;
  if coalesce(jsonb_array_length(painel->'por_estado'), -1) <> 4
    or not exists (
      select 1
      from jsonb_array_elements(painel->'por_estado') item
      where item->>'estado' = 'em_andamento'
        and coalesce((item->>'total')::integer, -1) = 0
    ) then
    raise exception 'FALHA: dashboard não exibiu Em andamento com total zero';
  end if;
  begin
    perform public.obter_dashboard(15);
    raise exception 'FALHA: dashboard aceitou período inválido';
  exception when invalid_parameter_value then null;
  end;
end $$;

insert into public.mensagens_chamado(chamado_id, autor_id, conteudo)
select id, '00000000-0000-0000-0000-000000000003', 'Análise do técnico A'
from public.chamados where titulo = 'Computador sem energia';

do $$
declare
  detalhes jsonb := public.obter_detalhes_chamado(
    (select id from public.chamados where titulo = 'Computador sem energia')
  );
begin
  if coalesce(jsonb_array_length(detalhes->'tecnicos'), -1) <> 1
    or detalhes #>> '{tecnicos,0,id}'
      is distinct from '00000000-0000-0000-0000-000000000003'
    or detalhes #>> '{tecnicos,0,nome_completo}'
      is distinct from 'Técnico A'
    or detalhes #>> '{tecnicos,0,papel}' is distinct from 'tecnico' then
    raise exception 'FALHA: primeira interação do técnico não atribuiu o chamado';
  end if;
  if not exists (
    select 1 from public.chamados
    where titulo = 'Computador sem energia' and estado = 'em_andamento'
  ) then
    raise exception 'FALHA: interação do técnico não iniciou o atendimento';
  end if;
end $$;

insert into public.mensagens_chamado(chamado_id, autor_id, conteudo)
select id, '00000000-0000-0000-0000-000000000003',
  'Análise de software do técnico A'
from public.chamados where titulo = 'Falha de software';

do $$ begin
  if (
    select count(*)
    from public.listar_tecnicos_chamado(
      (select id from public.chamados where titulo = 'Falha de software')
    )
  ) <> 1 then
    raise exception 'FALHA: responsáveis da segunda área não foram listados';
  end if;
  if (
    select count(*)
    from public.listar_fila_chamados_filtrada('atribuidos_a_mim')
  ) <> 2
    or exists (
      select 1
      from public.listar_fila_chamados_filtrada('aguardando_atribuicao')
    ) then
    raise exception 'FALHA: chamados assumidos não migraram entre os filtros';
  end if;
end $$;

select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000004',true);
do $$ begin
  if (select count(*) from public.listar_fila_chamados()) <> 1 then
    raise exception 'FALHA: técnico visualizou área não atribuída';
  end if;
  if exists (
    select 1
    from public.listar_fila_chamados_filtrada('atribuidos_a_mim')
  ) or exists (
    select 1
    from public.listar_fila_chamados_filtrada('aguardando_atribuicao')
  ) then
    raise exception 'FALHA: filtro ignorou atribuição realizada por outro técnico';
  end if;
end $$;

insert into public.mensagens_chamado(chamado_id, autor_id, conteudo)
select id, '00000000-0000-0000-0000-000000000004', 'Análise do técnico B'
from public.chamados where titulo = 'Computador sem energia';

do $$ begin
  if (
    select count(*)
    from public.listar_fila_chamados_filtrada('atribuidos_a_mim')
  ) <> 1 then
    raise exception 'FALHA: interação não levou o chamado para Meus atendimentos';
  end if;
end $$;

reset role;
do $$ begin
  if (
    select count(*)
    from public.chamados_tecnicos ct
    join public.chamados c on c.id = ct.chamado_id
    where c.titulo = 'Computador sem energia'
  ) <> 2 then
    raise exception 'FALHA: chamado não recebeu múltiplos técnicos';
  end if;
end $$;

set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000004',true);
do $$ begin
  begin
    perform public.propor_solucao_chamado(
      (select id from public.chamados where titulo = 'Computador sem energia'),
      'Tentativa de solução sem previsão registrada.'
    );
    raise exception 'FALHA: solução foi proposta sem previsão';
  exception when invalid_parameter_value then null;
  end;

  begin
    perform public.definir_previsao_solucao(
      (select id from public.chamados where titulo = 'Falha de software'),
      now() + interval '2 days'
    );
    raise exception 'FALHA: técnico definiu previsão fora da sua área';
  exception when insufficient_privilege then null;
  end;

  begin
    perform public.definir_previsao_solucao(
      (select id from public.chamados where titulo = 'Computador sem energia'),
      now() - interval '1 hour'
    );
    raise exception 'FALHA: previsão no passado foi aceita';
  exception when invalid_parameter_value then null;
  end;
end $$;

select public.definir_previsao_solucao(
  (select id from public.chamados where titulo = 'Computador sem energia'),
  now() + interval '2 days'
);
select public.definir_previsao_solucao(
  (select id from public.chamados where titulo = 'Computador sem energia'),
  now() + interval '3 days'
);

do $$
declare
  detalhes jsonb := public.obter_detalhes_chamado(
    (select id from public.chamados where titulo = 'Computador sem energia')
  );
begin
  if detalhes #>> '{chamado,previsao_solucao_em}' is null
    or coalesce(jsonb_array_length(detalhes->'historico_previsoes'), -1) <> 2
    or detalhes #>> '{historico_previsoes,0,definido_por_nome}'
      is distinct from 'Técnico B'
    or detalhes #>> '{historico_previsoes,1,previsao_anterior}'
      is not null then
    raise exception 'FALHA: previsão atual ou histórico estão incorretos';
  end if;
end $$;

select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000001',true);
do $$
declare
  detalhes jsonb := public.obter_detalhes_chamado(
    (select id from public.chamados where titulo = 'Computador sem energia')
  );
begin
  if detalhes #>> '{chamado,previsao_solucao_em}' is null
    or coalesce(jsonb_array_length(detalhes->'historico_previsoes'), -1) <> 2
    or detalhes #>> '{requerente,departamento}'
      is distinct from 'Tecnologia da Informação' then
    raise exception 'FALHA: requerente não recebeu a previsão e o histórico';
  end if;

  begin
    perform public.definir_previsao_solucao(
      (select id from public.chamados where titulo = 'Computador sem energia'),
      now() + interval '4 days'
    );
    raise exception 'FALHA: requerente alterou a previsão do chamado';
  exception when insufficient_privilege then null;
  end;
end $$;

select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000004',true);
select public.propor_solucao_chamado(
  (select id from public.chamados where titulo = 'Computador sem energia'),
  'O componente de energia foi substituído e o equipamento voltou a ligar.'
);

do $$ begin
  if not exists (
    select 1 from public.chamados
    where titulo = 'Computador sem energia'
      and estado = 'solucionado'
  ) then
    raise exception 'FALHA: solução não aguardou aprovação';
  end if;

  begin
    perform public.definir_previsao_solucao(
      (select id from public.chamados where titulo = 'Computador sem energia'),
      now() + interval '4 days'
    );
    raise exception 'FALHA: chamado solucionado aceitou nova previsão';
  exception when invalid_parameter_value then null;
  end;
end $$;

select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000001',true);
select public.avaliar_solucao_chamado(
  (select id from public.chamados where titulo = 'Computador sem energia'),
  false,
  'O equipamento voltou a desligar durante o teste.'
);

do $$ begin
  if not exists (
    select 1 from public.chamados
    where titulo = 'Computador sem energia' and estado = 'em_andamento'
  ) then
    raise exception 'FALHA: recusa não devolveu o chamado ao andamento';
  end if;
end $$;

select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000004',true);
select public.propor_solucao_chamado(
  (select id from public.chamados where titulo = 'Computador sem energia'),
  'A fonte foi substituída definitivamente e validada em teste prolongado.'
);

select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000001',true);
select public.avaliar_solucao_chamado(
  (select id from public.chamados where titulo = 'Computador sem energia'),
  true,
  null
);

do $$ begin
  if not exists (
    select 1 from public.chamados
    where titulo = 'Computador sem energia'
      and estado = 'encerrado'
      and resolvido_por = 'tecnico'
  ) then
    raise exception 'FALHA: aprovação não encerrou o chamado';
  end if;

  begin
    insert into public.mensagens_chamado(chamado_id, autor_id, conteudo)
    select id, '00000000-0000-0000-0000-000000000001',
      'Mensagem indevida após encerramento'
    from public.chamados where titulo = 'Computador sem energia';
    raise exception 'FALHA: chamado resolvido aceitou nova interação';
  exception when insufficient_privilege then null;
  end;
end $$;

select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000004',true);
do $$ begin
  if (
    select count(*)
    from public.listar_fila_chamados_filtrada('encerrados_por_mim')
  ) <> 1
    or exists (
      select 1
      from public.listar_fila_chamados_filtrada('atribuidos_a_mim')
      where titulo = 'Computador sem energia'
    ) then
    raise exception 'FALHA: chamado encerrado não migrou para o histórico técnico';
  end if;
end $$;

reset role;
do $$ begin
  if not exists (
    select 1
    from public.chamados c
    where c.titulo = 'Computador sem energia'
      and public.obter_palavras_chave_chamado(c.id)
        @> array['computador', 'energia']
  ) then
    raise exception 'FALHA: palavras-chave não foram extraídas do título';
  end if;
  if not exists (
    select 1
    from public.chamados_palavras_chave cp
    join public.chamados c on c.id = cp.chamado_id
    join public.palavras_chave p on p.id = cp.palavra_chave_id
    where c.titulo = 'Computador sem energia' and p.termo = 'energia'
  ) then
    raise exception 'FALHA: palavras-chave não foram normalizadas';
  end if;
end $$;

insert into public.chamados(
  empresa_id,
  requerente_id,
  titulo,
  descricao,
  categoria,
  estado,
  resolvido_por,
  resolvido_em
)
select
  p.empresa_id,
  p.id,
  candidato.titulo,
  'Caso resolvido usado para testar a consulta paginada',
  'hardware',
  'encerrado',
  'tecnico',
  now() - candidato.antiguidade
from public.perfis p
cross join (
  values
    ('Computador desliga sozinho', interval '1 hour'),
    ('Energia instável no computador', interval '2 hours'),
    ('Computador trava ao iniciar', interval '3 hours'),
    ('Monitor apagado permanentemente', interval '4 hours')
) as candidato(titulo, antiguidade)
where p.id = '00000000-0000-0000-0000-000000000001';

-- Um técnico com várias áreas também recebe casos de outra área quando os
-- termos do título forem próximos (computador/computadores).
insert into public.chamados(
  empresa_id,
  requerente_id,
  titulo,
  descricao,
  categoria,
  estado,
  resolvido_por,
  resolvido_em
)
select empresa_id, id, 'Computadores reiniciam após atualização',
  'Caso resolvido da área de software com palavra semelhante',
  'software', 'encerrado', 'tecnico', now() - interval '5 hours'
from public.perfis
where id = '00000000-0000-0000-0000-000000000001';

-- Um título igual em outra empresa nunca pode entrar na busca.
insert into public.chamados(
  id,
  empresa_id,
  requerente_id,
  titulo,
  descricao,
  categoria,
  estado,
  resolvido_por,
  resolvido_em,
  criado_em
)
select '10000000-0000-0000-0000-000000000001', empresa_id, id,
  'Computador reiniciando sem energia',
  'Caso privado de outra empresa', 'hardware', 'encerrado', 'tecnico',
  now() - interval '100 days', now() - interval '100 days'
from public.perfis
where id = '00000000-0000-0000-0000-000000000002';

insert into public.chamados(
  empresa_id, requerente_id, titulo, descricao, categoria
)
select empresa_id, id, 'Computador reiniciando sem energia',
  'Novo chamado para consultar casos semelhantes', 'hardware'
from public.perfis
where id = '00000000-0000-0000-0000-000000000001';

set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000004',true);
do $$
declare
  chamado_alvo_id uuid := (
    select id from public.chamados
    where titulo = 'Computador reiniciando sem energia'
  );
  chamado_fallback_id uuid := (
    select id from public.chamados
    where titulo = 'Monitor apagado permanentemente'
  );
  pagina_um uuid[];
  pagina_dois uuid[];
begin
  select coalesce(array_agg(item.id), '{}'::uuid[])
  into pagina_um
  from public.buscar_chamados_semelhantes(chamado_alvo_id, 3, 0) item;

  select coalesce(array_agg(item.id), '{}'::uuid[])
  into pagina_dois
  from public.buscar_chamados_semelhantes(chamado_alvo_id, 3, 3) item;

  if cardinality(pagina_um) <> 3 or cardinality(pagina_dois) <> 2 then
    raise exception 'FALHA: paginação de semelhantes não retornou lotes de até três';
  end if;
  if exists (
    select 1
    from unnest(pagina_um) primeira(id)
    join unnest(pagina_dois) segunda(id) using (id)
  ) then
    raise exception 'FALHA: paginação repetiu chamados semelhantes';
  end if;
  if exists (
    select 1
    from unnest(pagina_um || pagina_dois) item(id)
    where public.obter_detalhes_chamado(item.id) #>> '{chamado,id}'
      is distinct from item.id::text
  ) then
    raise exception 'FALHA: resultado semelhante não abriu os detalhes do chamado';
  end if;
  if chamado_fallback_id is null
    or (chamado_fallback_id = any(pagina_dois)) is not true then
    raise exception 'FALHA: chamado da mesma área sem palavra exata não apareceu como fallback';
  end if;
  if (
    select count(*)
    from public.buscar_chamados_semelhantes(chamado_alvo_id, 10, 0)
  ) <> 5 then
    raise exception 'FALHA: consulta de semelhantes omitiu chamados acessíveis';
  end if;
end $$;

select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000003',true);
do $$
declare
  chamado_alvo_id uuid := (
    select id from public.chamados
    where titulo = 'Computador reiniciando sem energia'
      and requerente_id = '00000000-0000-0000-0000-000000000001'
  );
  candidato_software_id uuid := (
    select id from public.chamados
    where titulo = 'Computadores reiniciam após atualização'
  );
  candidato_outra_empresa_id uuid :=
    '10000000-0000-0000-0000-000000000001';
begin
  if candidato_software_id is null or not exists (
    select 1
    from public.buscar_chamados_semelhantes(chamado_alvo_id, 10, 0) item
    where item.id = candidato_software_id
      and item.categoria = 'software'
      and item.palavras_em_comum > 0
  ) then
    raise exception 'FALHA: técnico não recebeu semelhante de outra área autorizada';
  end if;

  if candidato_outra_empresa_id is null or exists (
    select 1
    from public.buscar_chamados_semelhantes(chamado_alvo_id, 10, 0) item
    where item.id = candidato_outra_empresa_id
  ) then
    raise exception 'FALHA: busca de semelhantes misturou empresas';
  end if;
end $$;

reset role;
insert into public.chamados(
  empresa_id, requerente_id, titulo, descricao, categoria
)
select empresa_id, id, 'Teste de colaboração interna',
  'Chamado descartável para validar notas e sugestões', 'hardware'
from public.perfis
where id = '00000000-0000-0000-0000-000000000005';

insert into public.complementos_chamado(
  chamado_id, autor_id, conteudo
)
select c.id, c.requerente_id, 'A falha continuou após reiniciar o equipamento.'
from public.chamados c
where c.titulo = 'Teste de colaboração interna';

set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000004',true);
select public.registrar_nota_interna_chamado(
  (select id from public.chamados where titulo = 'Teste de colaboração interna'),
  'Consulta interna: tabela equipamentos sem atualização desde 09:30.'
);

do $$
declare
  chamado_alvo_id uuid := (
    select id from public.chamados where titulo = 'Teste de colaboração interna'
  );
  detalhes jsonb := public.obter_detalhes_chamado(chamado_alvo_id);
  contexto jsonb := public.preparar_contexto_sugestoes_ia(chamado_alvo_id);
begin
  if coalesce(jsonb_array_length(detalhes->'notas_internas'), -1) <> 1
    or detalhes #>> '{notas_internas,0,conteudo}'
      not like 'Consulta interna:%'
    or coalesce(jsonb_array_length(detalhes->'complementos'), -1) <> 1 then
    raise exception 'FALHA: técnico não recebeu notas e complementos separados';
  end if;
  if contexto #>> '{notas_internas,0,conteudo}' not like 'Consulta interna:%'
    or contexto #>> '{complementos,0,conteudo}'
      not like 'A falha continuou%' then
    raise exception 'FALHA: contexto da IA omitiu o histórico completo';
  end if;
  if not exists (
    select 1
    from public.chamados_tecnicos ct
    where ct.chamado_id = chamado_alvo_id
      and ct.tecnico_id = '00000000-0000-0000-0000-000000000004'
  ) then
    raise exception 'FALHA: nota interna não atribuiu o técnico';
  end if;
end $$;

reset role;
set local role service_role;
select public.registrar_sugestoes_ia_chamado(
  (select id from public.chamados where titulo = 'Teste de colaboração interna'),
  '00000000-0000-0000-0000-000000000004',
  array[
    'Validar os logs do equipamento no horário exato da falha.',
    'Comparar a configuração com outro equipamento corporativo funcional.'
  ],
  'modelo-teste',
  10,
  20
);

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000004',true);
do $$
declare
  detalhes jsonb := public.obter_detalhes_chamado(
    (select id from public.chamados where titulo = 'Teste de colaboração interna')
  );
begin
  if coalesce(
      jsonb_array_length(detalhes->'sugestoes_ia_adicionais'), -1
    ) <> 1 then
    raise exception 'FALHA: técnico não recebeu sugestões adicionais da IA';
  end if;
end $$;

select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000005',true);
do $$
declare
  chamado_alvo_id uuid := (
    select id from public.chamados where titulo = 'Teste de colaboração interna'
  );
  detalhes jsonb := public.obter_detalhes_chamado(chamado_alvo_id);
begin
  if coalesce(jsonb_array_length(detalhes->'complementos'), -1) <> 1
    or coalesce(jsonb_array_length(detalhes->'notas_internas'), -1) <> 0
    or coalesce(
      jsonb_array_length(detalhes->'sugestoes_ia_adicionais'), -1
    ) <> 0
    or exists (
      select 1
      from public.notas_internas_chamado n
      where n.chamado_id = chamado_alvo_id
    ) then
    raise exception 'FALHA: requerente recebeu conteúdo técnico interno';
  end if;

  begin
    perform public.registrar_nota_interna_chamado(
      chamado_alvo_id,
      'Nota indevida do requerente'
    );
    raise exception 'FALHA: requerente criou nota interna';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.preparar_contexto_sugestoes_ia(chamado_alvo_id);
    raise exception 'FALHA: requerente solicitou sugestões técnicas';
  exception when insufficient_privilege then null;
  end;
end $$;

reset role;
delete from public.chamados
where titulo = 'Teste de colaboração interna';
delete from public.chamados
where id = '10000000-0000-0000-0000-000000000001';

set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000001',true);

-- Projetos são administrados pelo super-admin e ficam visíveis somente aos
-- técnicos participantes. A área do técnico é validada também no banco.
select set_config(
  'test.projeto_id',
  public.salvar_projeto(
    'Implantação do ERP',
    'Implantação do sistema corporativo para a equipe de operações.',
    'software',
    current_date,
    current_date + 30,
    array[
      '00000000-0000-0000-0000-000000000001'::uuid,
      '00000000-0000-0000-0000-000000000003'::uuid
    ]
  )::text,
  true
);

do $$ begin
  if (select count(*) from public.listar_projetos()) <> 1
    or not exists (
      select 1
      from public.listar_participantes_projeto_elegiveis('software') p
      where p.id = '00000000-0000-0000-0000-000000000003'
    )
    or exists (
      select 1
      from public.listar_participantes_projeto_elegiveis('software') p
      where p.id = '00000000-0000-0000-0000-000000000004'
    ) then
    raise exception 'FALHA: participantes elegíveis do projeto estão incorretos';
  end if;

  begin
    perform public.salvar_projeto(
      'Projeto com técnico incompatível',
      'Este vínculo deve ser recusado pela validação transacional.',
      'software',
      current_date,
      current_date + 15,
      array['00000000-0000-0000-0000-000000000004'::uuid]
    );
    raise exception 'FALHA: técnico de outra área foi vinculado ao projeto';
  exception when invalid_parameter_value then null;
  end;
end $$;

select set_config(
  'test.projeto_tarefa_id',
  public.criar_tarefa_projeto(
    current_setting('test.projeto_id')::uuid,
    'Configurar ambiente de homologação',
    'Preparar o servidor e validar as dependências da aplicação.',
    now() + interval '2 days',
    array[
      '00000000-0000-0000-0000-000000000001'::uuid,
      '00000000-0000-0000-0000-000000000003'::uuid
    ]
  )::text,
  true
);

do $$ begin
  if (select count(*) from public.projetos_tarefas) <> 1
    or not exists (
      select 1
      from public.projetos_tarefas pt
      where pt.id = current_setting('test.projeto_tarefa_id')::uuid
        and pt.etapa = 'a_fazer'
        and pt.prazo_em is not null
    ) then
    raise exception 'FALHA: super-admin não criou a tarefa inicial do projeto';
  end if;

  if (select count(*) from public.projetos_tarefas_responsaveis ptr
      where ptr.tarefa_id = current_setting('test.projeto_tarefa_id')::uuid) <> 2
    or not exists (
      select 1 from public.listar_tarefas_projeto(
        current_setting('test.projeto_id')::uuid
      ) tarefa
      where tarefa.id = current_setting('test.projeto_tarefa_id')::uuid
        and tarefa.criador_nome is not null
        and jsonb_array_length(tarefa.responsaveis) = 2
        and jsonb_array_length(tarefa.historico) >= 3
    ) then
    raise exception 'FALHA: detalhes iniciais da tarefa não foram registrados';
  end if;

  begin
    perform public.encerrar_projeto(current_setting('test.projeto_id')::uuid);
    raise exception 'FALHA: projeto com tarefa pendente foi encerrado';
  exception when check_violation then null;
  end;

  begin
    perform public.mover_tarefa_projeto(
      current_setting('test.projeto_tarefa_id')::uuid,
      'etapa_inexistente'
    );
    raise exception 'FALHA: etapa inválida de tarefa foi aceita';
  exception when invalid_parameter_value then null;
  end;
end $$;

select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000003',true);
do $$ begin
  if (select count(*) from public.listar_projetos()) <> 1
    or (select count(*) from public.projetos) <> 1
    or (select count(*) from public.projetos_participantes) <> 2
    or exists (
      select 1
      from public.listar_projetos() projeto
      cross join lateral jsonb_array_elements(projeto.participantes)
        as participante(item)
      where participante.item->'email' <> 'null'::jsonb
    ) then
    raise exception 'FALHA: técnico participante não consultou seu projeto';
  end if;

  perform public.mover_tarefa_projeto(
    current_setting('test.projeto_tarefa_id')::uuid,
    'em_andamento'
  );
  if not exists (
    select 1
    from public.projetos_tarefas pt
    where pt.id = current_setting('test.projeto_tarefa_id')::uuid
      and pt.etapa = 'em_andamento'
  ) then
    raise exception 'FALHA: movimentação da tarefa não foi persistida';
  end if;

  perform public.atualizar_planejamento_tarefa(
    current_setting('test.projeto_tarefa_id')::uuid,
    now() + interval '3 days',
    array['00000000-0000-0000-0000-000000000003'::uuid]
  );
  if (select count(*) from public.projetos_tarefas_responsaveis ptr
      where ptr.tarefa_id = current_setting('test.projeto_tarefa_id')::uuid) <> 1
    or not exists (
      select 1 from public.projetos_tarefas_historico h
      where h.tarefa_id = current_setting('test.projeto_tarefa_id')::uuid
        and h.tipo = 'prazo'
    )
    or not exists (
      select 1 from public.projetos_tarefas_historico h
      where h.tarefa_id = current_setting('test.projeto_tarefa_id')::uuid
        and h.tipo = 'responsavel_removido'
    ) then
    raise exception 'FALHA: planejamento e histórico da tarefa não foram atualizados';
  end if;

  perform set_config(
    'test.projeto_tarefa_2_id',
    public.criar_tarefa_projeto(
      current_setting('test.projeto_id')::uuid,
      'Validar integração do projeto',
      null,
      null,
      array['00000000-0000-0000-0000-000000000003'::uuid]
    )::text,
    true
  );
  if (select count(*) from public.projetos_tarefas) <> 2 then
    raise exception 'FALHA: técnico participante não criou tarefa no projeto';
  end if;

  begin
    perform public.encerrar_projeto(current_setting('test.projeto_id')::uuid);
    raise exception 'FALHA: técnico encerrou o projeto';
  exception when insufficient_privilege then null;
  end;

  begin
    perform public.salvar_projeto(
      'Alteração indevida',
      'O técnico não pode editar o projeto.',
      'software',
      current_date,
      current_date + 10,
      '{}'::uuid[],
      current_setting('test.projeto_id')::uuid
    );
    raise exception 'FALHA: técnico alterou o projeto';
  exception when insufficient_privilege then null;
  end;
end $$;

select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000004',true);
do $$ begin
  if exists (select 1 from public.listar_projetos())
    or exists (select 1 from public.projetos)
    or exists (select 1 from public.projetos_participantes)
    or exists (select 1 from public.projetos_tarefas) then
    raise exception 'FALHA: técnico não participante consultou o projeto';
  end if;
  begin
    perform public.criar_tarefa_projeto(
      current_setting('test.projeto_id')::uuid,
      'Tarefa indevida',
      null
    );
    raise exception 'FALHA: técnico não participante criou tarefa';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.mover_tarefa_projeto(
      current_setting('test.projeto_tarefa_id')::uuid,
      'concluida'
    );
    raise exception 'FALHA: técnico não participante moveu tarefa';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.atualizar_planejamento_tarefa(
      current_setting('test.projeto_tarefa_id')::uuid,
      now() + interval '4 days',
      '{}'::uuid[]
    );
    raise exception 'FALHA: técnico não participante alterou planejamento';
  exception when insufficient_privilege then null;
  end;
end $$;

select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000005',true);
do $$ begin
  if exists (select 1 from public.projetos)
    or exists (select 1 from public.projetos_tarefas) then
    raise exception 'FALHA: requerente consultou projetos';
  end if;
  begin
    perform public.listar_projetos();
    raise exception 'FALHA: requerente acessou o módulo de projetos';
  exception when insufficient_privilege then null;
  end;
end $$;

select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000002',true);
do $$ begin
  if exists (select 1 from public.listar_projetos())
    or exists (select 1 from public.projetos)
    or exists (select 1 from public.projetos_tarefas) then
    raise exception 'FALHA: projeto vazou entre empresas';
  end if;
end $$;

-- Remover a área compatível revoga imediatamente projeto e tarefas, mesmo que
-- a antiga atribuição ainda exista. A área é restaurada para os testes finais.
reset role;
delete from public.tecnicos_areas
where tecnico_id = '00000000-0000-0000-0000-000000000003'
  and area_codigo = 'software';

set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000003',true);
do $$ begin
  if exists (select 1 from public.listar_projetos())
    or exists (select 1 from public.projetos_tarefas) then
    raise exception 'FALHA: técnico sem área compatível manteve acesso ao projeto';
  end if;
end $$;

reset role;
insert into public.tecnicos_areas(tecnico_id, area_codigo)
values ('00000000-0000-0000-0000-000000000003', 'software');

set local role authenticated;

select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000001',true);

-- O encerramento é exclusivo do super-admin, exige todas as tarefas concluídas
-- e torna projeto, quadro, planejamento e participantes somente leitura.
select public.mover_tarefa_projeto(
  current_setting('test.projeto_tarefa_id')::uuid,
  'concluida'
);
select public.mover_tarefa_projeto(
  current_setting('test.projeto_tarefa_2_id')::uuid,
  'concluida'
);
select public.encerrar_projeto(current_setting('test.projeto_id')::uuid);

do $$ begin
  if not exists (
    select 1 from public.projetos pr
    where pr.id = current_setting('test.projeto_id')::uuid
      and pr.estado = 'encerrado'
      and pr.encerrado_por = '00000000-0000-0000-0000-000000000001'
      and pr.encerrado_em is not null
  ) then
    raise exception 'FALHA: encerramento do projeto não foi registrado';
  end if;

  begin
    perform public.criar_tarefa_projeto(
      current_setting('test.projeto_id')::uuid,
      'Tarefa após encerramento',
      null
    );
    raise exception 'FALHA: projeto encerrado aceitou nova tarefa';
  exception when invalid_parameter_value then null;
  end;
  begin
    perform public.mover_tarefa_projeto(
      current_setting('test.projeto_tarefa_id')::uuid,
      'em_andamento'
    );
    raise exception 'FALHA: projeto encerrado aceitou movimentação';
  exception when invalid_parameter_value then null;
  end;
  begin
    perform public.atualizar_planejamento_tarefa(
      current_setting('test.projeto_tarefa_id')::uuid,
      now() + interval '5 days',
      '{}'::uuid[]
    );
    raise exception 'FALHA: projeto encerrado aceitou planejamento';
  exception when invalid_parameter_value then null;
  end;
  begin
    perform public.salvar_projeto(
      'Implantação do ERP',
      'Implantação do sistema corporativo para a equipe de operações.',
      'software',
      current_date,
      current_date + 30,
      array[
        '00000000-0000-0000-0000-000000000001'::uuid,
        '00000000-0000-0000-0000-000000000003'::uuid
      ],
      current_setting('test.projeto_id')::uuid
    );
    raise exception 'FALHA: projeto encerrado aceitou alteração';
  exception when invalid_parameter_value then null;
  end;
end $$;

-- O super-admin pode promover outro membro.
select public.revisar_membro(
  '00000000-0000-0000-0000-000000000003', 'ativo', 'super_admin'
);
do $$ begin
  if not exists (select 1 from public.perfis where
    id = '00000000-0000-0000-0000-000000000003'
    and papel = 'super_admin' and estado = 'ativo') then
    raise exception 'FALHA: promoção a super-admin';
  end if;
  if exists (
    select 1 from public.tecnicos_areas
    where tecnico_id = '00000000-0000-0000-0000-000000000003'
  ) then
    raise exception 'FALHA: promoção manteve áreas técnicas indevidas';
  end if;
end $$;

-- A segunda empresa tem um único super-admin, que não pode rebaixar a si mesmo.
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000002',true);
do $$ begin
  begin
    perform public.revisar_membro(
      '00000000-0000-0000-0000-000000000002', 'ativo', 'requerente'
    );
    raise exception 'FALHA: empresa ficou sem super-admin';
  exception when check_violation then null;
  end;

  if coalesce(
      jsonb_array_length(public.obter_dashboard(30)->'recentes'), -1
    ) <> 1
    or public.obter_dashboard(30) #>> '{recentes,0,titulo}'
      is distinct from 'Chamado privado' then
    raise exception 'FALHA: dashboard misturou dados de outras empresas';
  end if;
end $$;

select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000003',true);
do $$ begin
  if (select count(*) from public.chamados) <> 10 then
    raise exception 'FALHA: super-admin não acessou a própria empresa';
  end if;
  if public.obter_dashboard(90) #>> '{perfil,papel}'
      is distinct from 'super_admin'
    or coalesce(
      jsonb_array_length(public.obter_dashboard(90)->'metricas'), -1
    ) <> 5 then
    raise exception 'FALHA: dashboard do super-admin está incompleto';
  end if;
end $$;

reset role;
do $$ begin
  if exists (
    select 1 from public.chamados
    where estado not in ('novo', 'em_andamento', 'solucionado', 'encerrado')
  ) then
    raise exception 'FALHA: chamado permaneceu com estado fora do ciclo oficial';
  end if;

  begin
    update public.chamados
    set estado = 'resolvido'
    where titulo = 'Chamado privado';
    raise exception 'FALHA: estado legado foi aceito pelo banco';
  exception when check_violation then null;
  end;
end $$;
rollback;
