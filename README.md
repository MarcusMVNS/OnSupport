# OnSupport

Aplicativo Flutter de suporte com back-end Supabase (PostgreSQL e Auth).

## Estado desta primeira etapa

- Login, cadastro de empresa/super-admin, cadastro público de requerente ou técnico, logout e consulta de aprovação conectados ao Supabase.
- Banco em português com empresas, perfis, chamados e mensagens; isolamento por empresa com Row Level Security (RLS).
- Serviços Dart para aprovar/bloquear usuários, listar/criar chamados, trocar mensagens e conduzir o fluxo de resolução.
- A gestão de usuários permite definir papel e várias áreas para cada técnico. A triagem de TI cria chamados categorizados, a fila reúne as áreas do técnico e as interações registram um ou mais responsáveis. O requerente decide se a solução encerra ou reabre o atendimento.
- O dashboard usa dados reais, períodos de 7, 30 ou 90 dias e indicadores próprios para requerente, técnico e super-admin.
- O banco usa um modelo snowflake para suporte: chamados apontam para áreas, áreas pertencem a domínios e as relações N:N de técnicos e palavras-chave ficam em tabelas associativas.
- A empresa possui cadastro institucional, fiscal, contato e endereço validados, além de logo privada. Super-admins concluem esses dados antes de acessar as funções administrativas.
- A visualização do chamado emite um comprovante público ou um relatório técnico em PDF A4, com prévia e impressão pela plataforma. O modelo técnico preserva a mesma autorização por empresa, papel e área usada no chamado.
- O módulo Projetos permite ao super-admin cadastrar períodos, áreas e participantes. Cada projeto possui um Kanban persistente com as etapas A fazer, Em andamento e Concluída; técnicos consultam e colaboram somente quando estão atribuídos e continuam atuando na área selecionada.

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
11. Execute `supabase/migrations/202609250002_perfil_onboarding_tema_avatar.sql`. Ela adiciona os dados obrigatórios do perfil, o bloqueio de onboarding no banco, as preferências de aparência e o bucket privado `avatares`. Contas existentes precisarão concluir o perfil no próximo acesso.
12. Execute `supabase/migrations/202609280001_remover_cargo_e_exibir_codigo_empresa.sql`. Ela remove cargo do perfil e faz o cadastro de empresa persistir o mesmo código mostrado ao super-admin antes do login.
13. Execute `supabase/migrations/202609280002_empresa_onboarding_logo.sql`. Ela amplia o cadastro institucional e fiscal da empresa, valida o endereço e contato, bloqueia as funções administrativas enquanto houver pendências e cria o bucket privado `logos_empresas`.
14. Durante os testes, execute `supabase/migrations/202609290001_cnpj_apenas_formato.sql`. Ela mantém o formato e a unicidade do CNPJ, mas desativa temporariamente a validação dos dígitos verificadores.
15. Execute `supabase/migrations/202609290002_nomes_inalteraveis.sql`. Ela torna o nome do usuário e o nome da empresa imutáveis e impede empresas com nomes equivalentes, desconsiderando maiúsculas, minúsculas e espaços externos.
16. Execute `supabase/migrations/202609290003_ciclo_vida_chamados.sql`. Ela converte os registros existentes e restringe os chamados aos estados Novo, Em andamento, Solucionado e Encerrado, atualizando fila, dashboard, triagem e fluxo de aprovação.
17. Execute `supabase/migrations/202609290004_previsao_e_fila.sql`. Ela inclui nome e departamento na fila protegida, completa os quatro status do dashboard e adiciona previsão de solução com histórico auditável.
18. Execute `supabase/migrations/202609290005_previsao_obrigatoria_e_filtros_fila.sql`. Ela exige a previsão antes da proposta de solução e divide a fila em visão geral, atendimentos atribuídos, chamados disponíveis e chamados encerrados pelo usuário.
19. Execute `supabase/migrations/202609290006_colaboracao_e_sugestoes_ia.sql`. Ela separa notas internas da conversa pública, registra complementos e anexos da triagem, preserva as orientações iniciais e cria o histórico protegido de sugestões adicionais da IA.
20. Execute `supabase/migrations/202609300001_modulo_projetos.sql`. Ela cria projetos e participantes, restringe a administração aos super-admins e permite ao técnico consultar somente os projetos atribuídos, com validação da área na interface e no banco.
21. Execute `supabase/migrations/202609300002_kanban_projetos.sql`. Ela cria as tarefas do projeto, o quadro Kanban persistente e as funções protegidas de criação e movimentação, revogando o acesso do técnico quando sua área deixar de ser compatível.
22. Execute `supabase/migrations/202610010001_projetos_detalhados.sql`. Ela adiciona responsáveis, previsão com data e hora, histórico de alterações e encerramento protegido dos projetos. O encerramento exige todas as tarefas concluídas e transforma o quadro em somente leitura.
22. Em Authentication, habilite login por e-mail e senha mínima de 8 caracteres. Durante o desenvolvimento, a confirmação pode ficar desativada; para produção, configure SMTP e reative-a.
23. Copie `config/supabase.example.json` para `config/supabase.json` e preencha URL e chave **publishable** do painel Connect. Nunca coloque `service_role` ou chave secreta no aplicativo. O arquivo local é ignorado pelo Git; a proteção depende de RLS, pois a chave pública é distribuída no app.
24. Publique novamente a Edge Function `triagem-ti` e configure `OPENAI_API_KEY`, ou use `TRIAGEM_MOCK=true` enquanto estiver testando sem consumo da API. A mesma função atende a triagem inicial e as duas sugestões adicionais solicitadas pela equipe.
25. Execute:

