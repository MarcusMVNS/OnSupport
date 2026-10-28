import 'package:file_selector/file_selector.dart';

import '../../core/validation/image_file_validation.dart';
import 'company_logo_selection.dart';
import 'company_validation.dart';

const _logoTypes = XTypeGroup(
  label: 'Logos da empresa',
  extensions: <String>['jpg', 'jpeg', 'png', 'webp'],
  mimeTypes: <String>['image/jpeg', 'image/png', 'image/webp'],
  uniformTypeIdentifiers: <String>[
    'public.jpeg',
    'public.png',
    'org.webmproject.webp',
  ],
  webWildCards: <String>['image/jpeg', 'image/png', 'image/webp'],
);

/// Abre o seletor nativo e confere a assinatura binária do arquivo.
Future<CompanyLogoSelection?> pickCompanyLogo() async {
  final file = await openFile(acceptedTypeGroups: const <XTypeGroup>[
    _logoTypes,
  ]);
  if (file == null) return null;

  final length = await file.length();
  if (length <= 0) {
    throw const CompanyLogoValidationException(
      'A imagem selecionada está vazia.',
    );
  }
  if (length > CompanyValidation.maxLogoBytes) {
    throw const CompanyLogoValidationException(
      'A logo deve ter no máximo 2 MB.',
    );
  }

  final bytes = await file.readAsBytes();
  final contentType = CompanyValidation.detectLogoContentType(bytes);
  if (contentType == null) {
    throw const CompanyLogoValidationException(
      'Selecione uma imagem JPEG, PNG ou WebP válida.',
    );
  }
  if (!await ImageFileValidation.canDecode(bytes)) {
    throw const CompanyLogoValidationException(
      'A imagem está corrompida ou não pôde ser lida.',
    );
  }

  return CompanyLogoSelection(
    bytes: bytes,
    contentType: contentType,
    fileName: file.name,
  );
}
