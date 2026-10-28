import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../../core/models/ticket_report.dart';
import '../../core/reports/ticket_report_document.dart';
import '../../core/theme/app_palette.dart';
import '../../widgets/app_notification.dart';

class TicketReportPreviewScreen extends StatefulWidget {
  const TicketReportPreviewScreen({super.key, required this.data});

  final TicketReportData data;

  @override
  State<TicketReportPreviewScreen> createState() =>
      _TicketReportPreviewScreenState();
}

class _TicketReportPreviewScreenState extends State<TicketReportPreviewScreen> {
  late final Future<Uint8List> _documentBytes;
  bool _printing = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _documentBytes = TicketReportDocument.build(widget.data);
  }

  Future<void> _print() async {
    if (_printing || _saving) return;
    setState(() => _printing = true);
    try {
      final bytes = await _documentBytes;
      await Printing.layoutPdf(
        name: widget.data.kind.title,
        format: PdfPageFormat.a4,
        dynamicLayout: false,
        windowsModernDialog: true,
        onLayout: (_) async => bytes,
      );
    } catch (_) {
      if (mounted) {
        AppNotification.error(
          context,
          'Não foi possível abrir a impressão deste relatório.',
        );
      }
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  Future<void> _save() async {
    if (_printing || _saving) return;
    setState(() => _saving = true);
    try {
      final bytes = await _documentBytes;
      final fileName = widget.data.kind.fileName(widget.data.ticketId);
      final location = await getSaveLocation(
        suggestedName: fileName,
        acceptedTypeGroups: const [
          XTypeGroup(
            label: 'Documento PDF',
            extensions: ['pdf'],
            mimeTypes: ['application/pdf'],
            uniformTypeIdentifiers: ['com.adobe.pdf'],
          ),
        ],
      );
      if (location == null) return;

      final file = XFile.fromData(
        bytes,
        name: fileName,
        mimeType: 'application/pdf',
      );
      await file.saveTo(location.path);
      if (mounted) {
        AppNotification.success(context, 'Relatório salvo em PDF.');
      }
    } on UnimplementedError {
      await _shareAsSaveFallback();
    } on UnsupportedError {
      await _shareAsSaveFallback();
    } catch (_) {
      await _shareAsSaveFallback();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _shareAsSaveFallback() async {
    try {
      final bytes = await _documentBytes;
      final saved = await Printing.sharePdf(
        bytes: bytes,
        filename: widget.data.kind.fileName(widget.data.ticketId),
        subject: widget.data.kind.title,
      );
      if (mounted && !saved) {
        AppNotification.error(
          context,
          'A plataforma não disponibilizou um local para salvar o PDF.',
        );
      }
    } catch (_) {
      if (mounted) {
        AppNotification.error(
          context,
          'Não foi possível salvar o relatório em PDF.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _printing || _saving;
    return Scaffold(
      backgroundColor: context.appPalette.background,
      appBar: AppBar(
        backgroundColor: context.appPalette.surface,
        elevation: 0,
        title: Text(widget.data.kind.title),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              decoration: BoxDecoration(
                color: context.appPalette.surface,
                border: Border(
                  bottom: BorderSide(color: context.appPalette.cardBorder),
                ),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1100),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final information = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pré-visualização A4 · Chamado #${widget.data.shortTicketId}',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            widget.data.kind == TicketReportKind.technical
                                ? 'Documento de uso interno, com o conteúdo permitido à equipe técnica.'
                                : 'Comprovante com somente os dados permitidos ao requerente.',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: context.appPalette.textSecondary,
                                ),
                          ),
                        ],
                      );
                      final actions = Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: busy ? null : _print,
                            icon: _printing
                                ? _progressIndicator()
                                : const Icon(Icons.print_outlined, size: 18),
                            label: const Text('IMPRIMIR'),
                          ),
                          ElevatedButton.icon(
                            onPressed: busy ? null : _save,
                            icon: _saving
                                ? _progressIndicator()
                                : const Icon(
                                    Icons.picture_as_pdf_outlined,
                                    size: 18,
                                  ),
                            label: const Text('SALVAR EM PDF'),
                          ),
                        ],
                      );
                      if (constraints.maxWidth < 700) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            information,
                            const SizedBox(height: 12),
                            actions,
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(child: information),
                          const SizedBox(width: 16),
                          actions,
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
            Expanded(
              child: PdfPreview(
                build: (_) => _documentBytes,
                initialPageFormat: PdfPageFormat.a4,
                dynamicLayout: false,
                useActions: false,
                allowPrinting: false,
                allowSharing: false,
                canChangeOrientation: false,
                canChangePageFormat: false,
                canDebug: false,
                maxPageWidth: 760,
                pdfFileName: widget.data.kind.fileName(widget.data.ticketId),
                scrollViewDecoration: BoxDecoration(
                  color: context.appPalette.surfaceContainer,
                ),
                pdfPreviewPageDecoration: BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.22),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                onError: (context, _) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Não foi possível gerar a visualização do relatório.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: context.appPalette.error),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _progressIndicator() {
    return const SizedBox(
      width: 16,
      height: 16,
      child: CircularProgressIndicator(strokeWidth: 2),
    );
  }
}
