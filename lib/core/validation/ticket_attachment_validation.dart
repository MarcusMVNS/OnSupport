import 'dart:convert';
import 'dart:typed_data';

import 'image_file_validation.dart';

abstract final class TicketAttachmentValidation {
  static const int maxBytes = 5 * 1024 * 1024;
  static const int maxFiles = 5;
  static const int maxFileNameLength = 180;

  static String? detectContentType(Uint8List bytes) {
    final imageType = ImageFileValidation.detectContentType(bytes);
    if (imageType != null) return imageType;
    if (_isPdf(bytes)) return 'application/pdf';
    if (_isPlainText(bytes)) return 'text/plain';
    return null;
  }

  static String extensionFor(String contentType) => switch (contentType) {
    'image/jpeg' => 'jpg',
    'image/png' => 'png',
    'image/webp' => 'webp',
    'application/pdf' => 'pdf',
    'text/plain' => 'txt',
    _ => throw const FormatException('Formato de anexo inválido.'),
  };

  static bool _isPdf(Uint8List bytes) {
    const header = <int>[0x25, 0x50, 0x44, 0x46, 0x2D]; // %PDF-
    if (bytes.length < 12 || !_matches(bytes, 0, header)) return false;
    final tailStart = bytes.length > 1024 ? bytes.length - 1024 : 0;
    final tail = latin1.decode(bytes.sublist(tailStart), allowInvalid: true);
    return tail.contains('%%EOF');
  }

  static bool _isPlainText(Uint8List bytes) {
    if (bytes.isEmpty || bytes.contains(0)) return false;
    try {
      utf8.decode(bytes, allowMalformed: false);
      return true;
    } catch (_) {
      return false;
    }
  }

  static bool _matches(Uint8List bytes, int offset, List<int> expected) {
    if (offset < 0 || offset + expected.length > bytes.length) return false;
    for (var index = 0; index < expected.length; index++) {
      if (bytes[offset + index] != expected[index]) return false;
    }
    return true;
  }
}