```powershell
flutter pub get
flutter run
```

O aplicativo carrega `config/supabase.json` como recurso local. `--dart-define-from-file=config/supabase.json` continua disponível como alternativa para builds automatizados.

No Windows, habilite **Modo de Desenvolvedor** se o Flutter informar que plugins precisam de symlinks. Builds Android e macOS incluem permissão de rede.

Sem configuração, as telas abrem para desenvolvimento, mas login e cadastro não liberam acesso simulado.

## Primeiro acesso

1. Use **Registrar Empresa e Admin** na tela de login. Ao concluir, copie o código exibido na tela de sucesso e confirme o e-mail recebido.
2. Entre como super-admin informando obrigatoriamente esse código. Primeiro conclua seu perfil e, em seguida, o cadastro institucional, fiscal, de contato e endereço da empresa. O restante do sistema será liberado após as duas validações.
3. Os demais usuários escolhem Requerente ou Técnico, cadastram-se com esse código, confirmam o e-mail e entram como `pendente`.
4. Na Gestão de Usuários, o super-admin aprova o membro. Quando o papel for Técnico, também define uma ou mais áreas de atuação antes da ativação.
5. O usuário consulta **Verificar Status** após a aprovação. No primeiro acesso ativo, ele precisa informar departamento e telefone antes de o dashboard ser liberado; o nome permanece o definido no cadastro.
6. Em **Perfil**, o usuário pode manter departamento, telefone e preferências, escolher a aparência Claro, Escuro ou Sistema e definir uma foto JPEG, PNG ou WebP de até 2 MB.
7. Em **Empresa**, o super-admin pode atualizar os dados, copiar o código organizacional e definir, substituir ou remover uma logo JPEG, PNG ou WebP de até 2 MB.
8. Em **Projetos**, o super-admin cadastra descrição, detalhamento, área, período e participantes. Ao abrir um projeto, super-admins e técnicos participantes podem criar tarefas e arrastá-las entre A fazer, Em andamento e Concluída.

## Regras do banco

