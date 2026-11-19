import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onsupport/main.dart';
import 'package:onsupport/screens/register/register_user_screen.dart';
import 'package:onsupport/screens/register/register_company_screen.dart';
import 'package:onsupport/screens/pending_access/pending_access_screen.dart';
import 'package:onsupport/screens/company/company_settings_screen.dart';
import 'package:onsupport/screens/dashboard/dashboard_screen.dart';
import 'package:onsupport/screens/users/user_management_screen.dart';
import 'package:onsupport/screens/tickets/tickets_screen.dart';
import 'package:onsupport/screens/tickets/ticket_detail_screen.dart';
import 'package:onsupport/screens/profile/profile_screen.dart';
import 'package:onsupport/screens/projects/projects_screen.dart';
import 'package:onsupport/core/constants/support_areas.dart';
import 'package:onsupport/core/models/project.dart';
import 'package:onsupport/screens/projects/project_form_screen.dart';
import 'package:onsupport/screens/projects/project_kanban_screen.dart';
import 'package:onsupport/widgets/app_bottom_nav_bar.dart';
import 'package:onsupport/widgets/app_notification.dart';
import 'package:onsupport/widgets/company_logo.dart';

void main() {
  test('Áreas técnicas possuem rótulos em português', () {
    expect(SupportAreas.values, hasLength(9));
    expect(SupportAreas.label('rede'), 'Redes');
    expect(SupportAreas.label('seguranca'), 'Segurança da Informação');
  });

  testWidgets('Login vazio não permite entrar', (tester) async {
    await tester.pumpWidget(const OnSupportApp());
    await tester.tap(find.text('Entrar'));
    await tester.pump();
    expect(
      find.text('Preencha código da empresa, e-mail e senha.'),
      findsOneWidget,
    );
    expect(find.text('Acesso ao Sistema'), findsOneWidget);
  });

  testWidgets('Código da empresa é obrigatório para todos os acessos', (
    tester,
  ) async {
    await tester.pumpWidget(const OnSupportApp());
    expect(find.text('Digite o código da empresa'), findsOneWidget);
    expect(find.textContaining('opcional'), findsNothing);
  });

  testWidgets('Login sem Supabase não libera administrador simulado', (
    tester,
  ) async {
    await tester.pumpWidget(const OnSupportApp());
    await tester.enterText(find.byType(TextField).at(0), 'ORG-TEST');
    await tester.enterText(find.byType(TextField).at(1), 'admin@example.com');
    await tester.enterText(find.byType(TextField).at(2), 'test-password');
    await tester.ensureVisible(find.text('Entrar'));
    await tester.tap(find.text('Entrar'));
    await tester.pump();
    expect(
      find.text('Configure o Supabase para acessar o sistema.'),
      findsOneWidget,
    );
    expect(find.text('Acesso ao Sistema'), findsOneWidget);
  });

  testWidgets('Smoke test da tela de Login', (WidgetTester tester) async {
    await tester.pumpWidget(const OnSupportApp());
    expect(find.text('Acesso ao Sistema'), findsOneWidget);
    expect(find.text('Entrar'), findsOneWidget);
  });

  testWidgets('Smoke test da tela de Cadastro de Usuário', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: RegisterUserScreen()));
    expect(
      find.text('Registro de Acesso ao Centro de Comando'),
      findsOneWidget,
    );
    expect(find.text('Criar conta'), findsOneWidget);
    expect(find.text('Requerente'), findsOneWidget);
    expect(find.text('Técnico'), findsOneWidget);
    expect(find.text('Super-admin'), findsNothing);
  });

  testWidgets('Smoke test da tela de Cadastro de Empresa', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: RegisterCompanyScreen()));
    expect(find.text('Cadastro de Empresa'), findsOneWidget);
    expect(find.text('Dados da organização'), findsOneWidget);
    expect(find.text('Dados do super-admin'), findsOneWidget);
    expect(find.text('Criar organização'), findsOneWidget);
    expect(find.textContaining('conta organizacional'), findsOneWidget);
  });

  testWidgets('Smoke test da tela de Acesso Pendente', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: PendingAccessScreen()));
    expect(find.text('Acesso Pendente'), findsOneWidget);
    expect(find.text('Verificar Status'), findsOneWidget);
    expect(find.text('Sistema bloqueado'), findsOneWidget);
  });

  testWidgets('Empresa não exibe dados fictícios sem configuração', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: CompanySettingsScreen()));
    expect(
      find.text('Configure o Supabase para carregar a empresa.'),
      findsOneWidget,
    );
    expect(find.text('CyberDyne Systems'), findsNothing);
    expect(find.byIcon(Icons.notifications_none_rounded), findsNothing);
  });

  testWidgets('Perfil não exibe usuário fictício sem configuração', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
    expect(
      find.text('Configure o Supabase para carregar o perfil.'),
      findsOneWidget,
    );
    expect(find.text('Marina Costa'), findsNothing);
    expect(find.byTooltip('Atualizar perfil'), findsNothing);
  });

  testWidgets('Smoke test da tela de Gestão de Usuários', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: UserManagementScreen()));
    expect(find.text('Gestão de Usuários'), findsOneWidget);
    expect(
      find.text('Configure o Supabase para carregar os usuários.'),
      findsOneWidget,
    );
  });

  testWidgets('Dashboard não usa métricas ou atividades demonstrativas', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: DashboardScreen(
          userRole: UserRole.technician,
          userName: 'Técnico de Teste',
        ),
      ),
    );

    expect(
      find.text('Configure o Supabase para carregar o dashboard.'),
      findsOneWidget,
    );
    expect(find.text('Carlos'), findsNothing);
    expect(find.text('Internet lenta no escritório'), findsNothing);
    expect(find.text('Dell Latitude 5420'), findsNothing);
  });

  testWidgets('Novo chamado inicia a triagem com IA', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: TicketsScreen()));
    await tester.tap(find.byIcon(Icons.add_rounded).first);
    await tester.pumpAndSettle();
    expect(find.text('OnSupport AI Assistant'), findsOneWidget);
    expect(
      find.textContaining('Descreva o seu problema de TI'),
      findsOneWidget,
    );
  });

  testWidgets('Fila não permite abrir um novo chamado', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: TicketsScreen(canAccessQueue: true, queueMode: true),
      ),
    );

    expect(find.text('Fila de Atendimento'), findsOneWidget);
    expect(find.text('Visão geral'), findsOneWidget);
    expect(find.text('Meus atendimentos'), findsOneWidget);
    expect(find.text('Disponíveis para atendimento'), findsOneWidget);
    expect(find.text('Encerrados por mim'), findsOneWidget);
    expect(find.text('Novo chamado'), findsNothing);
    expect(find.byIcon(Icons.add_rounded), findsNothing);
  });

  testWidgets('Detalhe do chamado não exibe dados demonstrativos', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: TicketDetailScreen(
          ticketId: '00000000-0000-0000-0000-000000000001',
        ),
      ),
    );

    expect(
      find.text('Configure o Supabase para carregar o chamado.'),
      findsOneWidget,
    );
    expect(find.text('Carlos Mendes'), findsNothing);
    expect(find.text('Dell Latitude 5420'), findsNothing);
  });

  testWidgets('Projetos não exibe dados fictícios sem configuração', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: ProjectsScreen(isAdmin: true, canAccessQueue: true),
      ),
    );

    expect(find.text('Projetos'), findsWidgets);
    expect(
      find.text('Configure o Supabase para carregar os projetos.'),
      findsOneWidget,
    );
    expect(find.text('Projeto demonstrativo'), findsNothing);
  });

  testWidgets('Técnico consulta projeto sem controles de edição', (
    tester,
  ) async {
    final project = ProjectItem(
      id: '10000000-0000-0000-0000-000000000001',
      description: 'Implantação do ERP',
      details: 'Projeto corporativo da área de sistemas.',
      areaCode: 'software',
      areaName: 'Sistemas e Software',
      startDate: DateTime(2026, 10, 1),
      endDate: DateTime(2026, 12, 15),
      createdAt: null,
      updatedAt: null,
      participants: [],
      canEdit: false,
    );
    await tester.pumpWidget(
      MaterialApp(home: ProjectFormScreen(isAdmin: false, project: project)),
    );

    expect(find.text('Consultar projeto'), findsOneWidget);
    expect(find.text('Implantação do ERP'), findsOneWidget);
    expect(find.text('Salvar alterações'), findsNothing);
    expect(find.text('Criar projeto'), findsNothing);
  });

  testWidgets('Acompanhamento identifica o projeto sem dados simulados', (
    tester,
  ) async {
    final project = ProjectItem(
      id: '10000000-0000-0000-0000-000000000001',
      description: 'Implantação do ERP',
      details: 'Projeto corporativo da área de sistemas.',
      areaCode: 'software',
      areaName: 'Sistemas e Software',
      startDate: DateTime(2026, 10, 1),
      endDate: DateTime(2026, 12, 15),
      createdAt: null,
      updatedAt: null,
      participants: const [],
      canEdit: false,
    );
    await tester.pumpWidget(
      MaterialApp(home: ProjectKanbanScreen(project: project)),
    );

    expect(find.text('Acompanhamento do projeto'), findsOneWidget);
    expect(find.text('Implantação do ERP'), findsOneWidget);
    expect(
      find.text('Configure o Supabase para carregar o quadro do projeto.'),
      findsOneWidget,
    );
    expect(find.text('Tarefa demonstrativa'), findsNothing);
  });

  testWidgets('Diálogo de tarefa fecha sem descartar controles antes da rota', (
    tester,
  ) async {
    final project = ProjectItem(
      id: '10000000-0000-0000-0000-000000000001',
      description: 'Implantação do ERP',
      details: 'Projeto corporativo da área de sistemas.',
      areaCode: 'software',
      areaName: 'Sistemas e Software',
      startDate: DateTime(2026, 10, 1),
      endDate: DateTime(2026, 12, 15),
      createdAt: null,
      updatedAt: null,
      participants: const [],
      canEdit: true,
    );
    await tester.pumpWidget(
      MaterialApp(home: ProjectKanbanScreen(project: project)),
    );

    await tester.tap(find.text('Nova tarefa'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).first,
      'Configurar ambiente',
    );
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Criar tarefa'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.widgetWithText(AlertDialog, 'Nova tarefa'), findsNothing);
  });

  testWidgets('Projeto encerrado mantém Kanban somente para consulta', (
    tester,
  ) async {
    final project = ProjectItem(
      id: '10000000-0000-0000-0000-000000000001',
      description: 'Projeto encerrado',
      details: 'Projeto concluído pela equipe.',
      areaCode: 'software',
      areaName: 'Sistemas e Software',
      startDate: DateTime(2026, 9, 1),
      endDate: DateTime(2026, 9, 30),
      createdAt: null,
      updatedAt: null,
      participants: const [],
      canEdit: false,
      status: ProjectStatus.closed,
      closedAt: DateTime(2026, 9, 30, 18),
      closedByName: 'Administrador',
    );
    await tester.pumpWidget(
      MaterialApp(home: ProjectKanbanScreen(project: project)),
    );

    expect(find.text('Encerrado'), findsOneWidget);
    expect(find.text('Nova tarefa'), findsNothing);
    expect(find.text('Encerrar projeto'), findsNothing);
  });

  testWidgets('Notificação aparece no canto inferior direito', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => AppNotification.success(
                  context,
                  'Configurações atualizadas.',
                ),
                child: const Text('SALVAR'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('SALVAR'));
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Configurações atualizadas.'), findsOneWidget);
    final notificationRect = tester.getRect(
      find.byKey(AppNotification.notificationKey),
    );
    expect(notificationRect.right, closeTo(784, 1));
    expect(notificationRect.bottom, closeTo(576, 1));

    await tester.tap(find.byTooltip('Fechar notificação'));
    await tester.pump();
  });

  testWidgets('Requerente nao visualiza a Fila', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(bottomNavigationBar: AppBottomNavBar())),
    );

    expect(find.text('Tickets'), findsOneWidget);
    expect(find.text('Perfil'), findsOneWidget);
    expect(find.text('Fila'), findsNothing);
    expect(find.text('Projetos'), findsNothing);
    expect(find.byIcon(Icons.grid_view_rounded), findsOneWidget);
    expect(find.byType(CompanyLogo), findsNothing);
  });

  testWidgets('Tecnico visualiza a Fila e a barra retorna indices fixos', (
    tester,
  ) async {
    int? selectedIndex;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: AppBottomNavBar(
            showQueueTab: true,
            showProjectsTab: true,
            onTap: (index) => selectedIndex = index,
          ),
        ),
      ),
    );

    expect(find.text('Fila'), findsOneWidget);
    expect(find.text('Projetos'), findsOneWidget);
    await tester.tap(find.text('Projetos'));
    await tester.pump();
    expect(selectedIndex, 5);
    await tester.tap(find.text('Perfil'));
    await tester.pump();
    expect(selectedIndex, 3);
  });
}
