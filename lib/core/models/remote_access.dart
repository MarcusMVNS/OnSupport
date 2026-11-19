/// Plataformas de acesso remoto aceitas e validação espelhando o banco
/// (`public.normalizar_acesso_remoto`).
abstract final class RemoteAccess {
  static const Map<String, String> platforms = {
    'anydesk': 'AnyDesk',
    'teamviewer': 'TeamViewer',
    'rustdesk': 'RustDesk',
    'chrome_remote_desktop': 'Chrome Remote Desktop',
    'outro': 'Outra plataforma',
  };

  static const Set<String> _numericPlatforms = {
    'anydesk',
    'teamviewer',
    'rustdesk',
  };

  static String label(String? platform) =>
      platforms[platform] ?? 'Acesso remoto';

  static String hint(String? platform) => switch (platform) {
    'anydesk' => 'Ex.: 123 456 789 ou alias@ad',
    'teamviewer' => 'Ex.: 1 234 567 890',
    'rustdesk' => 'Ex.: 123 456 789',
    _ => 'Código ou identificador de acesso',
  };

  /// Retorna a mensagem de erro, ou `null` quando válido. Os dois campos
  /// vazios também são válidos (o acesso remoto é opcional).
  static String? validate(String? platform, String? code) {
    final text = (code ?? '').trim().replaceAll(RegExp(r'\s+'), ' ');
    if ((platform == null || platform.isEmpty) && text.isEmpty) return null;
    if (platform == null || !platforms.containsKey(platform)) {
      return 'Selecione a plataforma de acesso remoto.';
    }
    if (text.isEmpty) return 'Informe o código de acesso remoto.';
    final digits = text.replaceAll(RegExp(r'[\s-]'), '');
    if (_numericPlatforms.contains(platform)) {
      if (RegExp(r'^[0-9]{8,12}$').hasMatch(digits)) return null;
      if (platform == 'anydesk' &&
          RegExp(r'^[a-z0-9._-]+@[a-z0-9._-]+$').hasMatch(text.toLowerCase())) {
        return null;
      }
      return 'O ID deve ter de 8 a 12 números.';
    }
    if (text.length < 3 || text.length > 60) {
      return 'O código deve ter de 3 a 60 caracteres.';
    }
    if (!RegExp(r'^[A-Za-z0-9@._: -]+$').hasMatch(text)) {
      return 'Use apenas letras, números, espaço e . _ - @ :';
    }
    return null;
  }

  /// Agrupa IDs numéricos de 3 em 3 para facilitar a leitura.
  static String format(String? platform, String code) {
    if (_numericPlatforms.contains(platform) &&
        RegExp(r'^[0-9]+$').hasMatch(code)) {
      final buffer = StringBuffer();
      for (var i = 0; i < code.length; i++) {
        if (i > 0 && (code.length - i) % 3 == 0) buffer.write(' ');
        buffer.write(code[i]);
      }
      return buffer.toString();
    }
    return code;
  }
}
