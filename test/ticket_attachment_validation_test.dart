import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:onsupport/core/validation/ticket_attachment_validation.dart';

void main() {
  test('reconhece PDF e texto pelos conteúdos reais', () {
    final pdf = Uint8List.fromList(utf8.encode('%PDF-1.4\n1 0 obj\n%%EOF'));
    final text = Uint8List.fromList(
      utf8.encode('Erro 503 ao abrir o sistema.'),
    );

    expect(
      TicketAttachmentValidation.detectContentType(pdf),
      'application/pdf',
    );
    expect(TicketAttachmentValidation.detectContentType(text), 'text/plain');
  });

  test('recusa binário arbitrário e texto com byte nulo', () {
    final binary = Uint8List.fromList([0, 159, 146, 150, 255, 0]);

    expect(TicketAttachmentValidation.detectContentType(binary), isNull);
  });

  test('mapeia extensões somente para os formatos permitidos', () {
    expect(TicketAttachmentValidation.extensionFor('image/jpeg'), 'jpg');
    expect(TicketAttachmentValidation.extensionFor('application/pdf'), 'pdf');
    expect(TicketAttachmentValidation.extensionFor('text/plain'), 'txt');
    expect(
      () => TicketAttachmentValidation.extensionFor('application/zip'),
      throwsFormatException,
    );
  });

  test('limites de anexos permanecem alinhados ao bucket privado', () {
    expect(TicketAttachmentValidation.maxFiles, 5);
    expect(TicketAttachmentValidation.maxBytes, 5 * 1024 * 1024);
    expect(TicketAttachmentValidation.maxFileNameLength, 180);
  });
}
