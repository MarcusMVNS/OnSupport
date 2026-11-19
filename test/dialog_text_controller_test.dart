import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onsupport/widgets/dialog_text_controller.dart';

void main() {
  testWidgets('Salvar no diálogo não usa o campo depois de descartado', (
    tester,
  ) async {
    String? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                saved = await showDialog<String>(
                  context: context,
                  builder: (dialogContext) => DialogTextController(
                    initialText: 'Financeiro',
                    builder: (_, controller) => AlertDialog(
                      content: TextField(controller: controller),
                      actions: [
                        FilledButton(
                          onPressed: () => Navigator.pop(
                            dialogContext,
                            controller.text.trim(),
                          ),
                          child: const Text('Salvar'),
                        ),
                      ],
                    ),
                  ),
                );
              },
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), ' Compras ');
    await tester.tap(find.text('Salvar'));

    // Percorre a animação de saída quadro a quadro: é nela que o campo
    // quebrava quando o controlador era descartado antes da hora.
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.takeException(), isNull);
    }
    await tester.pumpAndSettle();

    expect(saved, 'Compras');
    expect(find.byType(AlertDialog), findsNothing);
  });
}
