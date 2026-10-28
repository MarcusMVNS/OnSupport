import 'dart:typed_data';

class TicketAttachment {
  const TicketAttachment({
    required this.bytes,
    required this.contentType,
    required this.fileName,
  });

  final Uint8List bytes;
  final String contentType;
  final String fileName;

  int get sizeBytes => bytes.length;
}

class TriageCompletionResult {
  const TriageCompletionResult({
    required this.ticketId,
    this.attachmentsSent = 0,
    this.attachmentsFailed = 0,
  });

  final String ticketId;
  final int attachmentsSent;
  final int attachmentsFailed;
}
