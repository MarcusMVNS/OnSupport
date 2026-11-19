import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../constants/support_areas.dart';
import '../models/remote_access.dart';
import '../models/ticket_report.dart';
import '../models/ticket_status.dart';

class TicketReportDocument {
  TicketReportDocument._();

  // Mesma paleta do tema claro do app (AppPalette.light).
  static const _blue = PdfColor.fromInt(0xFF1F5EFF);
  static const _ink = PdfColor.fromInt(0xFF18202B);
  static const _muted = PdfColor.fromInt(0xFF5A6474);
  static const _line = PdfColor.fromInt(0xFFE3E7ED);
  static const _softBlue = PdfColor.fromInt(0xFFEDF2FF);
  static const _softGray = PdfColor.fromInt(0xFFF6F7F9);
  static const _warning = PdfColor.fromInt(0xFFA35F00);
  static const _softWarning = PdfColor.fromInt(0xFFFFF4E0);

  static PdfColor _statusColor(TicketStatus status) => switch (status) {
    TicketStatus.newTicket => _blue,
    TicketStatus.inProgress => _warning,
    TicketStatus.solved => const PdfColor.fromInt(0xFF1E7F52),
    TicketStatus.closed => const PdfColor.fromInt(0xFF6B7280),
  };

  static Future<Uint8List> build(TicketReportData data) async {
    final regularFont = pw.Font.ttf(
      await rootBundle.load('assets/fonts/Lato-Regular.ttf'),
    );
    final boldFont = pw.Font.ttf(
      await rootBundle.load('assets/fonts/Lato-Bold.ttf'),
    );
    pw.ImageProvider? logo;
    try {
      final bytes = await rootBundle.load('assets/brand/onsupport_icon.png');
      logo = pw.MemoryImage(bytes.buffer.asUint8List());
    } catch (_) {
      logo = null; // Sem a imagem, o cabeçalho usa o monograma.
    }
    final document = pw.Document(
      title: data.kind.title,
      author: 'OnSupport',
      subject: 'Chamado ${data.shortTicketId}',
      creator: 'OnSupport',
    );
    final theme = pw.ThemeData.withFont(
      base: regularFont,
      bold: boldFont,
      italic: regularFont,
    );

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(38, 38, 38, 42),
        theme: theme,
        header: (context) => _header(data, logo),
        footer: (context) => _footer(context, data),
        build: (context) => [
          pw.SizedBox(height: 12),
          _ticketTitle(data),
          pw.SizedBox(height: 18),
          _sectionTitle('Identificação do chamado'),
          _detailsTable([
            ('Número', '#${data.shortTicketId}'),
            ('Status', data.status.label),
            ('Categoria', SupportAreas.label(data.category)),
            ('Origem', _originLabel(data.origin)),
            ('Aberto em', formatDateTime(data.createdAt)),
            ('Previsão', _forecastText(data.forecastAt)),
            if (data.resolvedAt != null)
              ('Encerrado em', formatDateTime(data.resolvedAt)),
            if (data.closedBy != null)
              ('Encerrado por', _closedByLabel(data.closedBy!)),
          ]),
          pw.SizedBox(height: 16),
          _sectionTitle('Descrição registrada'),
          _textBox(data.description),
          pw.SizedBox(height: 16),
          _sectionTitle('Requerente'),
          _detailsTable([
            ('Nome', data.requesterName),
            ('Departamento', data.requesterDepartment),
            ('E-mail', data.requesterEmail),
            if (data.remoteAccess != null)
              (
                'Acesso remoto',
                '${RemoteAccess.label(data.remoteAccess!.platform)}: '
                    '${data.remoteAccess!.code}',
              ),
          ]),
          pw.SizedBox(height: 16),
          _sectionTitle('Responsáveis pelo atendimento'),
          _textBox(
            data.assignedPeople.isEmpty
                ? 'Aguardando atribuição à equipe técnica.'
                : data.assignedPeople.join('\n'),
          ),
          if (data.kind == TicketReportKind.receipt) ...[
            pw.SizedBox(height: 20),
            _receiptNotice(),
          ] else
            ..._technicalContent(data),
        ],
      ),
    );

    return document.save();
  }

  static pw.Widget _header(TicketReportData data, pw.ImageProvider? logo) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 12),
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: _line, width: 0.8)),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          if (logo != null)
            pw.Image(logo, width: 30, height: 30)
          else
            pw.Container(
              width: 30,
              height: 30,
              alignment: pw.Alignment.center,
              decoration: pw.BoxDecoration(
                color: _blue,
                borderRadius: pw.BorderRadius.circular(7),
              ),
              child: pw.Text(
                'OS',
                style: pw.TextStyle(
                  color: PdfColors.white,
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
          pw.SizedBox(width: 9),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'OnSupport',
                style: pw.TextStyle(
                  color: _ink,
                  fontSize: 14,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.Text(
                _safe(data.kind.title),
                style: const pw.TextStyle(color: _muted, fontSize: 8.5),
              ),
            ],
          ),
          pw.Spacer(),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: pw.BoxDecoration(
              color: data.kind == TicketReportKind.technical
                  ? _softWarning
                  : _softBlue,
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Text(
              data.kind == TicketReportKind.technical
                  ? 'USO INTERNO DO SUPORTE'
                  : 'COMPROVANTE',
              style: pw.TextStyle(
                color: data.kind == TicketReportKind.technical
                    ? _warning
                    : _blue,
                fontSize: 7,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _footer(pw.Context context, TicketReportData data) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(top: 9),
      decoration: const pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: _line, width: 0.7)),
      ),
      child: pw.Row(
        children: [
          pw.Expanded(
            child: pw.Text(
              'Emitido em ${formatDateTime(data.emittedAt)} - dados atuais do chamado',
              style: const pw.TextStyle(color: _muted, fontSize: 7.5),
            ),
          ),
          pw.Text(
            'Página ${context.pageNumber} de ${context.pagesCount}',
            style: const pw.TextStyle(color: _muted, fontSize: 7.5),
          ),
        ],
      ),
    );
  }

  static pw.Widget _ticketTitle(TicketReportData data) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          children: [
            pw.Text(
              '#${data.shortTicketId}',
              style: pw.TextStyle(
                color: _blue,
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(width: 8),
            _statusBadge(data.status),
          ],
        ),
        pw.SizedBox(height: 5),
        pw.Text(
          _safe(data.title),
          style: pw.TextStyle(
            color: _ink,
            fontSize: 20,
            fontWeight: pw.FontWeight.bold,
            lineSpacing: 2,
          ),
        ),
      ],
    );
  }

  static List<pw.Widget> _technicalContent(TicketReportData data) {
    final widgets = <pw.Widget>[
      pw.SizedBox(height: 20),
      _technicalNotice(),
      pw.SizedBox(height: 18),
      _sectionTitle('Classificação técnica'),
      _detailsTable([
        (
          'Palavras-chave',
          data.keywords.isEmpty ? 'Não disponíveis' : data.keywords.join(', '),
        ),
        ('Previsão atual', _forecastText(data.forecastAt)),
        ..._classificationRows(data.aiClassification),
      ]),
    ];

    final classification = data.aiClassification;
    if (classification.causes.isNotEmpty) {
      _addStringListSection(
        widgets,
        title: 'Causas prováveis apontadas na triagem',
        values: classification.causes,
        emptyText: '',
      );
    }
    if (classification.pendingInformation.isNotEmpty) {
      _addStringListSection(
        widgets,
        title: 'Informações pendentes para o diagnóstico',
        values: classification.pendingInformation,
        emptyText: '',
      );
    }
    _addStringListSection(
      widgets,
      title: 'Orientações iniciais da IA',
      values: data.initialAiSuggestions,
      emptyText: 'Nenhuma orientação inicial registrada.',
    );
    _addEntrySection(
      widgets,
      title: 'Complementos após a triagem',
      values: data.complements,
      emptyText: 'Nenhum complemento registrado.',
    );
    _addEntrySection(
      widgets,
      title: 'Conversa pública',
      values: data.publicMessages,
      emptyText: 'Nenhuma mensagem pública registrada.',
    );
    _addSolutionSection(widgets, data.solutions);
    _addForecastHistory(widgets, data.forecastHistory);
    _addEntrySection(
      widgets,
      title: 'Notas técnicas internas',
      values: data.internalNotes,
      emptyText: 'Nenhuma nota técnica interna registrada.',
      internal: true,
    );
    _addAiBatches(widgets, data.additionalAiSuggestions);
    _addAiAnalyses(widgets, data.aiAnalyses);
    _addAssistantEntries(widgets, data.assistantEntries);

    widgets.addAll([
      pw.SizedBox(height: 22),
      _sectionTitle('Observações manuais durante o atendimento'),
      pw.Container(
        height: 116,
        width: double.infinity,
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: _line, width: 0.8),
          borderRadius: pw.BorderRadius.circular(5),
        ),
      ),
      pw.SizedBox(height: 30),
      pw.Row(
        children: [
          pw.Expanded(child: _signatureLine('Responsável pelo atendimento')),
          pw.SizedBox(width: 28),
          pw.Expanded(child: _signatureLine('Requerente / responsável local')),
        ],
      ),
    ]);
    return widgets;
  }

  static void _addStringListSection(
    List<pw.Widget> widgets, {
    required String title,
    required List<String> values,
    required String emptyText,
  }) {
    widgets.addAll([pw.SizedBox(height: 18), _sectionTitle(title)]);
    if (values.isEmpty) {
      widgets.add(_emptyText(emptyText));
      return;
    }
    for (var index = 0; index < values.length; index++) {
      widgets.add(_numberedItem(index + 1, values[index]));
    }
  }

  static void _addEntrySection(
    List<pw.Widget> widgets, {
    required String title,
    required List<TicketReportEntry> values,
    required String emptyText,
    bool internal = false,
  }) {
    widgets.addAll([pw.SizedBox(height: 18), _sectionTitle(title)]);
    if (values.isEmpty) {
      widgets.add(_emptyText(emptyText));
      return;
    }
    for (final value in values) {
      widgets.add(_entryCard(value, internal: internal));
    }
  }

  static void _addSolutionSection(
    List<pw.Widget> widgets,
    List<TicketReportSolution> values,
  ) {
    widgets.addAll([
      pw.SizedBox(height: 18),
      _sectionTitle('Histórico de soluções'),
    ]);
    if (values.isEmpty) {
      widgets.add(_emptyText('Nenhuma solução proposta pela equipe.'));
      return;
    }
    for (final value in values) {
      final state = switch (value.state) {
        'aceita' => 'Aceita',
        'recusada' => 'Recusada',
        _ => 'Aguardando avaliação',
      };
      widgets.add(
        _historyCard(
          heading:
              '$state - ${value.author} - ${formatDateTime(value.proposedAt)}',
          content: value.content,
          detail: value.rejectionReason == null
              ? null
              : 'Justificativa da recusa: ${value.rejectionReason}',
        ),
      );
    }
  }

  static void _addForecastHistory(
    List<pw.Widget> widgets,
    List<TicketReportForecastChange> values,
  ) {
    widgets.addAll([
      pw.SizedBox(height: 18),
      _sectionTitle('Histórico de previsões'),
    ]);
    if (values.isEmpty) {
      widgets.add(_emptyText('Nenhuma alteração de previsão registrada.'));
      return;
    }
    for (final value in values) {
      final previous = value.previousForecast == null
          ? 'Não informada'
          : formatDateTime(value.previousForecast);
      widgets.add(
        _historyCard(
          heading: '${value.author} - ${formatDateTime(value.changedAt)}',
          content: '$previous -> ${formatDateTime(value.nextForecast)}',
        ),
      );
    }
  }

  static void _addAiBatches(
    List<pw.Widget> widgets,
    List<TicketReportAiBatch> values,
  ) {
    widgets.addAll([
      pw.SizedBox(height: 18),
      _sectionTitle('Sugestões adicionais da IA'),
    ]);
    if (values.isEmpty) {
      widgets.add(_emptyText('Nenhuma sugestão adicional solicitada.'));
      return;
    }
    for (final value in values) {
      widgets.add(
        _historyCard(
          heading: '${value.requestedBy} - ${formatDateTime(value.createdAt)}',
          content: value.suggestions
              .asMap()
              .entries
              .map((item) => '${item.key + 1}. ${item.value}')
              .join('\n'),
        ),
      );
    }
  }

  static List<(String, String)> _classificationRows(
    TicketReportAiClassification value,
  ) {
    if (value.isEmpty) return const [];
    return [
      if (value.technicalArea != null) ('Área técnica', value.technicalArea!),
      if (value.complexity != null)
        ('Complexidade', _levelLabel(value.complexity!)),
      if (value.priority != null)
        ('Prioridade sugerida', _levelLabel(value.priority!)),
      if (value.confidence != null)
        ('Confiança da IA', _percent(value.confidence!)),
      if (value.escalate != null)
        (
          'Especialista',
          value.escalate!
              ? 'Encaminhar${value.specialty == null ? '' : ': ${value.specialty}'}'
              : 'Não é necessário',
        ),
      if (value.evidence.isNotEmpty)
        ('Evidências da triagem', value.evidence.join('\n')),
    ];
  }

  static void _addAiAnalyses(
    List<pw.Widget> widgets,
    List<TicketReportAiAnalysis> values,
  ) {
    widgets.addAll([pw.SizedBox(height: 18), _sectionTitle('Análises da IA')]);
    if (values.isEmpty) {
      widgets.add(_emptyText('Nenhuma análise técnica solicitada à IA.'));
      return;
    }
    for (final value in values) {
      final details = <String>[
        if (value.confidence != null)
          'Confiança: ${_percent(value.confidence!)}',
        if (value.escalate)
          'Encaminhar a especialista'
              '${value.specialty == null ? '' : ' (${value.specialty})'}',
        if (value.model != null) 'Modelo: ${value.model}',
      ];
      widgets.add(
        _historyCard(
          heading: '${value.requestedBy} - ${formatDateTime(value.createdAt)}',
          content: [
            value.summary,
            _numberedBlock('Causas', value.causes),
            _numberedBlock('Evidências', value.evidence),
            _numberedBlock('Procedimentos', value.procedures),
            _numberedBlock('Soluções', value.solutions),
          ].where((part) => part.isNotEmpty).join('\n\n'),
          detail: details.isEmpty ? null : details.join(' - '),
        ),
      );
    }
  }

  static void _addAssistantEntries(
    List<pw.Widget> widgets,
    List<TicketReportAssistantEntry> values,
  ) {
    widgets.addAll([
      pw.SizedBox(height: 18),
      _sectionTitle('Assistente de IA do chamado'),
    ]);
    if (values.isEmpty) {
      widgets.add(_emptyText('Nenhuma consulta ao assistente de IA.'));
      return;
    }
    for (final value in values) {
      widgets.add(
        _historyCard(
          heading: '${value.author} - ${formatDateTime(value.createdAt)}',
          content: [
            'Pergunta: ${value.question}',
            'Resposta: ${value.answer}',
            if (value.hypothesis != null) 'Hipótese: ${value.hypothesis}',
            _numberedBlock('Passos', value.steps),
            if (value.verification != null)
              'Verificação: ${value.verification}',
          ].where((part) => part.isNotEmpty).join('\n\n'),
        ),
      );
    }
  }

  static String _numberedBlock(String title, List<String> values) {
    if (values.isEmpty) return '';
    return '$title:\n${values.asMap().entries.map((item) => '${item.key + 1}. ${item.value}').join('\n')}';
  }

  static pw.Widget _statusBadge(TicketStatus status) {
    final color = _statusColor(status);
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: color, width: 0.7),
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Text(
        _safe(status.label.toUpperCase()),
        style: pw.TextStyle(
          color: color,
          fontSize: 7,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
    );
  }

  static String _closedByLabel(String value) => switch (value) {
    'ia' => 'IA, na triagem (o requerente confirmou a solução)',
    'tecnico' => 'Equipe técnica',
    'super_admin' => 'Administração',
    _ => value,
  };

  static String _levelLabel(String value) => switch (value) {
    'baixa' => 'Baixa',
    'media' => 'Média',
    'normal' => 'Normal',
    'alta' => 'Alta',
    'critica' => 'Crítica',
    _ => value,
  };

  static String _percent(double value) =>
      '${(value.clamp(0, 1) * 100).round()}%';

  static pw.Widget _sectionTitle(String title) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 7),
      child: pw.Text(
        _safe(title),
        style: pw.TextStyle(
          color: _ink,
          fontSize: 11,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
    );
  }

  static pw.Widget _detailsTable(List<(String, String)> rows) {
    return pw.Table(
      border: pw.TableBorder.all(color: _line, width: 0.7),
      columnWidths: const {
        0: pw.FlexColumnWidth(1.25),
        1: pw.FlexColumnWidth(2.75),
      },
      children: rows
          .map(
            (row) => pw.TableRow(
              children: [
                pw.Container(
                  color: _softGray,
                  padding: const pw.EdgeInsets.all(7),
                  child: pw.Text(
                    _safe(row.$1),
                    style: pw.TextStyle(
                      color: _muted,
                      fontSize: 8,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
                pw.Padding(
                  padding: const pw.EdgeInsets.all(7),
                  child: pw.Text(
                    _safe(row.$2),
                    style: const pw.TextStyle(color: _ink, fontSize: 8.5),
                  ),
                ),
              ],
            ),
          )
          .toList(growable: false),
    );
  }

  static pw.Widget _textBox(String text) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: _softGray,
        border: pw.Border.all(color: _line, width: 0.6),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Text(
        _safe(text),
        style: const pw.TextStyle(color: _ink, fontSize: 9, lineSpacing: 2),
      ),
    );
  }

  static pw.Widget _receiptNotice() {
    return pw.Container(
      padding: const pw.EdgeInsets.all(11),
      decoration: pw.BoxDecoration(
        color: _softBlue,
        border: pw.Border.all(color: _blue, width: 0.6),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Text(
        'Este comprovante registra as informações atuais do chamado no momento da emissão. A previsão apresentada é uma estimativa operacional e não representa prazo garantido.',
        style: const pw.TextStyle(color: _ink, fontSize: 8.5, lineSpacing: 2),
      ),
    );
  }

  static pw.Widget _technicalNotice() {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: _softWarning,
        border: pw.Border.all(color: _warning, width: 0.6),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Text(
        'Documento de uso interno. Pode conter notas técnicas, investigação e contexto que não são exibidos ao requerente na aplicação.',
        style: const pw.TextStyle(color: _warning, fontSize: 8.5),
      ),
    );
  }

  static pw.Widget _numberedItem(int number, String text) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 6),
      padding: const pw.EdgeInsets.all(9),
      decoration: pw.BoxDecoration(
        color: _softBlue,
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            '$number.',
            style: pw.TextStyle(
              color: _blue,
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(width: 6),
          pw.Expanded(
            child: pw.Text(
              _safe(text),
              style: const pw.TextStyle(color: _ink, fontSize: 8.5),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _entryCard(
    TicketReportEntry entry, {
    required bool internal,
  }) {
    final role = entry.role == null || entry.role!.isEmpty
        ? ''
        : ' - ${entry.role}';
    final attachments = entry.attachments.isEmpty
        ? null
        : 'Anexos: ${entry.attachments.join(', ')}';
    return _historyCard(
      heading: '${entry.author}$role - ${formatDateTime(entry.createdAt)}',
      content: entry.content,
      detail: attachments,
      internal: internal,
    );
  }

  static pw.Widget _historyCard({
    required String heading,
    required String content,
    String? detail,
    bool internal = false,
  }) {
    return pw.Container(
      width: double.infinity,
      margin: const pw.EdgeInsets.only(bottom: 7),
      padding: const pw.EdgeInsets.all(9),
      decoration: pw.BoxDecoration(
        color: internal ? _softWarning : _softGray,
        border: pw.Border.all(color: internal ? _warning : _line, width: 0.5),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            _safe(heading),
            style: pw.TextStyle(
              color: internal ? _warning : _muted,
              fontSize: 7.5,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            _safe(content),
            style: const pw.TextStyle(
              color: _ink,
              fontSize: 8.5,
              lineSpacing: 1.5,
            ),
          ),
          if (detail != null && detail.trim().isNotEmpty) ...[
            pw.SizedBox(height: 5),
            pw.Text(
              _safe(detail),
              style: const pw.TextStyle(
                color: _muted,
                fontSize: 7.5,
                fontStyle: pw.FontStyle.italic,
              ),
            ),
          ],
        ],
      ),
    );
  }

  static pw.Widget _emptyText(String text) {
    return pw.Text(
      _safe(text),
      style: const pw.TextStyle(
        color: _muted,
        fontSize: 8.5,
        fontStyle: pw.FontStyle.italic,
      ),
    );
  }

  static pw.Widget _signatureLine(String label) {
    return pw.Column(
      children: [
        pw.Container(
          height: 1,
          decoration: const pw.BoxDecoration(color: _muted),
        ),
        pw.SizedBox(height: 5),
        pw.Text(
          _safe(label),
          textAlign: pw.TextAlign.center,
          style: const pw.TextStyle(color: _muted, fontSize: 7.5),
        ),
      ],
    );
  }

  static String formatDateTime(DateTime? value) {
    if (value == null) return 'Não informada';
    final local = value.toLocal();
    String two(int number) => number.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)}/${local.year} às ${two(local.hour)}:${two(local.minute)}';
  }

  static String _forecastText(DateTime? value) => value == null
      ? 'Ainda não informada'
      : '${formatDateTime(value)} (estimativa, não é prazo garantido)';

  static String _originLabel(String origin) => switch (origin) {
    'triagem_ia' => 'Triagem com IA',
    'manual' => 'Abertura manual',
    _ => origin,
  };

  /// The built-in PDF font supports WinAnsi. Keep Portuguese characters and
  /// replace only unsupported symbols so arbitrary chat content cannot abort
  /// report generation.
  static String _safe(String value) {
    final buffer = StringBuffer();
    for (final rune in value.runes) {
      switch (rune) {
        case 0x2013:
        case 0x2014:
          buffer.write('-');
        case 0x2018:
        case 0x2019:
          buffer.write("'");
        case 0x201C:
        case 0x201D:
          buffer.write('"');
        case 0x2022:
          buffer.write('-');
        case 0x2026:
          buffer.write('...');
        case 0x2192:
          buffer.write('->');
        default:
          buffer.writeCharCode(rune <= 0xFF ? rune : 0x3F);
      }
    }
    return buffer.toString();
  }
}
