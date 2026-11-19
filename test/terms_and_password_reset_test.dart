import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onsupport/core/legal/terms_of_use.dart';
import 'package:onsupport/main.dart';
import 'package:onsupport/screens/legal/terms_of_use_screen.dart';
import 'package:onsupport/screens/login/forgot_password_screen.dart';
import 'package:onsupport/screens/register/register_company_screen.dart';
import 'package:onsupport/screens/register/register_user_screen.dart';

Future<void> _openTermsLink(WidgetTester tester) async {
  final richText = find.byWidgetPredicate(
    (widget) =>
        widget is RichText &&
        widget.text.toPlainText().contains('Termos de Uso'),
  );
  var opened = false;
  tester.widget<RichText>(richText).text.visitChildren((span) {
    if (span is TextSpan && span.text == 'Termos de Uso') {
      (span.recognizer! as TapGestureRecognizer).onTap!();
      opened = true;
      return false;
    }
    return true;
  });
  expect(opened, isTrue, reason: 'o link dos termos deve ser tocável');
  await tester.pumpAndSettle();
}

void main() {
  group('Termos de Uso', () {
    test('possuem versão e seções preenchidas', () {
      expect(TermsOfUse.version, isNotEmpty);
      expect(TermsOfUse.sections, isNotEmpty);
      for (final section in TermsOfUse.sections) {
        expect(section.title.trim(), isNotEmpty);
        expect(section.body.length, greaterThan(40));
      }
    });

    testWidgets('cadastro de usuário exige o aceite dos termos', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: RegisterUserScreen()));
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Maria Souza');
      await tester.enterText(fields.at(1), 'maria@empresa.com');
      await tester.enterText(fields.at(2), 'senha-segura');
      await tester.enterText(fields.at(3), 'ORG-TEST');
      await tester.ensureVisible(find.text('Criar conta'));
      await tester.tap(find.text('Criar conta'));
      await tester.pump();
      expect(
        find.text('Leia e aceite os Termos de Uso para continuar.'),
        findsOneWidget,
      );
    });

    testWidgets('cadastro de empresa exige o aceite dos termos', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: RegisterCompanyScreen()));
      await tester.ensureVisible(find.text('Criar organização'));
      await tester.tap(find.text('Criar organização'));
      await tester.pump();
      expect(
        find.text('Leia e aceite os Termos de Uso para continuar.'),
        findsOneWidget,
      );
    });

    testWidgets('"Li e concordo" abre os termos e marca o aceite', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: RegisterUserScreen()));
      expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);

      await _openTermsLink(tester);
      expect(find.byType(TermsOfUseScreen), findsOneWidget);
      expect(find.text(TermsOfUse.sections.first.title), findsOneWidget);

      await tester.tap(find.text('Li e concordo'));
      await tester.pumpAndSettle();
      expect(find.byType(TermsOfUseScreen), findsNothing);
      expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
    });
  });

  group('Recuperação de senha', () {
    testWidgets('"Esqueci a senha?" abre a recuperação com o e-mail digitado', (
      tester,
    ) async {
      await tester.pumpWidget(const OnSupportApp());
      await tester.enterText(find.byType(TextField).at(1), 'ana@empresa.com');
      await tester.tap(find.text('Esqueci a senha?'));
      await tester.pumpAndSettle();
      expect(find.byType(ForgotPasswordScreen), findsOneWidget);
      expect(find.text('Recuperar Senha'), findsOneWidget);
      expect(find.text('ana@empresa.com'), findsOneWidget);
    });

    testWidgets('valida o e-mail antes de enviar o código', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: ForgotPasswordScreen()));
      await tester.enterText(find.byType(TextField), 'email-invalido');
      await tester.tap(find.text('Enviar código'));
      await tester.pump();
      expect(find.text('Informe um e-mail válido.'), findsOneWidget);
    });

    testWidgets('sem Supabase configurado não avança para o código', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: ForgotPasswordScreen()));
      await tester.enterText(find.byType(TextField), 'ana@empresa.com');
      await tester.tap(find.text('Enviar código'));
      await tester.pump();
      expect(
        find.text('Configure o Supabase para acessar o sistema.'),
        findsOneWidget,
      );
      expect(find.text('Redefinir senha'), findsNothing);
    });
  });
}
