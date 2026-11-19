import 'package:flutter/material.dart';

import '../../core/constants/app_text_styles.dart';
import '../../core/theme/app_palette.dart';

/// Conversa do analista com a IA dentro do chamado. Cada pergunta gera uma
/// solução diferente das orientações já registradas; o histórico fica salvo
/// no chamado e é visível somente para a equipe técnica.
class TicketAiAssistant extends StatefulWidget {
  const TicketAiAssistant({
    super.key,
    required this.entries,
    required this.enabled,
    required this.onAsk,
  });

  /// Itens de `assistente_ia` do detalhe do chamado, em ordem cronológica.
  final List<Map<String, dynamic>> entries;
  final bool enabled;

  /// Envia a pergunta; deve recarregar o chamado quando concluir.
  final Future<bool> Function(String question) onAsk;

  @override
  State<TicketAiAssistant> createState() => _TicketAiAssistantState();
}

class _TicketAiAssistantState extends State<TicketAiAssistant> {
  final _controller = TextEditingController();
  String? _pendingQuestion;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final question = _controller.text.trim();
    if (question.length < 3 || _pendingQuestion != null) return;
    setState(() => _pendingQuestion = question);
    final ok = await widget.onAsk(question);
    if (!mounted) return;
    setState(() {
      _pendingQuestion = null;
      if (ok) _controller.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.appPalette;
    final textStyles = context.appTextStyles;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.entries.isEmpty
              ? 'Descreva o que você já tentou, o que observou ou o que precisa descobrir. A IA considera todo o chamado e propõe uma solução diferente das orientações já registradas.'
              : 'Cada resposta evita repetir as orientações anteriores do chamado. Valide os passos antes de aplicá-los.',
          style: textStyles.screenSubtitle,
        ),
        const SizedBox(height: 12),
        for (final entry in widget.entries) ...[
          _QuestionBubble(
            text: entry['pergunta'] as String? ?? '',
            author: entry['autor_nome'] as String?,
          ),
          const SizedBox(height: 8),
          _AnswerCard(entry: entry),
          const SizedBox(height: 14),
        ],
        if (_pendingQuestion != null) ...[
          _QuestionBubble(text: _pendingQuestion!, author: null),
          const SizedBox(height: 8),
          Row(
            children: [
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 10),
              Text(
                'A IA está analisando o chamado…',
                style: TextStyle(color: palette.textSecondary, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 14),
        ],
        if (widget.enabled)
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Semantics(
                  label: 'Pergunta para o assistente de IA',
                  textField: true,
                  child: TextField(
                    controller: _controller,
                    enabled: _pendingQuestion == null,
                    minLines: 1,
                    maxLines: 5,
                    maxLength: 2000,
                    textInputAction: TextInputAction.newline,
                    decoration: const InputDecoration(
                      hintText: 'Ex.: Já reiniciei o serviço e o erro 809 continua. O usuário está em home office.',
                      counterText: '',
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'Perguntar à IA',
                onPressed:
                    _pendingQuestion != null ||
                        _controller.text.trim().length < 3
                    ? null
                    : _send,
                icon: const Icon(Icons.auto_awesome_rounded),
              ),
            ],
          )
        else
          Text(
            'O assistente fica disponível enquanto o chamado não estiver encerrado.',
            style: TextStyle(color: palette.textSecondary, fontSize: 12),
          ),
      ],
    );
  }
}

class _QuestionBubble extends StatelessWidget {
  const _QuestionBubble({required this.text, required this.author});

  final String text;
  final String? author;

  @override
  Widget build(BuildContext context) {
    final palette = context.appPalette;
    return Align(
      alignment: Alignment.centerRight,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: palette.primary.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (author != null)
                Text(
                  author!,
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              Text(text, style: TextStyle(color: palette.textPrimary)),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnswerCard extends StatelessWidget {
  const _AnswerCard({required this.entry});

  final Map<String, dynamic> entry;

  @override
  Widget build(BuildContext context) {
    final palette = context.appPalette;
    final steps = (entry['passos'] as List<dynamic>? ?? const [])
        .whereType<String>()
        .toList(growable: false);
    final hypothesis = entry['hipotese'] as String?;
    final verification = entry['verificacao'] as String?;
    final forward = entry['encaminhar_especialista'] == true;
    final local = (entry['modelo_ia'] as String?) == 'mock-local';
    final labelStyle = TextStyle(
      color: palette.textSecondary,
      fontSize: 12,
      fontWeight: FontWeight.w700,
    );
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surfaceContainer,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: palette.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.auto_awesome_rounded,
                size: 16,
                color: palette.brandTitle,
              ),
              const SizedBox(width: 6),
              Text(
                local ? 'Sugestão local (IA indisponível)' : 'Assistente IA',
                style: labelStyle.copyWith(color: palette.brandTitle),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SelectableText(
            entry['resposta'] as String? ?? '',
            style: TextStyle(color: palette.textPrimary, height: 1.4),
          ),
          if (hypothesis != null) ...[
            const SizedBox(height: 10),
            Text('Hipótese', style: labelStyle),
            const SizedBox(height: 2),
            SelectableText(
              hypothesis,
              style: TextStyle(color: palette.textPrimary),
            ),
          ],
          if (steps.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('Passos sugeridos', style: labelStyle),
            const SizedBox(height: 4),
            for (var i = 0; i < steps.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 22,
                      child: Text(
                        '${i + 1}.',
                        style: TextStyle(
                          color: palette.brandTitle,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Expanded(
                      child: SelectableText(
                        steps[i],
                        style: TextStyle(color: palette.textPrimary),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          if (verification != null) ...[
            const SizedBox(height: 8),
            Text('Como confirmar', style: labelStyle),
            const SizedBox(height: 2),
            SelectableText(
              verification,
              style: TextStyle(color: palette.textPrimary),
            ),
          ],
          if (forward) ...[
            const SizedBox(height: 8),
            Text(
              'Recomenda encaminhar para: ${entry['especialidade_recomendada'] ?? 'especialista da área'}.',
              style: TextStyle(
                color: palette.error,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
