import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onsupport/main.dart';
import 'package:onsupport/screens/register/register_user_screen.dart';
import 'package:onsupport/screens/register/register_company_screen.dart';
import 'package:onsupport/screens/pending_access/pending_access_screen.dart';
import 'package:onsupport/screens/company/company_settings_screen.dart';
import 'package:onsupport/screens/users/user_management_screen.dart';
import 'package:onsupport/screens/tickets/tickets_screen.dart';
import 'package:onsupport/screens/profile/profile_screen.dart';
import 'package:onsupport/widgets/app_bottom_nav_bar.dart';
import 'package:onsupport/widgets/app_notification.dart';

void main() {
  testWidgets('Login vazio não permite entrar', (tester) async {
    await tester.pumpWidget(const OnSupportApp());
    await tester.tap(find.text('ENTRAR'));
    await tester.pump();
    expect(find.text('Preencha e-mail e senha.'), findsOneWidget);
    expect(find.text('Acesso ao Sistema'), findsOneWidget);
  });

  testWidgets('Login sem Supabase não libera administrador simulado', (
    tester,
  ) async {
    await tester.pumpWidget(const OnSupportApp());
    await tester.enterText(find.byType(TextField).at(0), 'ORG-TEST');
    await tester.enterText(find.byType(TextField).at(1), 'admin@example.com');
    await tester.enterText(find.byType(TextField).at(2), 'test-password');
    await tester.ensureVisible(find.text('ENTRAR'));
    await tester.tap(find.text('ENTRAR'));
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
    expect(find.text('ENTRAR'), findsOneWidget);
  });

  testWidgets('Smoke test da tela de Cadastro de Usuário', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: RegisterUserScreen()));
    expect(
      find.text('Registro de Acesso ao Centro de Comando'),
      findsOneWidget,
    );
    expect(find.text('CRIAR CONTA'), findsOneWidget);
    expect(find.text('Requerente'), findsOneWidget);
    expect(find.text('Técnico'), findsOneWidget);
    expect(find.text('Super-admin'), findsNothing);
  });

  testWidgets('Smoke test da tela de Cadastro de Empresa', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: RegisterCompanyScreen()));
    expect(find.text('Cadastro de Empresa'), findsOneWidget);
    expect(find.text('DADOS DA ORGANIZAÇÃO'), findsOneWidget);
    expect(find.text('DADOS DO SUPER-ADMIN'), findsOneWidget);
    expect(find.text('CRIAR ORGANIZAÇÃO'), findsOneWidget);
  });

  testWidgets('Smoke test da tela de Acesso Pendente', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: PendingAccessScreen()));
    expect(find.text('Acesso Pendente'), findsOneWidget);
    expect(find.text('Verificar Status'), findsOneWidget);
    expect(find.text('SISTEMA BLOQUEADO'), findsOneWidget);
  });

  testWidgets('Smoke test da tela de Configurações da Empresa', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: CompanySettingsScreen()));
    expect(find.text('Configurações da Empresa'), findsOneWidget);
    expect(
      find.text('Configure o Supabase para carregar a empresa.'),
      findsOneWidget,
    );
    expect(find.text('Estatísticas da Rede'), findsOneWidget);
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
    expect(find.text('Novo Chamado'), findsNothing);
    expect(find.byIcon(Icons.add_rounded), findsNothing);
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
            onTap: (index) => selectedIndex = index,
          ),
        ),
      ),
    );

    expect(find.text('Fila'), findsOneWidget);
    await tester.tap(find.text('Perfil'));
    await tester.pump();
    expect(selectedIndex, 3);
  });
}
