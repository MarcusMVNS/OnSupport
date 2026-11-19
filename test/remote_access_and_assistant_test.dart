import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onsupport/core/models/remote_access.dart';
import 'package:onsupport/screens/register/register_user_screen.dart';
import 'package:onsupport/screens/tickets/ticket_ai_assistant.dart';

void main() {
  group('RemoteAccess', () {
    test('é opcional quando plataforma e código estão vazios', () {
      expect(RemoteAccess.validate(null, ''), isNull);
      expect(RemoteAccess.validate('', '  '), isNull);
    });

    test('aceita IDs numéricos com espaços ou hífens', () {
      expect(RemoteAccess.validate('anydesk', '123 456 789'), isNull);
      expect(RemoteAccess.validate('teamviewer', '1-234-567-890'), isNull);
      expect(RemoteAccess.validate('rustdesk', '123456789'), isNull);
    });

    test('aceita alias do AnyDesk e códigos livres em outras plataformas', () {
      expect(RemoteAccess.validate('anydesk', 'suporte@ad'), isNull);
      expect(RemoteAccess.validate('outro', 'PC-FIN-01'), isNull);
    });

    test('recusa combinações incompletas e IDs inválidos', () {
      expect(RemoteAccess.validate('anydesk', ''), isNotNull);
      expect(RemoteAccess.validate(null, '123456789'), isNotNull);
      expect(RemoteAccess.validate('teamviewer', '123'), contains('8 a 12'));
      expect(RemoteAccess.validate('outro', 'senha; drop'), isNotNull);
    });

    test('formata IDs numéricos em grupos de três', () {
      expect(RemoteAccess.format('anydesk', '123456789'), '123 456 789');
      expect(RemoteAccess.format('teamviewer', '1234567890'), '1 234 567 890');
      expect(RemoteAccess.format('outro', 'PC-01'), 'PC-01');
    });
  });

  group('Cadastro com acesso remoto', () {
    testWidgets('campo de código aparece ao escolher a plataforma', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: RegisterUserScreen()));
      expect(find.text('Acesso Remoto (opcional)'), findsOneWidget);
      final fieldsBefore = find.byType(TextField).evaluate().length;

      await tester.ensureVisible(find.text('Não informar'));
      await tester.tap(find.text('Não informar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('AnyDesk').last);
      await tester.pumpAndSettle();

      expect(find.byType(TextField).evaluate().length, fieldsBefore + 1);
    });

    testWidgets('código inválido impede o cadastro', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: RegisterUserScreen()));
      await tester.ensureVisible(find.text('Não informar'));
      await tester.tap(find.text('Não informar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('TeamViewer').last);
      await tester.pumpAndSettle();

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Maria Souza');
      await tester.enterText(fields.at(1), 'maria@empresa.com');
      await tester.enterText(fields.at(2), 'senha-segura');
      await tester.enterText(fields.at(3), '123');
      await tester.enterText(fields.at(4), 'ORG-TEST');
      await tester.ensureVisible(find.text('CRIAR CONTA'));
      await tester.tap(find.text('CRIAR CONTA'));
      await tester.pump();
      expect(
        find.text('Acesso remoto: O ID deve ter de 8 a 12 números.'),
        findsOneWidget,
      );
    });
  });

  group('Assistente IA do analista', () {
    Widget host({
      required List<Map<String, dynamic>> entries,
      required bool enabled,
      required Future<bool> Function(String) onAsk,
    }) => MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: TicketAiAssistant(
            entries: entries,
            enabled: enabled,
            onAsk: onAsk,
          ),
        ),
      ),
    );

    testWidgets('exibe pergunta, hipótese e passos do histórico', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          enabled: true,
          onAsk: (_) async => true,
          entries: const [
            {
              'pergunta': 'Já reiniciei e o erro 809 continua',
              'autor_nome': 'Ana Técnica',
              'resposta': 'Vamos verificar o NAT-T do IPsec.',
              'hipotese': 'Roteador doméstico bloqueando UDP 500/4500',
              'passos': ['Abrir o regedit', 'Criar a chave NAT-T'],
              'verificacao': 'Conectar a VPN novamente',
              'modelo_ia': 'gemini:gemini-3.5-flash-lite',
            },
          ],
        ),
      );
      expect(find.text('Já reiniciei e o erro 809 continua'), findsOneWidget);
      expect(find.text('Vamos verificar o NAT-T do IPsec.'), findsOneWidget);
      expect(find.text('Criar a chave NAT-T'), findsOneWidget);
      expect(find.text('Assistente IA'), findsOneWidget);
    });

    testWidgets('envia a pergunta e limpa o campo ao concluir', (tester) async {
      String? asked;
      await tester.pumpWidget(
        host(
          entries: const [],
          enabled: true,
          onAsk: (question) async {
            asked = question;
            return true;
          },
        ),
      );
      await tester.enterText(find.byType(TextField), 'Erro ao imprimir');
      await tester.pump();
      await tester.tap(find.byTooltip('Perguntar à IA'));
      await tester.pumpAndSettle();
      expect(asked, 'Erro ao imprimir');
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
    });

    testWidgets('chamado encerrado não permite novas perguntas', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(entries: const [], enabled: false, onAsk: (_) async => true),
      );
      expect(find.byType(TextField), findsNothing);
      expect(
        find.textContaining('enquanto o chamado não estiver encerrado'),
        findsOneWidget,
      );
    });
  });
}
