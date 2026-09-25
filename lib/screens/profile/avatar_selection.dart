import 'dart:typed_data';

class AvatarSelection {
  const AvatarSelection({
    required this.bytes,
    required this.contentType,
    required this.fileName,
  });

  final Uint8List bytes;
  final String contentType;
  final String fileName;
}
