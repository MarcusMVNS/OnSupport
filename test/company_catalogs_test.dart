import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onsupport/core/constants/support_areas.dart';
import 'package:onsupport/screens/company/company_catalogs_section.dart';

void main() {
  group('SupportAreas com áreas da empresa', () {
    tearDown(SupportAreas.clearCompanyAreas);

    test('exibe o nome de áreas próprias registradas', () {
      expect(SupportAreas.label('emp_abc123'), 'Área não definida');
      SupportAreas.registerAll([
        {'codigo': 'emp_abc123', 'nome': 'ERP Protheus'},
      ]);
      expect(SupportAreas.label('emp_abc123'), 'ERP Protheus');
      expect(SupportAreas.isStandard('emp_abc123'), isFalse);
    });

    test('não permite sobrescrever o nome das áreas padrão', () {
      SupportAreas.registerAll([
        {'codigo': 'rede', 'nome': 'Outro nome'},
      ]);
      expect(SupportAreas.label('rede'), 'Redes');
      expect(SupportAreas.isStandard('rede'), isTrue);
    });

    test('limpa as áreas próprias ao sair da conta', () {
      SupportAreas.registerAll([
        {'codigo': 'emp_x', 'nome': 'Área X'},
      ]);
      SupportAreas.clearCompanyAreas();
      expect(SupportAreas.label('emp_x'), 'Área não definida');
    });
  });

  group('Cadastros da tela de empresa', () {
    testWidgets('áreas não exibem dados fictícios sem Supabase', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: CompanyAreasCard()),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Áreas de atuação'), findsOneWidget);
      expect(
        find.text('Configure o Supabase para gerenciar as áreas.'),
        findsOneWidget,
      );
      final button = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(button.onPressed, isNull);
    });

    testWidgets('departamentos não exibem dados fictícios sem Supabase', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: CompanyDepartmentsCard()),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Departamentos'), findsOneWidget);
      expect(
        find.text('Configure o Supabase para gerenciar os departamentos.'),
        findsOneWidget,
      );
    });
  });
}
