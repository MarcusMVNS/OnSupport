import 'dart:typed_data';

import '../../core/validation/image_file_validation.dart';

/// Regras puras de validação usadas pelo cadastro e pela edição da empresa.
abstract final class CompanyValidation {
  static const int maxLogoBytes = ImageFileValidation.maxBytes;
  static const Set<String> _brazilianStates = {
    'AC',
    'AL',
    'AP',
    'AM',
    'BA',
    'CE',
    'DF',
    'ES',
    'GO',
    'MA',
    'MT',
    'MS',
    'MG',
    'PA',
    'PB',
    'PR',
    'PE',
    'PI',
    'RJ',
    'RN',
    'RS',
    'RO',
    'RR',
    'SC',
    'SP',
    'SE',
    'TO',
  };

  static String? tradeName(String? value) => _requiredText(
    value,
    label: 'nome da empresa',
    min: 2,
    max: 120,
  );

  static String? legalName(String? value) => _requiredText(
    value,
    label: 'razão social',
    min: 2,
    max: 160,
  );

  static String? taxId(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Informe o CNPJ da empresa.';
    if (!RegExp(
      r'^(?:[0-9]{14}|[0-9]{2}\.[0-9]{3}\.[0-9]{3}/[0-9]{4}-[0-9]{2})$',
    ).hasMatch(text)) {
      return 'Use 14 números ou a máscara 00.000.000/0000-00.';
    }
    final digits = _digits(value);
    if (digits.length != 14) return 'O CNPJ deve conter 14 dígitos.';
    return null;
  }

  static String? stateRegistration(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    if (text.length < 2 || text.length > 30) {
      return 'A inscrição estadual deve ter de 2 a 30 caracteres.';
    }
    if (!RegExp(r'^[A-Za-z0-9.\-/ ]+$').hasMatch(text)) {
      return 'Use apenas letras, números, ponto, barra ou hífen.';
    }
    return null;
  }

  static String? corporateEmail(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Informe o e-mail corporativo.';
    if (text.length > 254 ||
        !RegExp(
          r'^[A-Za-z0-9.!#$%&\x27*+/=?^_`{|}~-]+@[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?(?:\.[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?)+$',
        ).hasMatch(text)) {
      return 'Informe um e-mail corporativo válido.';
    }
    return null;
  }

  static String? phone(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Informe um telefone da empresa.';
    if (!RegExp(r'^\+?[0-9\s()-]+$').hasMatch(text) ||
        text.substring(1).contains('+')) {
      return 'Use apenas números e os sinais + ( ) - no telefone.';
    }
    final digits = _digits(text);
    if (digits.length < 10 || digits.length > 15) {
      return 'Informe um telefone com 10 a 15 dígitos, incluindo o DDD.';
    }
    return null;
  }

  static String? website(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    if (text.length > 200) return 'O site deve ter no máximo 200 caracteres.';
    final normalized = text.contains('://') ? text : 'https://$text';
    final uri = Uri.tryParse(normalized);
    if (uri == null ||
        !const {'http', 'https'}.contains(uri.scheme) ||
        uri.host.isEmpty ||
        !uri.host.contains('.')) {
      return 'Informe um endereço válido, como empresa.com.br.';
    }
    return null;
  }

  static String? description(String? value) => _optionalText(
    value,
    label: 'descrição',
    max: 500,
    allowLineBreaks: true,
  );

  static String? postalCode(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Informe o CEP da empresa.';
    if (!RegExp(r'^(?:[0-9]{8}|[0-9]{5}-[0-9]{3})$').hasMatch(text)) {
      return 'Use 8 números ou a máscara 00000-000.';
    }
    final digits = _digits(value);
    if (digits.length != 8) return 'O CEP deve conter 8 dígitos.';
    return null;
  }

  static String? street(String? value) => _requiredText(
    value,
    label: 'logradouro',
    min: 2,
    max: 160,
  );

  static String? addressNumber(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Informe o número do endereço.';
    if (text.length > 20) return 'O número deve ter no máximo 20 caracteres.';
    if (!RegExp(r'^[A-Za-z0-9.\-/ ]+$').hasMatch(text)) {
      return 'Use apenas letras, números, ponto, barra ou hífen.';
    }
    return null;
  }

  static String? addressComplement(String? value) => _optionalText(
    value,
    label: 'complemento',
    max: 100,
  );

  static String? district(String? value) => _requiredText(
    value,
    label: 'bairro',
    min: 2,
    max: 100,
  );

  static String? city(String? value) => _requiredText(
    value,
    label: 'cidade',
    min: 2,
    max: 100,
  );

  static String? state(String? value) {
    final text = value?.trim().toUpperCase() ?? '';
    if (text.isEmpty) return 'Informe a UF.';
    if (!_brazilianStates.contains(text)) {
      return 'Informe uma UF brasileira válida, como SP.';
    }
    return null;
  }

  static String? validateLogo(Uint8List bytes) {
    if (bytes.isEmpty) return 'A imagem selecionada está vazia.';
    if (bytes.length > maxLogoBytes) {
      return 'A logo deve ter no máximo 2 MB.';
    }
    if (detectLogoContentType(bytes) == null) {
      return 'Selecione uma imagem JPEG, PNG ou WebP válida.';
    }
    return null;
  }

  static String? detectLogoContentType(Uint8List bytes) =>
      ImageFileValidation.detectContentType(bytes);

  static String _digits(String? value) =>
      (value ?? '').replaceAll(RegExp(r'\D'), '');

  static String? _requiredText(
    String? value, {
    required String label,
    required int min,
    required int max,
  }) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Informe o $label.';
    final invalid = _invalidText(text, label: label, min: min, max: max);
    return invalid;
  }

  static String? _optionalText(
    String? value, {
    required String label,
    required int max,
    bool allowLineBreaks = false,
  }) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    return _invalidText(
      text,
      label: label,
      min: 1,
      max: max,
      allowLineBreaks: allowLineBreaks,
    );
  }

  static String? _invalidText(
    String text, {
    required String label,
    required int min,
    required int max,
    bool allowLineBreaks = false,
  }) {
    final invalidCharacters = allowLineBreaks
        ? RegExp(r'[\t\x00-\x08\x0B\x0C\x0E-\x1F]')
        : RegExp(r'[\n\r\t\x00-\x08\x0B\x0C\x0E-\x1F]');
    if (invalidCharacters.hasMatch(text)) {
      return 'Remova caracteres inválidos do campo $label.';
    }
    if (text.length < min) {
      return 'O campo $label deve ter pelo menos $min caracteres.';
    }
    if (text.length > max) {
      return 'O campo $label deve ter no máximo $max caracteres.';
    }
    return null;
  }

}
