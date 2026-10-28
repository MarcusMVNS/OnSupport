import 'dart:typed_data';

import '../../core/validation/image_file_validation.dart';

/// Pure validation rules shared by the profile form and its unit tests.
abstract final class ProfileValidation {
  static const int maxAvatarBytes = ImageFileValidation.maxBytes;

  static String? fullName(String? value) => _requiredText(
    value,
    label: 'nome completo',
    min: 2,
    max: 120,
  );

  static String? department(String? value) => _requiredText(
    value,
    label: 'departamento',
    min: 2,
    max: 80,
  );

  static String? phone(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Informe um telefone para contato.';
    if (!RegExp(r'^\+?[0-9\s()-]+$').hasMatch(text)) {
      return 'Use apenas números e os sinais + ( ) - no telefone.';
    }
    if (text.substring(1).contains('+')) {
      return 'Use o sinal + somente no início do telefone.';
    }
    final digits = text.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 10 || digits.length > 15) {
      return 'Informe um telefone com 10 a 15 dígitos, incluindo o DDD.';
    }
    return null;
  }

  static String? extension(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    if (!RegExp(r'^[0-9]{1,10}$').hasMatch(text)) {
      return 'O ramal deve conter de 1 a 10 números.';
    }
    return null;
  }

  static String? validateAvatar(Uint8List bytes) {
    if (bytes.isEmpty) return 'A imagem selecionada está vazia.';
    if (bytes.length > maxAvatarBytes) {
      return 'A imagem deve ter no máximo 2 MB.';
    }
    if (detectAvatarContentType(bytes) == null) {
      return 'Selecione uma imagem JPEG, PNG ou WebP válida.';
    }
    return null;
  }

  static String? detectAvatarContentType(Uint8List bytes) =>
      ImageFileValidation.detectContentType(bytes);

  static String? _requiredText(
    String? value, {
    required String label,
    required int min,
    required int max,
  }) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Informe seu $label.';
    if (RegExp(r'[\n\r\t\x00-\x08\x0B\x0C\x0E-\x1F]').hasMatch(text)) {
      return 'Remova caracteres inválidos do $label.';
    }
    if (text.length < min) {
      return 'O $label deve ter pelo menos $min caracteres.';
    }
    if (text.length > max) {
      return 'O $label deve ter no máximo $max caracteres.';
    }
    return null;
  }
}
