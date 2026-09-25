# OnSupport

Aplicativo Flutter de suporte com back-end Supabase (PostgreSQL e Auth).

## Estado desta primeira etapa

- Login, cadastro de empresa/super-admin, cadastro público de requerente ou técnico, logout e consulta de aprovação conectados ao Supabase.
- Banco em português com empresas, perfis, chamados e mensagens; isolamento por empresa com Row Level Security (RLS).
- Serviços Dart para aprovar/bloquear usuários, listar/criar chamados, trocar mensagens e conduzir o fluxo de resolução.
- A gestão de usuários permite definir papel e várias áreas para cada técnico. A triagem de TI cria chamados categorizados, a fila reúne as áreas do técnico e as interações registram um ou mais responsáveis. O requerente decide se a solução encerra ou reabre o atendimento.
- O dashboard usa dados reais, períodos de 7, 30 ou 90 dias e indicadores próprios para requerente, técnico e super-admin.
- O banco usa um modelo snowflake para suporte: chamados apontam para áreas, áreas pertencem a domínios e as relações N:N de técnicos e palavras-chave ficam em tabelas associativas.

## Configuração

1. Crie um projeto Supabase. No SQL Editor, execute integralmente `supabase/migrations/202609230001_initial_schema.sql` em um projeto novo, uma única vez. Para projetos existentes, revise a migração antes de aplicar; usuários Auth anteriores não recebem perfil automaticamente.
2. Execute `supabase/migrations/202609240001_schema_em_portugues.sql` uma única vez. Ela preserva os registros e converte tabelas, colunas, funções, políticas e valores para português. Se a primeira migração já foi aplicada, execute somente esta segunda agora.
3. Execute `supabase/migrations/202609240002_gestao_de_papeis.sql` uma única vez. Ela adiciona o e-mail aos perfis e permite que super-admins alterem qualquer membro entre Requerente, Técnico e Super-admin, preservando ao menos um super-admin ativo por empresa.
4. Execute `supabase/migrations/202609240003_perfil_e_empresa.sql` uma única vez. Ela adiciona telefone e preferências ao perfil, descrição à empresa e funções protegidas para consultar métricas e editar a organização.
5. Execute `supabase/migrations/202609240004_triagem_ia.sql` e `supabase/migrations/202609240005_fluxo_triagem_ia.sql`, nessa ordem, para criar a triagem e o fluxo protegido de abertura de chamados.
6. Execute `supabase/migrations/202609240006_areas_e_atribuicoes.sql`. Ela adiciona áreas de atuação, filtra a fila por categoria e atribui automaticamente os técnicos que interagem no chamado.
7. Execute `supabase/migrations/202609240007_fluxo_de_resolucao.sql`. Ela adiciona palavras-chave aos chamados, conversa real, propostas de solução, aprovação ou recusa do requerente e a busca de casos semelhantes.
8. Execute `supabase/migrations/202609240008_palavras_chave_do_titulo.sql`. Ela recalcula os chamados existentes e mantém até cinco palavras-chave extraídas diretamente do título em toda criação ou alteração futura.
9. Execute `supabase/migrations/202609240009_snowflake_multi_area_dashboard.sql`. Ela migra a área singular para a relação N:N de técnicos e áreas, cria a hierarquia domínio → área, normaliza as palavras-chave e disponibiliza o dashboard protegido por papel e empresa. Execute-a somente depois da migração 008.
10. Execute `supabase/migrations/202609250001_atribuicao_e_paginacao_semelhantes.sql`. Ela corrige a atribuição na primeira interação de técnicos e super-admins, recupera responsáveis de interações anteriores e pagina os chamados semelhantes em lotes de três.
11. Em Authentication, habilite login por e-mail e senha mínima de 8 caracteres. Durante o desenvolvimento, a confirmação pode ficar desativada; para produção, configure SMTP e reative-a.
12. Copie `config/supabase.example.json` para `config/supabase.json` e preencha URL e chave **publishable** do painel Connect. Nunca coloque `service_role` ou chave secreta no aplicativo. O arquivo local é ignorado pelo Git; a proteção depende de RLS, pois a chave pública é distribuída no app.
13. Publique a Edge Function `triagem-ti` e configure `OPENAI_API_KEY`, ou use `TRIAGEM_MOCK=true` enquanto estiver testando sem consumo da API.
14. Execute:

