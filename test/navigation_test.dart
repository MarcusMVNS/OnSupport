import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onsupport/screens/tickets/ai_chat_ticket_screen.dart';
import 'package:onsupport/screens/tickets/tickets_screen.dart';
import 'package:onsupport/widgets/app_bottom_nav_bar.dart';

/// Abre [screen] por cima de uma rota inicial, como acontece no app.
Future<NavigatorState> _openOnTop(WidgetTester tester, Widget screen) async {
  final navigatorKey = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: navigatorKey,
      home: const Scaffold(body: Text('Início')),
    ),
  );
  navigatorKey.currentState!.push(
    MaterialPageRoute<void>(builder: (_) => screen),
  );
  await tester.pumpAndSettle();
  return navigatorKey.currentState!;
}

void main() {
  testWidgets('Destino da barra não mostra seta de voltar', (tester) async {
    await _openOnTop(tester, const TicketsScreen());

    expect(find.text('Tickets'), findsWidgets);
    expect(find.byType(BackButton), findsNothing);
  });

  testWidgets('Tela fora da barra mantém a seta de voltar', (tester) async {
    await _openOnTop(tester, const AiChatTicketScreen());

    expect(find.byType(BackButton), findsOneWidget);
  });

  testWidgets('Trocar de aba pela barra não empilha telas', (tester) async {
    final navigator = await _openOnTop(
      tester,
      const TicketsScreen(canAccessQueue: true),
    );

    await tester.tap(find.text('Fila'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tickets').last);
    await tester.pumpAndSettle();

    // Só a rota inicial fica por baixo do destino atual.
    navigator.pop();
    await tester.pumpAndSettle();
    expect(find.text('Início'), findsOneWidget);
    expect(navigator.canPop(), isFalse);
  });

  testWidgets('openTab mantém apenas a rota inicial abaixo', (tester) async {
    final navigator = await _openOnTop(
      tester,
      const Scaffold(body: Text('Intermediária')),
    );

    AppBottomNavBar.openTab(
      navigator.context,
      const Scaffold(body: Text('Destino')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Destino'), findsOneWidget);
    navigator.pop();
    await tester.pumpAndSettle();
    expect(find.text('Início'), findsOneWidget);
    expect(find.text('Intermediária'), findsNothing);
  });
}
