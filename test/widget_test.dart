import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onsupport/main.dart';
import 'package:onsupport/screens/register/register_user_screen.dart';
import 'package:onsupport/screens/register/register_company_screen.dart';
import 'package:onsupport/screens/pending_access/pending_access_screen.dart';
import 'package:onsupport/screens/company/company_settings_screen.dart';
import 'package:onsupport/screens/users/user_management_screen.dart';

void main() {
  testWidgets('Smoke test da tela de Login', (WidgetTester tester) async {
    await tester.pumpWidget(const OnSupportApp());
    expect(find.text('Acesso ao Sistema'), findsOneWidget);
    expect(find.text('ENTRAR'), findsOneWidget);
  });

  testWidgets('Smoke test da tela de Cadastro de Usuário', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: RegisterUserScreen(),
      ),
    );
    expect(find.text('Registro de Acesso ao Centro de Comando'), findsOneWidget);
    expect(find.text('CRIAR CONTA'), findsOneWidget);
  });

  testWidgets('Smoke test da tela de Cadastro de Empresa', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: RegisterCompanyScreen(),
      ),
    );
    expect(find.text('Cadastro de Empresa'), findsOneWidget);
    expect(find.text('DADOS DA ORGANIZAÇÃO'), findsOneWidget);
    expect(find.text('DADOS DO SUPER-ADMIN'), findsOneWidget);
    expect(find.text('CRIAR ORGANIZAÇÃO'), findsOneWidget);
  });

  testWidgets('Smoke test da tela de Acesso Pendente', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: PendingAccessScreen(),
      ),
    );
    expect(find.text('Acesso Pendente'), findsOneWidget);
    expect(find.text('Verificar Status'), findsOneWidget);
    expect(find.text('SISTEMA BLOQUEADO'), findsOneWidget);
  });

  testWidgets('Smoke test da tela de Configurações da Empresa', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: CompanySettingsScreen(),
      ),
    );
    expect(find.text('Configurações da Empresa'), findsOneWidget);
    expect(find.text('Nova Corp Technologies'), findsOneWidget);
    expect(find.text('ORG-8842-X'), findsOneWidget);
    expect(find.text('Estatísticas da Rede'), findsOneWidget);
  });

  testWidgets('Smoke test da tela de Gestão de Usuários', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: UserManagementScreen(),
      ),
    );
    expect(find.text('Gestão de Usuários'), findsOneWidget);
    expect(find.text('AGUARDANDO APROVAÇÃO'), findsOneWidget);
    expect(find.text('Carlos Eduardo'), findsOneWidget);
    expect(find.text('Marina Costa'), findsOneWidget);
  });
}
