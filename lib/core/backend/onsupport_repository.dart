import 'package:supabase_flutter/supabase_flutter.dart';

class TriageException implements Exception {
  const TriageException(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() => message;
}

class AiTriageResult {
  const AiTriageResult({
    required this.triageId,
    required this.inScope,
    required this.message,
    this.category,
    this.title,
    this.summary,
    this.keywords = const [],
    this.solutions = const [],
  });

  final String triageId;
  final bool inScope;
  final String message;
  final String? category;
  final String? title;
  final String? summary;
  final List<String> keywords;
  final List<String> solutions;

  factory AiTriageResult.fromJson(Map<String, dynamic> json) {
    final inScope = json['dentro_escopo'] == true;
    final solutions = (json['solucoes'] as List<dynamic>? ?? const [])
        .whereType<String>()
        .toList(growable: false);
    final keywords = (json['palavras_chave'] as List<dynamic>? ?? const [])
        .whereType<String>()
        .toList(growable: false);
    final triageId = json['triagem_id'];

    if (triageId is! String || (inScope && solutions.length != 2)) {
      throw const FormatException('Resposta de triagem inválida.');
    }

    return AiTriageResult(
      triageId: triageId,
      inScope: inScope,
      message:
          json['mensagem'] as String? ??
          'Tente estas duas verificações antes de abrir o chamado.',
      category: json['categoria'] as String?,
      title: json['titulo'] as String?,
      summary: json['resumo'] as String?,
      keywords: keywords,
      solutions: solutions,
    );
  }
}

/// All authorization is enforced by PostgreSQL policies, including blocked users.
class OnSupportRepository {
  OnSupportRepository(this.client);

  final SupabaseClient client;

  Future<AuthResponse> registerCompany({
    required String companyName,
    required String corporateEmail,
    required String fullName,
    required String email,
    required String password,
  }) => client.auth.signUp(
    email: email.trim(),
    password: password,
    data: {
      'tipo_cadastro': 'empresa',
      'nome_empresa': companyName.trim(),
      'email_corporativo': corporateEmail.trim(),
      'nome_completo': fullName.trim(),
    },
  );

  Future<AuthResponse> registerMember({
    required String companyCode,
    required String fullName,
    required String email,
    required String password,
    required String requestedRole,
  }) => client.auth.signUp(
    email: email.trim(),
    password: password,
    data: {
      'tipo_cadastro': 'membro',
      'codigo_empresa': companyCode.trim().toUpperCase(),
      'nome_completo': fullName.trim(),
      'papel_solicitado': requestedRole,
    },
  );

  Future<Map<String, dynamic>> currentProfile() async {
    final id = client.auth.currentUser?.id;
    if (id == null) throw const AuthException('Entre na sua conta.');
    return client
        .from('perfis')
        .select('*, empresas(codigo, nome)')
        .eq('id', id)
        .single();
  }

  Future<Map<String, dynamic>> signIn({
    required String companyCode,
    required String email,
    required String password,
  }) async {
    await client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    try {
      final profile = await currentProfile();
      final company = profile['empresas'] as Map<String, dynamic>;
      final adminFirstAccess =
          companyCode.trim().isEmpty && profile['papel'] == 'super_admin';
      if (!adminFirstAccess &&
          company['codigo'] != companyCode.trim().toUpperCase()) {
        throw const AuthException('Código da empresa incorreto.');
      }
      if (profile['estado'] == 'bloqueado' ||
          profile['estado'] == 'rejeitado') {
        throw const AuthException('Seu acesso não está autorizado.');
      }
      return profile;
    } catch (_) {
      await client.auth.signOut(scope: SignOutScope.local);
      rethrow;
    }
  }

  Future<void> signOut() => client.auth.signOut();

  Future<Map<String, dynamic>> updateProfile({
    required String fullName,
    String? phone,
    required bool pushNotifications,
    required bool systemEmails,
  }) async {
    final id = client.auth.currentUser?.id;
    if (id == null) throw const AuthException('Entre na sua conta.');
    return client
        .from('perfis')
        .update({
          'nome_completo': fullName.trim(),
          'telefone': phone?.trim().isEmpty == true ? null : phone?.trim(),
          'receber_push': pushNotifications,
          'receber_emails': systemEmails,
        })
        .eq('id', id)
        .select()
        .single();
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final email = client.auth.currentUser?.email;
    if (email == null) throw const AuthException('Entre na sua conta.');
    await client.auth.signInWithPassword(
      email: email,
      password: currentPassword,
    );
    await client.auth.updateUser(UserAttributes(password: newPassword));
  }

  Future<Map<String, dynamic>> companyOverview() =>
      client.rpc('obter_resumo_empresa').select().single();

