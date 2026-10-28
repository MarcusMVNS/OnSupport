import 'package:file_selector/file_selector.dart';

import '../../core/validation/image_file_validation.dart';
import 'avatar_selection.dart';
import 'profile_validation.dart';

const _avatarTypes = XTypeGroup(
  label: 'Imagens de perfil',
  extensions: <String>['jpg', 'jpeg', 'png', 'webp'],
  mimeTypes: <String>['image/jpeg', 'image/png', 'image/webp'],
  uniformTypeIdentifiers: <String>[
    'public.jpeg',
    'public.png',
    'org.webmproject.webp',
  ],
  webWildCards: <String>['image/jpeg', 'image/png', 'image/webp'],
);

/// Opens the platform file picker and validates the selected image from its
/// binary signature. Extensions and browser supplied MIME types are only hints
/// and are deliberately not trusted.
Future<AvatarSelection?> pickAvatarImage() async {
  final file = await openFile(acceptedTypeGroups: const <XTypeGroup>[
    _avatarTypes,
  ]);
  if (file == null) return null;

  final fileLength = await file.length();
  if (fileLength <= 0) {
    throw const AvatarValidationException('A imagem selecionada está vazia.');
  }
  if (fileLength > ProfileValidation.maxAvatarBytes) {
    throw const AvatarValidationException(
      'A imagem deve ter no máximo 2 MB.',
    );
  }

  final bytes = await file.readAsBytes();
  final contentType = ProfileValidation.detectAvatarContentType(bytes);
  if (contentType == null) {
    throw const AvatarValidationException(
      'Selecione uma imagem JPEG, PNG ou WebP válida.',
    );
  }
  if (!await ImageFileValidation.canDecode(bytes)) {
    throw const AvatarValidationException(
      'A imagem está corrompida ou não pôde ser lida.',
    );
  }

  return AvatarSelection(
    bytes: bytes,
    contentType: contentType,
    fileName: file.name,
  );
}
