-- Execute depois das duas migrações, em um banco Supabase descartável.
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
  '00000000-0000-0000-0000-000000000003', 'ativo', 'tecnico'
);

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
end $$;

select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000003',true);
do $$ begin
  if (select count(*) from public.chamados) <> 1 then
    raise exception 'FALHA: técnico não acessou a própria empresa';
  end if;
end $$;

reset role;
rollback;
