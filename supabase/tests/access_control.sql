-- Execute depois de todas as migrações, em um banco Supabase descartável.
-- Todos os dados de teste são revertidos ao final.
begin;

insert into auth.users(id, email, raw_user_meta_data) values
('00000000-0000-0000-0000-000000000001', 'admin-a@test.invalid',
 '{"tipo_cadastro":"empresa","nome_empresa":"Teste A","email_corporativo":"a@test.invalid","nome_completo":"Admin A"}'),
('00000000-0000-0000-0000-000000000002', 'admin-b@test.invalid',
 '{"tipo_cadastro":"empresa","nome_empresa":"Teste B","email_corporativo":"b@test.invalid","nome_completo":"Admin B"}');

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

select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000001',true);
do $$ begin
  if (select count(*) from public.chamados) <> 1 then
    raise exception 'FALHA: acesso entre empresas';
  end if;
  begin
    perform public.revisar_membro(
      '00000000-0000-0000-0000-000000000002', 'bloqueado'
    );
    raise exception 'FALHA: alteração entre empresas';
  exception when insufficient_privilege then null;
  end;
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

-- O quarto argumento opcional preserva as áreas ao bloquear e reativar.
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
    where titulo = 'Computador sem energia' and estado = 'aberto'
  ) then
    raise exception 'FALHA: requerente iniciou o atendimento do próprio chamado';
  end if;
end $$;

select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000003',true);
do $$ begin
  if (select count(*) from public.listar_fila_chamados()) <> 2 then
    raise exception 'FALHA: fila técnica não reuniu as múltiplas áreas';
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
end $$;

select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000004',true);
do $$ begin
  if (select count(*) from public.listar_fila_chamados()) <> 1 then
    raise exception 'FALHA: técnico visualizou área não atribuída';
  end if;
end $$;

insert into public.mensagens_chamado(chamado_id, autor_id, conteudo)
select id, '00000000-0000-0000-0000-000000000004', 'Análise do técnico B'
from public.chamados where titulo = 'Computador sem energia';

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
select public.propor_solucao_chamado(
  (select id from public.chamados where titulo = 'Computador sem energia'),
  'O componente de energia foi substituído e o equipamento voltou a ligar.'
);

do $$ begin
  if not exists (
    select 1 from public.chamados
    where titulo = 'Computador sem energia'
      and estado = 'aguardando_aprovacao'
  ) then
    raise exception 'FALHA: solução não aguardou aprovação';
  end if;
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
      and estado = 'resolvido'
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
  'resolvido',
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
  'software', 'resolvido', 'tecnico', now() - interval '5 hours'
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
  'Caso privado de outra empresa', 'hardware', 'resolvido', 'tecnico',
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
delete from public.chamados
where id = '10000000-0000-0000-0000-000000000001';

set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000001',true);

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
rollback;