```powershell
flutter pub get
flutter run
```

O aplicativo carrega `config/supabase.json` como recurso local. `--dart-define-from-file=config/supabase.json` continua disponível como alternativa para builds automatizados.

No Windows, habilite **Modo de Desenvolvedor** se o Flutter informar que plugins precisam de symlinks. Builds Android e macOS incluem permissão de rede.

Sem configuração, as telas abrem para desenvolvimento, mas login e cadastro não liberam acesso simulado.

## Primeiro acesso

1. Use **Registrar Empresa e Admin** na tela de login, registre a empresa e confirme o e-mail recebido.
2. Entre como super-admin informando obrigatoriamente o código recebido no cadastro. Depois do acesso, o código pode ser consultado e copiado na aba **Empresa**.
3. Os demais usuários escolhem Requerente ou Técnico, cadastram-se com esse código, confirmam o e-mail e entram como `pendente`.
4. Na Gestão de Usuários, o super-admin aprova o membro. Quando o papel for Técnico, também define uma ou mais áreas de atuação antes da ativação.
5. O usuário consulta **Verificar Status** para acessar o dashboard após aprovação.

## Regras do banco

- Uma conta pertence a uma empresa; e-mail identifica uma conta global do Supabase Auth.
- Registrar empresa cria empresa e super-admin na mesma transação do cadastro Auth. Cadastrar membro cria requerente ou técnico pendente. Ninguém pode solicitar privilégios de super-admin em uma empresa existente.
- O código da empresa é obrigatório no login de todos os papéis e precisa corresponder à empresa vinculada à conta. Ele também permite solicitar adesão, mas não libera dados nem aprova o usuário.
- Pendentes/bloqueados/rejeitados consultam apenas seu perfil e os dados básicos da própria empresa.
- Requerentes ativos veem seus próprios chamados. Técnicos veem seus chamados próprios na aba Tickets e os chamados de todas as suas áreas na Fila. Super-admins veem toda a empresa.
- Os estados dos chamados mudam somente pelas funções protegidas do fluxo. Mensagens exigem acesso ao chamado, autoria da sessão autenticada e um chamado ainda não resolvido.
- A primeira interação de um técnico em uma de suas áreas ou de um super-admin cria sua atribuição. Outros responsáveis habilitados também podem interagir e são adicionados sem remover os anteriores.
- A primeira resposta técnica move o chamado para `em_andamento`. Uma proposta de solução muda o estado para `aguardando_aprovacao`.
- Somente o requerente do chamado aceita ou recusa a solução. Aceitar encerra o chamado; recusar exige justificativa e o devolve para `em_andamento`.
- As palavras-chave são extraídas diretamente do título pelo PostgreSQL. A equipe técnica consulta chamados resolvidos por proximidade dos termos, com a mesma categoria como alternativa, em lotes de três e sem consumo de tokens de IA.
- Somente super-admin ativo aprova, bloqueia, rejeita ou muda o papel de membros da mesma empresa via `revisar_membro`. É possível promover outros membros a super-admin e rebaixá-los, mas a empresa sempre precisa manter ao menos um super-admin ativo.
- Atualização direta de perfil, mudança de empresa, exclusões e alterações de autoria não são concedidas ao cliente.

## Modelo de dados normalizado

`chamados` é o fato operacional principal. A categoria continua usando um código estável para manter o contrato do Flutter e da Edge Function, mas agora possui chave estrangeira para `areas_suporte`. Cada área pertence a `dominios_suporte`, formando a ramificação snowflake.

- `dominios_suporte` → `areas_suporte` → `chamados` e `triagens_ia`.
- `perfis` ↔ `tecnicos_areas` ↔ `areas_suporte` permite várias áreas por técnico sem listas dentro do perfil.
- `chamados` ↔ `chamados_palavras_chave` ↔ `palavras_chave` mantém os termos do título normalizados e reutilizáveis na busca de casos semelhantes.
- `obter_dashboard(periodo_dias)` deriva empresa, usuário e papel da sessão autenticada; o cliente não informa esse escopo.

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
