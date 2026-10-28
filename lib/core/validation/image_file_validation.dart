import 'dart:typed_data';
import 'dart:ui' as ui;

/// Validação estrutural leve para imagens aceitas pelo aplicativo.
///
/// A extensão e o MIME declarados não são considerados prova do formato. A
/// validação confere cabeçalho, estrutura mínima e marcador final antes de o
/// arquivo ser enviado ao Storage.
abstract final class ImageFileValidation {
  static const int maxBytes = 2 * 1024 * 1024;

  static String? detectContentType(Uint8List bytes) {
    if (_isJpeg(bytes)) return 'image/jpeg';
    if (_isPng(bytes)) return 'image/png';
    if (_isWebP(bytes)) return 'image/webp';
    return null;
  }

  /// Confirma que o codec da plataforma consegue ler ao menos um quadro.
  static Future<bool> canDecode(Uint8List bytes) async {
    ui.Codec? codec;
    ui.Image? image;
    try {
      codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      image = frame.image;
      return image.width > 0 && image.height > 0;
    } catch (_) {
      return false;
    } finally {
      image?.dispose();
      codec?.dispose();
    }
  }

  static bool _isJpeg(Uint8List bytes) =>
      bytes.length >= 20 &&
      bytes[0] == 0xFF &&
      bytes[1] == 0xD8 &&
      bytes[2] == 0xFF &&
      bytes[bytes.length - 2] == 0xFF &&
      bytes[bytes.length - 1] == 0xD9;

  static bool _isPng(Uint8List bytes) {
    const signature = <int>[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
    const ihdr = <int>[0x49, 0x48, 0x44, 0x52];
    const iend = <int>[0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82];
    if (bytes.length < 67 || !_matches(bytes, 0, signature)) return false;
    if (!_matches(bytes, 12, ihdr)) return false;
    return _matches(bytes, bytes.length - iend.length, iend);
  }

  static bool _isWebP(Uint8List bytes) {
    const riff = <int>[0x52, 0x49, 0x46, 0x46];
    const webp = <int>[0x57, 0x45, 0x42, 0x50];
    if (bytes.length < 20 ||
        !_matches(bytes, 0, riff) ||
        !_matches(bytes, 8, webp)) {
      return false;
    }

    final declaredSize =
        bytes[4] |
        (bytes[5] << 8) |
        (bytes[6] << 16) |
        (bytes[7] << 24);
    final chunk = String.fromCharCodes(bytes.sublist(12, 16));
    return declaredSize + 8 == bytes.length &&
        const {'VP8 ', 'VP8L', 'VP8X'}.contains(chunk);
  }

  static bool _matches(Uint8List bytes, int offset, List<int> expected) {
    if (offset < 0 || offset + expected.length > bytes.length) return false;
    for (var index = 0; index < expected.length; index++) {
      if (bytes[offset + index] != expected[index]) return false;
    }
    return true;
  }
}
