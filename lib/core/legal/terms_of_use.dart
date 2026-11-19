/// Conteúdo versionado dos Termos de Uso do OnSupport.
///
/// Ao alterar o texto de forma relevante, incremente [version]: a versão
/// aceita fica registrada nos metadados da conta no momento do cadastro.
abstract final class TermsOfUse {
  static const String version = '2026-11-14';
  static const String updatedAt = '14 de novembro de 2026';

  static const List<TermsSection> sections = [
    TermsSection(
      title: '1. Aceitação',
      body:
          'Ao criar uma conta no OnSupport, você declara que leu e concorda com '
          'estes Termos de Uso. Se você cadastra uma organização, também declara '
          'ter poderes para aceitá-los em nome dela. Caso não concorde, não '
          'conclua o cadastro.',
    ),
    TermsSection(
      title: '2. O serviço',
      body:
          'O OnSupport é uma plataforma de suporte técnico corporativo para '
          'abertura, triagem, acompanhamento e resolução de chamados de TI, além '
          'da gestão de projetos internos. O acesso é concedido por organização: '
          'cada conta pertence a uma única empresa e depende da aprovação de um '
          'super-administrador dela.',
    ),
    TermsSection(
      title: '3. Conta e credenciais',
      body:
          'Você é responsável pela veracidade dos dados informados e pelo sigilo '
          'da sua senha. Não compartilhe credenciais nem códigos de verificação. '
          'Avise a sua organização imediatamente se suspeitar de uso indevido da '
          'conta. O super-administrador pode aprovar, bloquear ou alterar o papel '
          'dos membros da organização.',
    ),
    TermsSection(
      title: '4. Uso permitido',
      body:
          'Use a plataforma somente para fins profissionais relacionados ao '
          'suporte da sua organização. É proibido: tentar acessar dados de outras '
          'empresas ou contornar controles de acesso; enviar conteúdo ilícito, '
          'ofensivo ou malicioso; registrar senhas, dados bancários ou dados '
          'pessoais sensíveis desnecessários nos chamados e anexos; e '
          'sobrecarregar o serviço de forma automatizada.',
    ),
    TermsSection(
      title: '5. Assistente de inteligência artificial',
      body:
          'A triagem inicial e as sugestões técnicas podem ser geradas por '
          'modelos de inteligência artificial operados por provedores externos. '
          'O texto do relato e o contexto do chamado podem ser enviados a esses '
          'provedores exclusivamente para gerar a resposta. As orientações da IA '
          'são automáticas, podem conter erros e não substituem a avaliação da '
          'equipe técnica. Não descreva senhas ou informações sigilosas no relato.',
    ),
    TermsSection(
      title: '6. Dados pessoais (LGPD)',
      body:
          'Tratamos nome, e-mail, telefone, departamento, foto de perfil e o '
          'conteúdo dos chamados para operar o suporte, autenticar usuários e '
          'gerar indicadores para a sua organização, com base na execução de '
          'contrato e no legítimo interesse (Lei nº 13.709/2018). A organização '
          'é a controladora dos dados dos seus membros. Você pode solicitar '
          'acesso, correção ou exclusão dos seus dados ao super-administrador da '
          'sua organização.',
    ),
    TermsSection(
      title: '7. Conteúdo dos chamados',
      body:
          'Chamados, mensagens, anexos e notas pertencem à organização que os '
          'registrou e ficam visíveis conforme o papel de cada usuário. Notas '
          'internas da equipe técnica não são exibidas ao requerente.',
    ),
    TermsSection(
      title: '8. Disponibilidade e responsabilidade',
      body:
          'O serviço é fornecido conforme disponível e pode passar por '
          'manutenções ou interrupções. Previsões de solução são estimativas, '
          'sem garantia de prazo. Não nos responsabilizamos por decisões tomadas '
          'exclusivamente com base em sugestões automáticas.',
    ),
    TermsSection(
      title: '9. Suspensão e encerramento',
      body:
          'O acesso pode ser bloqueado pela organização ou suspenso em caso de '
          'violação destes termos. Você pode deixar de usar o serviço a qualquer '
          'momento solicitando a desativação ao super-administrador.',
    ),
    TermsSection(
      title: '10. Alterações',
      body:
          'Estes termos podem ser atualizados. Mudanças relevantes serão '
          'comunicadas na plataforma, e o uso continuado após a comunicação '
          'representa concordância com a nova versão.',
    ),
  ];
}

class TermsSection {
  const TermsSection({required this.title, required this.body});

  final String title;
  final String body;
}
