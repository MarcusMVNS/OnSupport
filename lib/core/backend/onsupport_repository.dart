import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/project.dart';
import '../models/queue_filter.dart';
import '../models/ticket_attachment.dart';
import '../validation/image_file_validation.dart';
import '../validation/ticket_attachment_validation.dart';

import 'company_registration.dart';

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

  Future<CompanyRegistrationResult> registerCompany({
    required String companyName,
    required String corporateEmail,
    required String fullName,
    required String email,
    required String password,
  }) async {
    final companyCode = generateCompanyCode();
    final response = await client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {
        'tipo_cadastro': 'empresa',
        'nome_empresa': companyName.trim(),
        'email_corporativo': corporateEmail.trim(),
        'nome_completo': fullName.trim(),
        'codigo_empresa': companyCode,
      },
    );
    if (response.user == null || response.user!.identities?.isEmpty == true) {
      throw const AuthException(
        'Este e-mail já possui uma conta. Entre ou use outro endereço.',
      );
    }
    return CompanyRegistrationResult(companyCode: companyCode);
  }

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
        .select(
          '*, empresas(codigo, nome, empresa_completa_em, logo_caminho), '
          'tecnicos_areas(area_codigo, areas_suporte(nome, dominio_codigo))',
        )
        .eq('id', id)
        .single();
  }

  Future<Map<String, dynamic>> signIn({
    required String companyCode,
    required String email,
    required String password,
  }) async {
    final normalizedCompanyCode = companyCode.trim().toUpperCase();
    if (normalizedCompanyCode.isEmpty) {
      throw const AuthException('Informe o código da empresa.');
    }
    await client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    try {
      final profile = await currentProfile();
      final company = profile['empresas'] as Map<String, dynamic>;
      if (company['codigo'] != normalizedCompanyCode) {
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
    required String department,
    required String phone,
    String? extension,
    required String themePreference,
    required bool pushNotifications,
    required bool systemEmails,
  }) async {
    _requireUserId();
    final result = await client.rpc(
      'atualizar_meu_perfil',
      params: {
        'novo_nome_completo': fullName.trim(),
        'novo_departamento': department.trim(),
        'novo_telefone': _optionalText(phone),
        'novo_ramal': _optionalText(extension),
        'novo_tema_preferido': themePreference,
        'receber_notificacoes_push': pushNotifications,
        'receber_notificacoes_email': systemEmails,
      },
    );
    return _mapFromRpc(result);
  }

  Future<Map<String, dynamic>> uploadProfilePhoto({
    required Uint8List bytes,
    required String contentType,
  }) async {
    final userId = _requireUserId();
    final validatedType = await _validateImage(bytes, contentType);
    final extension = switch (validatedType) {
      'image/jpeg' => 'jpg',
      'image/png' => 'png',
      'image/webp' => 'webp',
      _ => throw const FormatException('Formato de imagem inválido.'),
    };
    final version = DateTime.now().toUtc().millisecondsSinceEpoch;
    final path = '$userId/avatar_$version.$extension';

    await client.storage
        .from('avatares')
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(
            cacheControl: '3600',
            contentType: validatedType,
            upsert: false,
          ),
        );

    try {
      final result = await client.rpc(
        'definir_foto_perfil',
        params: {'novo_caminho': path},
      );
      final updatedProfile = _mapFromRpc(result);
      final previousPath = updatedProfile.remove('foto_anterior_caminho');
      if (previousPath is String &&
          previousPath.isNotEmpty &&
          previousPath != path) {
        try {
          await client.storage.from('avatares').remove([previousPath]);
        } catch (_) {
          // A referência já aponta para a nova foto. Uma limpeza posterior pode
          // remover o objeto antigo sem afetar o avatar atual.
        }
      }
      return updatedProfile;
    } catch (_) {
      try {
        await client.storage.from('avatares').remove([path]);
      } catch (_) {
        // Preserva a falha original; este objeto não ficou referenciado.
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>> removeProfilePhoto() async {
    final profile = await currentProfile();
    final currentPath = profile['foto_caminho'] as String?;
    final result = await client.rpc(
      'definir_foto_perfil',
      params: {'novo_caminho': null},
    );
    final updatedProfile = _mapFromRpc(result);
    final previousPath = updatedProfile.remove('foto_anterior_caminho');
    final pathToRemove = previousPath is String ? previousPath : currentPath;

    if (pathToRemove != null && pathToRemove.isNotEmpty) {
      try {
        await client.storage.from('avatares').remove([pathToRemove]);
      } catch (_) {
        // O perfil já deixou de apontar para o arquivo. Uma eventual limpeza de
        // órfãos pode removê-lo depois sem quebrar a foto exibida ao usuário.
      }
    }
    return updatedProfile;
  }

  Future<String?> profilePhotoSignedUrl(String? path) async {
    final normalizedPath = path?.trim();
    if (normalizedPath == null || normalizedPath.isEmpty) return null;
    return client.storage
        .from('avatares')
        .createSignedUrl(
          normalizedPath,
          60 * 60,
          cacheNonce: DateTime.now().millisecondsSinceEpoch.toString(),
        );
  }

  String _requireUserId() {
    final id = client.auth.currentUser?.id;
    if (id == null) throw const AuthException('Entre na sua conta.');
    return id;
  }

  String? _optionalText(String? value) {
    final normalized = value?.trim();
    return normalized == null || normalized.isEmpty ? null : normalized;
  }

  String _dateOnly(DateTime value) {
    String twoDigits(int number) => number.toString().padLeft(2, '0');
    return '${value.year}-${twoDigits(value.month)}-${twoDigits(value.day)}';
  }

  Future<String> _validateImage(Uint8List bytes, String declaredType) async {
    if (bytes.isEmpty) {
      throw const FormatException('A imagem selecionada está vazia.');
    }
    if (bytes.length > ImageFileValidation.maxBytes) {
      throw const FormatException('A imagem deve ter no máximo 2 MB.');
    }

    final detectedType = ImageFileValidation.detectContentType(bytes);

    if (detectedType == null || detectedType != declaredType) {
      throw const FormatException(
        'Selecione uma imagem JPEG, PNG ou WebP válida.',
      );
    }
    if (!await ImageFileValidation.canDecode(bytes)) {
      throw const FormatException(
        'A imagem está corrompida ou não pôde ser lida.',
      );
    }
    return detectedType;
  }

  Map<String, dynamic> _mapFromRpc(dynamic result) {
    if (result is Map) return Map<String, dynamic>.from(result);
    throw const FormatException('Resposta de atualização inválida.');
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

  Future<Map<String, dynamic>> updateCompany({
    required String name,
    required String legalName,
    required String taxId,
    String? stateRegistration,
    required String corporateEmail,
    required String phone,
    String? website,
    String? description,
    required String postalCode,
    required String street,
    required String addressNumber,
    String? addressComplement,
    required String district,
    required String city,
    required String state,
  }) async {
    _requireUserId();
    final result = await client.rpc(
      'atualizar_empresa',
      params: {
        'novo_nome': name.trim(),
        'nova_razao_social': legalName.trim(),
        'novo_cnpj': taxId.trim(),
        'nova_inscricao_estadual': _optionalText(stateRegistration),
        'novo_email_corporativo': corporateEmail.trim(),
        'novo_telefone': phone.trim(),
        'novo_site': _optionalText(website),
        'nova_descricao': _optionalText(description) ?? '',
        'novo_cep': postalCode.trim(),
        'novo_logradouro': street.trim(),
        'novo_numero': addressNumber.trim(),
        'novo_complemento': _optionalText(addressComplement),
        'novo_bairro': district.trim(),
        'nova_cidade': city.trim(),
        'novo_estado': state.trim(),
      },
    );
    return _mapFromRpc(result);
  }

  Future<Map<String, dynamic>> uploadCompanyLogo({
    required Uint8List bytes,
    required String contentType,
  }) async {
    _requireUserId();
    final company = await companyOverview();
    final companyId = company['id'];
    if (companyId is! String || companyId.isEmpty) {
      throw const FormatException('Empresa inválida.');
    }

    final validatedType = await _validateImage(bytes, contentType);
    final extension = switch (validatedType) {
      'image/jpeg' => 'jpg',
      'image/png' => 'png',
      'image/webp' => 'webp',
      _ => throw const FormatException('Formato de imagem inválido.'),
    };
    final version = DateTime.now().toUtc().millisecondsSinceEpoch;
    final path = '$companyId/logo_$version.$extension';

    await client.storage
        .from('logos_empresas')
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(
            cacheControl: '3600',
            contentType: validatedType,
            upsert: false,
          ),
        );

    try {
      final result = await client.rpc(
        'definir_logo_empresa',
        params: {'novo_caminho': path},
      );
      final updatedCompany = _mapFromRpc(result);
      final previousPath = updatedCompany.remove('logo_anterior_caminho');
      if (previousPath is String &&
          previousPath.isNotEmpty &&
          previousPath != path) {
        try {
          await client.storage.from('logos_empresas').remove([previousPath]);
        } catch (_) {
          // O vínculo já aponta para a nova logo; a antiga pode ser limpa
          // posteriormente sem afetar a identidade exibida.
        }
      }
      return updatedCompany;
    } catch (_) {
      try {
        await client.storage.from('logos_empresas').remove([path]);
      } catch (_) {
        // Preserva a falha original; o arquivo não ficou referenciado.
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>> removeCompanyLogo() async {
    final company = await companyOverview();
    final currentPath = company['logo_caminho'] as String?;
    final result = await client.rpc(
      'definir_logo_empresa',
      params: {'novo_caminho': null},
    );
    final updatedCompany = _mapFromRpc(result);
    final previousPath = updatedCompany.remove('logo_anterior_caminho');
    final pathToRemove = previousPath is String ? previousPath : currentPath;

    if (pathToRemove != null && pathToRemove.isNotEmpty) {
      try {
        await client.storage.from('logos_empresas').remove([pathToRemove]);
      } catch (_) {
        // A remoção do vínculo já restaurou a marca padrão com segurança.
      }
    }
    return updatedCompany;
  }

  Future<String?> companyLogoSignedUrl(String? path) async {
    final normalizedPath = path?.trim();
    if (normalizedPath == null || normalizedPath.isEmpty) return null;
    return client.storage
        .from('logos_empresas')
        .createSignedUrl(
          normalizedPath,
          60 * 60,
          cacheNonce: DateTime.now().millisecondsSinceEpoch.toString(),
        );
  }

  Future<List<Map<String, dynamic>>> listMembers() => client
      .from('perfis')
      .select(
        '*, tecnicos_areas(area_codigo, areas_suporte(nome, dominio_codigo))',
      )
      .order('criado_em');

  Future<List<Map<String, dynamic>>> listSupportAreas() => client
      .from('areas_suporte')
      .select('codigo, nome, dominio_codigo, ordem')
      .eq('ativo', true)
      .order('ordem');

  Future<List<ProjectItem>> listProjects() async {
    final result = await client.rpc('listar_projetos');
    if (result is! List) {
      throw const FormatException('Lista de projetos inválida.');
    }
    return result
        .whereType<Map>()
        .map((item) => ProjectItem.fromJson(Map<String, dynamic>.from(item)))
        .toList(growable: false);
  }

  Future<List<ProjectParticipant>> listEligibleProjectParticipants(
    String areaCode,
  ) async {
    final result = await client.rpc(
      'listar_participantes_projeto_elegiveis',
      params: {'area_alvo': areaCode.trim()},
    );
    if (result is! List) {
      throw const FormatException('Lista de participantes inválida.');
    }
    return result
        .whereType<Map>()
        .map(
          (item) =>
              ProjectParticipant.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList(growable: false);
  }

  Future<String> saveProject({
    String? projectId,
    required String description,
    required String details,
    required String areaCode,
    required DateTime startDate,
    required DateTime endDate,
    required List<String> participantIds,
  }) async {
    final result = await client.rpc(
      'salvar_projeto',
      params: {
        'nova_descricao': description.trim(),
        'novo_detalhamento': details.trim(),
        'nova_area_codigo': areaCode.trim(),
        'nova_data_inicio': _dateOnly(startDate),
        'nova_data_fim': _dateOnly(endDate),
        'novos_participantes': participantIds,
        'projeto_alvo_id': projectId,
      },
    );
    if (result is! String || result.isEmpty) {
      throw const FormatException('Identificação do projeto inválida.');
    }
    return result;
  }

  Future<List<ProjectTask>> listProjectTasks(String projectId) async {
    final result = await client.rpc(
      'listar_tarefas_projeto',
      params: {'projeto_alvo_id': projectId},
    );
    if (result is! List) {
      throw const FormatException('Lista de tarefas inválida.');
    }
    return result
        .whereType<Map>()
        .map((item) => ProjectTask.fromJson(Map<String, dynamic>.from(item)))
        .toList(growable: false);
  }

  Future<String> createProjectTask({
    required String projectId,
    required String title,
    String? description,
    DateTime? dueAt,
    List<String> assigneeIds = const [],
  }) async {
    final result = await client.rpc(
      'criar_tarefa_projeto',
      params: {
        'projeto_alvo_id': projectId,
        'novo_titulo': title.trim(),
        'nova_descricao': _optionalText(description),
        'novo_prazo_em': dueAt?.toUtc().toIso8601String(),
        'novos_responsaveis': assigneeIds,
      },
    );
    if (result is! String || result.isEmpty) {
      throw const FormatException('Identificação da tarefa inválida.');
    }
    return result;
  }

  Future<void> moveProjectTask({
    required String taskId,
    required ProjectTaskStage stage,
  }) => client.rpc(
    'mover_tarefa_projeto',
    params: {'tarefa_alvo_id': taskId, 'nova_etapa': stage.databaseValue},
  );

  Future<void> updateProjectTaskPlanning({
    required String taskId,
    required DateTime? dueAt,
    required List<String> assigneeIds,
  }) => client.rpc(
    'atualizar_planejamento_tarefa',
    params: {
      'tarefa_alvo_id': taskId,
      'novo_prazo_em': dueAt?.toUtc().toIso8601String(),
      'novos_responsaveis': assigneeIds,
    },
  );

  Future<void> closeProject(String projectId) =>
      client.rpc('encerrar_projeto', params: {'projeto_alvo_id': projectId});

  Future<void> reviewMember({
    required String memberId,
    required String status,
    String role = 'requerente',
    List<String> supportAreas = const [],
  }) => client.rpc(
    'revisar_membro',
    params: {
      'membro_id': memberId,
      'novo_estado': status,
      'novo_papel': role,
      'novas_areas_atuacao': supportAreas,
    },
  );

  Future<Map<String, dynamic>> dashboard({int periodDays = 30}) async {
    final result = await client.rpc(
      'obter_dashboard',
      params: {'periodo_dias': periodDays},
    );
    if (result is! Map) {
      throw const FormatException('Dashboard inválido.');
    }
    return Map<String, dynamic>.from(result);
  }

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

  Future<List<Map<String, dynamic>>> listQueue({
    QueueFilter filter = QueueFilter.allActive,
    int offset = 0,
  }) async {
    final result = await client.rpc(
      'listar_fila_chamados_filtrada',
      params: {
        'filtro': filter.databaseValue,
        'limite_resultados': 50,
        'deslocamento': offset,
      },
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

  Future<TriageCompletionResult> finishAiTriageWithComplement({
    required String triageId,
    String? complement,
    List<TicketAttachment> attachments = const [],
  }) async {
    final userId = _requireUserId();
    if (attachments.length > TicketAttachmentValidation.maxFiles) {
      throw const FormatException('Selecione no máximo 5 anexos.');
    }

    final result = await client.rpc(
      'finalizar_triagem_com_complemento',
      params: {
        'triagem_alvo_id': triageId,
        'novo_complemento': _optionalText(complement),
      },
    );
    final completion = _mapFromRpc(result);
    final ticketId = completion['chamado_id'];
    final complementId = completion['complemento_id'];
    final companyId = completion['empresa_id'];
    if (ticketId is! String ||
        complementId is! String ||
        companyId is! String) {
      throw const FormatException('Resultado do complemento inválido.');
    }

    var sent = 0;
    var failed = 0;
    final baseVersion = DateTime.now().toUtc().millisecondsSinceEpoch;
    for (var index = 0; index < attachments.length; index++) {
      final attachment = attachments[index];
      String? path;
      try {
        final detectedType = TicketAttachmentValidation.detectContentType(
          attachment.bytes,
        );
        if (attachment.bytes.isEmpty ||
            attachment.bytes.length > TicketAttachmentValidation.maxBytes ||
            detectedType == null ||
            detectedType != attachment.contentType) {
          throw const FormatException('Anexo inválido.');
        }
        final extension = TicketAttachmentValidation.extensionFor(detectedType);
        path =
            '$companyId/$ticketId/$userId/'
            'anexo_${baseVersion + index}_${index + 1}.$extension';

        await client.storage
            .from('anexos_chamados')
            .uploadBinary(
              path,
              attachment.bytes,
              fileOptions: FileOptions(
                cacheControl: '3600',
                contentType: detectedType,
                upsert: false,
              ),
            );
        await client.rpc(
          'registrar_anexo_chamado',
          params: {
            'complemento_alvo_id': complementId,
            'chamado_alvo_id': ticketId,
            'novo_nome_arquivo': attachment.fileName.trim(),
            'novo_caminho_arquivo': path,
            'novo_tipo_mime': detectedType,
            'novo_tamanho_bytes': attachment.sizeBytes,
          },
        );
        sent++;
      } catch (_) {
        failed++;
        if (path != null) {
          try {
            await client.storage.from('anexos_chamados').remove([path]);
          } catch (_) {
            // Preserva a falha original; nenhum registro aponta para o objeto.
          }
        }
      }
    }

    return TriageCompletionResult(
      ticketId: ticketId,
      attachmentsSent: sent,
      attachmentsFailed: failed,
    );
  }

  Future<Map<String, dynamic>> ticketDetails(String ticketId) async {
    final result = await client.rpc(
      'obter_detalhes_chamado',
      params: {'chamado_alvo_id': ticketId},
    );
    if (result is! Map) {
      throw const FormatException('Detalhes do chamado inválidos.');
    }
    final details = Map<String, dynamic>.from(result);
    final complements = (details['complementos'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map(Map<String, dynamic>.from)
        .toList(growable: false);

    for (final complement in complements) {
      final attachments = (complement['anexos'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map(Map<String, dynamic>.from)
          .toList(growable: false);
      await Future.wait(
        attachments.map((attachment) async {
          final path = attachment['caminho_arquivo'];
          if (path is! String || path.isEmpty) return;
          try {
            attachment['url_assinada'] = await client.storage
                .from('anexos_chamados')
                .createSignedUrl(path, 60 * 30);
          } catch (_) {
            attachment['url_assinada'] = null;
          }
        }),
      );
      complement['anexos'] = attachments;
    }
    details['complementos'] = complements;
    return details;
  }

  Future<Map<String, dynamic>> setTicketSolutionForecast(
    String ticketId,
    DateTime forecast,
  ) async {
    final result = await client.rpc(
      'definir_previsao_solucao',
      params: {
        'chamado_alvo_id': ticketId,
        'nova_previsao': forecast.toUtc().toIso8601String(),
      },
    );
    return _mapFromRpc(result);
  }

  Future<List<Map<String, dynamic>>> similarTickets(
    String ticketId, {
    int limit = 3,
    int offset = 0,
  }) async {
    final result = await client.rpc(
      'buscar_chamados_semelhantes',
      params: {
        'chamado_alvo_id': ticketId,
        'limite_resultados': limit,
        'deslocamento_resultados': offset,
      },
    );
    return (result as List<dynamic>)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList(growable: false);
  }

  Future<String> proposeTicketSolution(String ticketId, String solution) async {
    final result = await client.rpc(
      'propor_solucao_chamado',
      params: {'chamado_alvo_id': ticketId, 'nova_solucao': solution.trim()},
    );
    if (result is! String) {
      throw const FormatException('Identificador de solução inválido.');
    }
    return result;
  }

  Future<Map<String, dynamic>> addInternalNote(
    String ticketId,
    String content,
  ) async {
    final result = await client.rpc(
      'registrar_nota_interna_chamado',
      params: {'chamado_alvo_id': ticketId, 'novo_conteudo': content.trim()},
    );
    return _mapFromRpc(result);
  }

  Future<List<String>> requestMoreAiSuggestions(String ticketId) async {
    late final FunctionResponse response;
    try {
      response = await client.functions.invoke(
        'triagem-ti',
        body: {'acao': 'sugerir_solucoes', 'chamado_id': ticketId},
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
      throw const TriageException('A IA devolveu sugestões inválidas.');
    }
    final data = Map<String, dynamic>.from(response.data as Map);
    if (response.status < 200 || response.status >= 300) {
      throw TriageException(
        data['erro'] as String? ?? 'Não foi possível gerar novas sugestões.',
        code: data['codigo'] as String?,
      );
    }
    final suggestions = (data['sugestoes'] as List<dynamic>? ?? const [])
        .whereType<String>()
        .toList(growable: false);
    if (suggestions.length != 2) {
      throw const TriageException('A IA devolveu sugestões incompletas.');
    }
    return suggestions;
  }

  Future<void> reviewTicketSolution({
    required String ticketId,
    required bool accepted,
    String? reason,
  }) => client.rpc(
    'avaliar_solucao_chamado',
    params: {
      'chamado_alvo_id': ticketId,
      'solucao_aceita': accepted,
      'justificativa': reason?.trim(),
    },
  );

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
