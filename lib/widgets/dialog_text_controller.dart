import 'package:flutter/material.dart';

/// Fornece um [TextEditingController] que vive enquanto o diálogo existir.
///
/// Descartar o controlador logo após `await showDialog(...)` quebra o campo:
/// o diálogo ainda está na animação de saída e o campo usa um controlador já
/// descartado, o que aparece como uma tela vermelha rápida. Aqui o descarte
/// acontece só quando o diálogo sai de fato da árvore.
class DialogTextController extends StatefulWidget {
  const DialogTextController({
    super.key,
    this.initialText,
    required this.builder,
  });

  final String? initialText;
  final Widget Function(BuildContext context, TextEditingController controller)
  builder;

  @override
  State<DialogTextController> createState() => _DialogTextControllerState();
}

class _DialogTextControllerState extends State<DialogTextController> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialText,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _controller);
}
