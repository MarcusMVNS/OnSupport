class SupportAreas {
  SupportAreas._();

  static const values = <String>[
    'hardware',
    'software',
    'rede',
    'acesso',
    'email',
    'impressora',
    'telefonia',
    'seguranca',
    'outro_ti',
  ];

  static const labels = <String, String>{
    'hardware': 'Hardware',
    'software': 'Software',
    'rede': 'Redes',
    'acesso': 'Acessos',
    'email': 'E-mail',
    'impressora': 'Impressoras',
    'telefonia': 'Telefonia',
    'seguranca': 'Segurança da Informação',
    'outro_ti': 'Outros serviços de TI',
  };

  /// Nomes das áreas criadas pela empresa (códigos `emp_...`), carregados do
  /// banco após o login.
  static final Map<String, String> _companyLabels = {};

  static bool isStandard(String? value) => labels.containsKey(value);

  /// Registra os nomes vindos de `areas_suporte`, inclusive áreas inativas,
  /// para que chamados antigos continuem com o nome correto.
  static void registerAll(Iterable<Map<String, dynamic>> rows) {
    for (final row in rows) {
      final code = row['codigo'];
      final name = row['nome'];
      if (code is String && name is String && !labels.containsKey(code)) {
        _companyLabels[code] = name;
      }
    }
  }

  static void clearCompanyAreas() => _companyLabels.clear();

  static String label(String? value) =>
      labels[value] ?? _companyLabels[value] ?? 'Área não definida';
}
