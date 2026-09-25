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

  static String label(String? value) => labels[value] ?? 'Área não definida';
}