  Future<void> updateCompany({
    required String name,
    required String description,
    required String corporateEmail,
  }) => client.rpc(
    'atualizar_empresa',
    params: {
      'novo_nome': name.trim(),
      'nova_descricao': description.trim(),
      'novo_email_corporativo': corporateEmail.trim(),
    },
  );

  Future<List<Map<String, dynamic>>> listMembers() =>
      client.from('perfis').select().order('criado_em');

  Future<void> reviewMember({
    required String memberId,
    required String status,
    String role = 'requerente',
    String? supportArea,
  }) => client.rpc(
    'revisar_membro',
    params: {
      'membro_id': memberId,
      'novo_estado': status,
      'novo_papel': role,
      'nova_area_atuacao': supportArea,
    },
  );

  Future<List<Map<String, dynamic>>> listOwnTickets({int offset = 0}) {
    final userId = client.auth.currentUser?.id;
    if (userId == null) throw const AuthException('Entre na sua conta.');
    return client
        .from('chamados')
        .select()
        .eq('requerente_id', userId)
        .order('criado_em', ascending: false)
        .range(offset, offset + 49);
  }

  Future<List<Map<String, dynamic>>> listQueue({int offset = 0}) async {
    final result = await client.rpc(
      'listar_fila_chamados',
      params: {'limite_resultados': 50, 'deslocamento': offset},
    );
    return (result as List<dynamic>)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList(growable: false);
  }

  Future<Map<String, dynamic>> createTicket({
    required String title,
    required String description,
    String category = 'outro_ti',
  }) async {
    final profile = await currentProfile();
    return client
        .from('chamados')
        .insert({
          'empresa_id': profile['empresa_id'],
          'requerente_id': profile['id'],
          'titulo': title.trim(),
          'descricao': description.trim(),
          'categoria': category,
        })
        .select()
        .single();
  }

  Future<AiTriageResult> startAiTriage(String report) async {
    late final FunctionResponse response;
    try {
      response = await client.functions.invoke(
        'triagem-ti',
        body: {'relato': report.trim()},
      );
    } on FunctionException catch (error) {
      final details = error.details;
      if (details is Map) {
        final data = Map<String, dynamic>.from(details);
        throw TriageException(
          data['erro'] as String? ?? _functionErrorMessage(error.status),
          code: data['codigo'] as String?,
        );
      }
      throw TriageException(_functionErrorMessage(error.status));
    }
    if (response.data is! Map) {
      throw const TriageException('A triagem devolveu uma resposta inválida.');
    }
    final data = Map<String, dynamic>.from(response.data as Map);
    if (response.status < 200 || response.status >= 300) {
      throw TriageException(
        data['erro'] as String? ?? 'Não foi possível realizar a triagem.',
        code: data['codigo'] as String?,
      );
    }
    return AiTriageResult.fromJson(data);
  }

  String _functionErrorMessage(int status) => switch (status) {
    0 => 'Não foi possível conectar ao serviço de triagem.',
    401 => 'Sua sessão expirou. Entre novamente para continuar.',
    404 => 'A função de triagem não foi encontrada no Supabase.',
    429 => 'Muitas triagens foram solicitadas. Aguarde um momento.',
    _ => 'O serviço de triagem respondeu com erro $status.',
  };

  Future<String> finishAiTriage({
    required String triageId,
    required bool resolved,
  }) async {
    final result = await client.rpc(
      'finalizar_triagem',
      params: {'triagem_alvo_id': triageId, 'problema_resolvido': resolved},
    );
    if (result is! String) {
      throw const FormatException('Identificador de chamado inválido.');
    }
    return result;
  }

  Future<void> updateTicketStatus(String ticketId, String status) async {
    await client
        .from('chamados')
        .update({'estado': status})
        .eq('id', ticketId)
        .select('id')
        .single();
  }

  Future<List<Map<String, dynamic>>> listMessages(String ticketId) => client
      .from('mensagens_chamado')
      .select()
      .eq('chamado_id', ticketId)
      .order('criado_em')
      .limit(100);

  Future<List<Map<String, dynamic>>> listAssignedTechnicians(
    String ticketId,
  ) async {
    final result = await client.rpc(
      'listar_tecnicos_chamado',
      params: {'chamado_alvo_id': ticketId},
    );
    return (result as List<dynamic>)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList(growable: false);
  }

  Future<void> sendMessage(String ticketId, String body) async {
    await client.from('mensagens_chamado').insert({
      'chamado_id': ticketId,
      'autor_id': client.auth.currentUser?.id,
      'conteudo': body.trim(),
    });
  }
}
