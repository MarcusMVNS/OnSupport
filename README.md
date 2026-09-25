# OnSupport

Aplicativo Flutter de suporte com back-end Supabase (PostgreSQL e Auth).

## Estado desta primeira etapa

- Login, cadastro de empresa/super-admin, cadastro público de requerente ou técnico, logout e consulta de aprovação conectados ao Supabase.
- Banco em português com empresas, perfis, chamados e mensagens; isolamento por empresa com Row Level Security (RLS).
- Serviços Dart para aprovar/bloquear usuários, listar/criar chamados, alterar status e trocar mensagens.
- A gestão de usuários lista membros reais e permite aprovar, recusar, bloquear, reativar e alterar o papel. Perfil, empresa e a listagem/criação de chamados também usam o Supabase. Dashboard, detalhes do chamado e chat ainda exibem dados demonstrativos. IA e retomada automática de sessão ainda não foram implementadas.

## Configuração

1. Crie um projeto Supabase. No SQL Editor, execute integralmente `supabase/migrations/202609230001_initial_schema.sql` em um projeto novo, uma única vez. Para projetos existentes, revise a migração antes de aplicar; usuários Auth anteriores não recebem perfil automaticamente.
2. Execute `supabase/migrations/202609240001_schema_em_portugues.sql` uma única vez. Ela preserva os registros e converte tabelas, colunas, funções, políticas e valores para português. Se a primeira migração já foi aplicada, execute somente esta segunda agora.
3. Execute `supabase/migrations/202609240002_gestao_de_papeis.sql` uma única vez. Ela adiciona o e-mail aos perfis e permite que super-admins alterem qualquer membro entre Requerente, Técnico e Super-admin, preservando ao menos um super-admin ativo por empresa.
4. Execute `supabase/migrations/202609240003_perfil_e_empresa.sql` uma única vez. Ela adiciona telefone e preferências ao perfil, descrição à empresa e funções protegidas para consultar métricas e editar a organização.
5. Em Authentication, habilite login por e-mail e senha mínima de 8 caracteres. Durante o desenvolvimento, a confirmação pode ficar desativada; para produção, configure SMTP e reative-a.
6. Copie `config/supabase.example.json` para `config/supabase.json` e preencha URL e chave **publishable** do painel Connect. Nunca coloque `service_role` ou chave secreta no aplicativo. O arquivo local é ignorado pelo Git; a proteção depende de RLS, pois a chave pública é distribuída no app.
7. Execute:

```powershell
flutter pub get
flutter run
```

O aplicativo carrega `config/supabase.json` como recurso local. `--dart-define-from-file=config/supabase.json` continua disponível como alternativa para builds automatizados.

No Windows, habilite **Modo de Desenvolvedor** se o Flutter informar que plugins precisam de symlinks. Builds Android e macOS incluem permissão de rede.

Sem configuração, as telas abrem para desenvolvimento, mas login e cadastro não liberam acesso simulado.

## Primeiro acesso

1. Use **Registrar Empresa e Admin** na tela de login, registre a empresa e confirme o e-mail recebido.
2. Entre como super-admin deixando o código da empresa vazio. O aplicativo exibirá o código para copiar e compartilhar com a equipe. Se informado, o código precisa corresponder à empresa.
3. Os demais usuários escolhem Requerente ou Técnico, cadastram-se com esse código, confirmam o e-mail e entram como `pendente`.
4. A tela de gestão ainda é demonstrativa. Para testar a aprovação, use uma sessão autenticada de super-admin e `OnSupportRepository.reviewMember(memberId: id, status: 'ativo')`. Alternativamente, no SQL Editor de desenvolvimento, atualize explicitamente o perfil de teste em `public.perfis` para `estado = 'ativo'`. O SQL Editor tem privilégios administrativos e não valida as permissões do aplicativo.
5. O usuário consulta **Verificar Status** para acessar o dashboard após aprovação.

## Regras do banco

- Uma conta pertence a uma empresa; e-mail identifica uma conta global do Supabase Auth.
- Registrar empresa cria empresa e super-admin na mesma transação do cadastro Auth. Cadastrar membro cria requerente ou técnico pendente. Ninguém pode solicitar privilégios de super-admin em uma empresa existente.
- Código da empresa permite solicitar adesão, mas não libera dados nem aprova o usuário.
- Pendentes/bloqueados/rejeitados consultam apenas seu perfil e os dados básicos da própria empresa.
- Requerentes ativos veem seus próprios chamados; técnicos e super-admins ativos veem os da empresa.
- Somente técnicos e super-admins alteram o estado de chamados. Mensagens exigem acesso ao chamado e autoria da sessão autenticada.
- Somente super-admin ativo aprova, bloqueia, rejeita ou muda o papel de membros da mesma empresa via `revisar_membro`. É possível promover outros membros a super-admin e rebaixá-los, mas a empresa sempre precisa manter ao menos um super-admin ativo.
- Atualização direta de perfil, mudança de empresa, exclusões e alterações de autoria não são concedidas ao cliente.

## Verificação

```powershell
flutter analyze --no-pub
flutter test --no-pub
```

`supabase/tests/access_control.sql` contém verificações transacionais de isolamento e autorização. Execute após a migração, como `postgres`, em uma instância Supabase de teste sem dados. Os fixtures são revertidos por `ROLLBACK`. Exemplo com psql e conexão de teste configurada em `PGHOST`, `PGUSER`, `PGPASSWORD` e `PGDATABASE`:

```powershell
psql -v ON_ERROR_STOP=1 -f supabase/tests/access_control.sql
```

Os testes SQL precisam de uma instância real; a análise Dart não valida políticas do PostgreSQL.

Referências oficiais: [Flutter e Supabase](https://supabase.com/docs/guides/getting-started/quickstarts/flutter), [Row Level Security](https://supabase.com/docs/guides/database/postgres/row-level-security).