- Uma conta pertence a uma empresa; e-mail identifica uma conta global do Supabase Auth.
- O nome completo do usuário e o nome da empresa são definidos no cadastro e não podem ser alterados. Nomes de empresa repetidos também são recusados quando diferem apenas por capitalização ou espaços externos.
- Registrar empresa cria empresa e super-admin na mesma transação do cadastro Auth. Cadastrar membro cria requerente ou técnico pendente. Ninguém pode solicitar privilégios de super-admin em uma empresa existente.
- O código da empresa é obrigatório no login de todos os papéis e precisa corresponder à empresa vinculada à conta. Ele também permite solicitar adesão, mas não libera dados nem aprova o usuário.
- Pendentes/bloqueados/rejeitados consultam apenas seu perfil e os dados básicos da própria empresa.
- Usuários ativos com cadastro incompleto continuam restritos ao próprio perfil. As telas escondem a navegação e as políticas e funções do banco recusam operações de chamados, fila, empresa e gestão até a conclusão.
- Super-admins com empresa incompleta ficam restritos à configuração da organização, mesmo que tentem chamar diretamente as funções protegidas. Técnicos e requerentes não são bloqueados por essa pendência administrativa.
- CNPJ, inscrição estadual, contato e endereço completos são consultados e alterados somente pelo super-admin via RPC protegida; os demais membros recebem apenas nome, código e identidade visual necessários à sessão.
- A foto do perfil fica no bucket privado `avatares`; cada conta acessa somente os objetos da própria pasta e o aplicativo usa URL assinada temporária para exibição.
- A logo fica no bucket privado `logos_empresas`; somente super-admins da organização podem alterá-la e os membros da própria empresa podem visualizá-la por URL assinada.
- Requerentes ativos veem seus próprios chamados. Técnicos veem seus chamados próprios na aba Tickets e os chamados de todas as suas áreas na Fila. Super-admins veem toda a empresa.
- Projetos pertencem a uma única empresa. Super-admins da empresa criam e editam seus projetos; técnicos consultam somente os projetos em que foram incluídos; requerentes não acessam o módulo.
- Um super-admin pode participar de qualquer projeto da própria empresa. Um técnico só pode ser atribuído quando uma de suas áreas de atuação corresponde à área do projeto; a RPC de salvamento valida todos os vínculos na mesma transação.
- Tarefas pertencem exclusivamente a um projeto e começam em `a_fazer`. Super-admins da empresa e técnicos participantes com área compatível podem criá-las, definir responsáveis e previsão, e movê-las para `em_andamento` ou `concluida`; o cliente não recebe permissão de escrita direta nas tabelas.
- O histórico registra criação, mudanças de etapa, previsão e responsáveis com autor e data/hora. Somente o super-admin pode encerrar um projeto, depois que todas as tarefas estiverem concluídas; projetos encerrados permanecem consultáveis e não aceitam alterações.
- A Fila separa os chamados em **Meus atendimentos**, **Disponíveis para atendimento** e **Encerrados por mim**, preservando também a **Visão geral** dos chamados ativos que o usuário técnico ou administrativo pode atender.
- Os chamados possuem somente quatro estados: `novo`, `em_andamento`, `solucionado` e `encerrado`. Mensagens exigem acesso ao chamado, autoria da sessão autenticada e um chamado ainda não encerrado.
- A primeira interação de um técnico em uma de suas áreas ou de um super-admin cria sua atribuição. Outros responsáveis habilitados também podem interagir e são adicionados sem remover os anteriores.
- A primeira resposta técnica move o chamado de `novo` para `em_andamento`. Uma proposta de solução muda o estado para `solucionado` enquanto aguarda a decisão do requerente.
- Mensagens públicas ficam na conversa compartilhada com o requerente. Notas técnicas usam tabela, função e política RLS próprias, são append-only e ficam visíveis somente para técnicos autorizados e super-admins da empresa.
- Quando a triagem não resolve o problema, o requerente pode incluir um complemento e até cinco anexos JPEG, PNG, WebP, PDF ou TXT de 5 MB cada. Os arquivos ficam em bucket privado e aparecem cronologicamente no chamado por URL assinada temporária.
- As duas orientações iniciais da IA permanecem visíveis dentro do chamado. A equipe pode solicitar lotes de duas sugestões adicionais baseadas no histórico público, complementos, notas internas e soluções anteriores; lotes repetidos são recusados e não são expostos ao requerente.
- Requerentes emitem somente o **Comprovante do Chamado**, formado por campos públicos explicitamente permitidos. Técnicos autorizados e super-admins também podem emitir o **Relatório Técnico de Atendimento**, que inclui o contexto técnico já disponível na tela, uma área em branco para observações presenciais e assinaturas. Os PDFs são gerados sob demanda, não são armazenados no banco e não criam histórico.
- Técnicos da área e super-admins podem informar uma previsão futura enquanto o chamado estiver Novo ou Em andamento. Cada alteração atribui o responsável, preserva o valor anterior no histórico e é apresentada ao requerente como estimativa, sem garantia de prazo. Uma solução só pode ser enviada depois que a previsão tiver sido registrada.
- Somente o requerente do chamado aceita ou recusa a solução. Aceitar encerra o chamado; recusar exige justificativa e o devolve para `em_andamento`.
- As palavras-chave são extraídas diretamente do título pelo PostgreSQL. A equipe técnica consulta chamados encerrados por proximidade dos termos, com a mesma categoria como alternativa, em lotes de três e sem consumo de tokens de IA.
- Somente super-admin ativo aprova, bloqueia, rejeita ou muda o papel de membros da mesma empresa via `revisar_membro`. É possível promover outros membros a super-admin e rebaixá-los, mas a empresa sempre precisa manter ao menos um super-admin ativo.
- Atualização direta de perfil, mudança de empresa, exclusões e alterações de autoria não são concedidas ao cliente.

## Modelo de dados normalizado

`chamados` é o fato operacional principal. A categoria continua usando um código estável para manter o contrato do Flutter e da Edge Function, mas agora possui chave estrangeira para `areas_suporte`. Cada área pertence a `dominios_suporte`, formando a ramificação snowflake.

- `dominios_suporte` → `areas_suporte` → `chamados` e `triagens_ia`.
- `perfis` ↔ `tecnicos_areas` ↔ `areas_suporte` permite várias áreas por técnico sem listas dentro do perfil.
- `chamados` ↔ `chamados_palavras_chave` ↔ `palavras_chave` mantém os termos do título normalizados e reutilizáveis na busca de casos semelhantes.
- `projetos` ↔ `projetos_participantes` ↔ `perfis` mantém as atribuições N:N dentro da empresa, enquanto `projetos.area_codigo` referencia `areas_suporte`.
- `projetos` → `projetos_tarefas` → `projetos_tarefas_responsaveis`/`projetos_tarefas_historico` mantém o Kanban isolado por empresa e projeto; etapas, planejamento e encerramento são persistidos por RPCs protegidas e a leitura usa a mesma autorização do projeto.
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
