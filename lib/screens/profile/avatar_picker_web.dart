// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:html' as html;
import 'dart:typed_data';

import 'avatar_selection.dart';

Future<AvatarSelection?> pickAvatarImage() async {
  final input = html.FileUploadInputElement()
    ..accept = 'image/jpeg,image/png,image/webp';
  input.click();

  await Future.any<void>([
    input.onChange.first.then((_) {}),
    html.window.onFocus.first.then((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }),
    Future<void>.delayed(const Duration(minutes: 2)),
  ]);

  final file = input.files?.firstOrNull;
  if (file == null) return null;

  final reader = html.FileReader()..readAsArrayBuffer(file);
  await reader.onLoad.first;
  final result = reader.result;
  final bytes = switch (result) {
    ByteBuffer buffer => Uint8List.view(buffer),
    Uint8List values => values,
    _ => throw const FormatException('Não foi possível ler a imagem.'),
  };

  return AvatarSelection(
    bytes: bytes,
    contentType: file.type,
    fileName: file.name,
  );
}
