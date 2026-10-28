import 'package:file_selector/file_selector.dart';

import '../../core/models/ticket_attachment.dart';
import '../../core/validation/image_file_validation.dart';
import '../../core/validation/ticket_attachment_validation.dart';

const _attachmentTypes = XTypeGroup(
  label: 'Anexos do chamado',
  extensions: <String>['jpg', 'jpeg', 'png', 'webp', 'pdf', 'txt'],
  mimeTypes: <String>[
    'image/jpeg',
    'image/png',
    'image/webp',
    'application/pdf',
    'text/plain',
  ],
  uniformTypeIdentifiers: <String>[
    'public.jpeg',
    'public.png',
    'org.webmproject.webp',
    'com.adobe.pdf',
    'public.plain-text',
  ],
  webWildCards: <String>[
    'image/jpeg',
    'image/png',
    'image/webp',
    'application/pdf',
    'text/plain',
  ],
);

class TicketAttachmentException implements Exception {
  const TicketAttachmentException(this.message);

  final String message;

  @override
  String toString() => message;
}

Future<List<TicketAttachment>> pickTicketAttachments() async {
  final files = await openFiles(
    acceptedTypeGroups: const <XTypeGroup>[_attachmentTypes],
  );
  if (files.isEmpty) return const [];
  if (files.length > TicketAttachmentValidation.maxFiles) {
    throw const TicketAttachmentException(
      'Selecione no máximo 5 anexos por complemento.',
    );
  }

  final attachments = <TicketAttachment>[];
  for (final file in files) {
    final name = file.name.trim();
    if (name.isEmpty ||
        name.length > TicketAttachmentValidation.maxFileNameLength ||
        name.contains(RegExp(r'[\n\r\t]'))) {
      throw const TicketAttachmentException(
        'O nome de cada arquivo deve ter no máximo 180 caracteres.',
      );
    }

    final length = await file.length();
    if (length <= 0) {
      throw TicketAttachmentException('O arquivo “$name” está vazio.');
    }
    if (length > TicketAttachmentValidation.maxBytes) {
      throw TicketAttachmentException(
        'O arquivo “$name” deve ter no máximo 5 MB.',
      );
    }

    final bytes = await file.readAsBytes();
    final contentType = TicketAttachmentValidation.detectContentType(bytes);
    if (contentType == null) {
      throw TicketAttachmentException(
        '“$name” não é uma imagem, PDF ou arquivo TXT válido.',
      );
    }
    if (contentType.startsWith('image/') &&
        !await ImageFileValidation.canDecode(bytes)) {
      throw TicketAttachmentException(
        'A imagem “$name” está corrompida ou não pôde ser lida.',
      );
    }

    attachments.add(
      TicketAttachment(bytes: bytes, contentType: contentType, fileName: name),
    );
  }
  return List.unmodifiable(attachments);
}
