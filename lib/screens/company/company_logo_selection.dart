import 'dart:typed_data';

class CompanyLogoValidationException implements Exception {
  const CompanyLogoValidationException(this.message);

  final String message;

  @override
  String toString() => message;
}

class CompanyLogoSelection {
  const CompanyLogoSelection({
    required this.bytes,
    required this.contentType,
    required this.fileName,
  });

  final Uint8List bytes;
  final String contentType;
  final String fileName;
}
