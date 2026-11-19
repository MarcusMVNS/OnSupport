import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend_config.dart';
import '../../core/backend/onsupport_repository.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/session/app_session_controller.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_theme_controller.dart';
import '../../widgets/app_bottom_nav_bar.dart';
import '../../widgets/app_notification.dart';
import '../company/company_settings_screen.dart';
import '../login/login_screen.dart';
import '../projects/projects_screen.dart';
import '../tickets/tickets_screen.dart';
import 'avatar_picker.dart';
import 'avatar_selection.dart';
import 'remote_access_card.dart';
import 'profile_validation.dart';

/// Edits an authenticated profile and becomes the only mounted page while the
/// mandatory onboarding is incomplete.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    this.isAdmin = false,
    this.canAccessQueue = false,
    this.onboardingRequired = false,
    this.onProfileCompleted,
  });

  final bool isAdmin;
  final bool canAccessQueue;
  final bool onboardingRequired;
  final Future<void> Function()? onProfileCompleted;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _departmentController = TextEditingController();

  /// Departamentos ativos cadastrados pelo super-admin. Vazio = campo livre.
  List<String> _departmentOptions = const [];
  final _phoneController = TextEditingController();
  final _extensionController = TextEditingController();

  Map<String, dynamic>? _profile;
  AppThemePreference _themePreference = AppThemePreference.system;
  bool _pushNotifications = true;
  bool _systemEmails = false;
  bool _isLoading = true;
  bool _isSaving = false;
  bool _didStartLoading = false;
  String? _loadError;
  String? _photoUrl;
  AvatarSelection? _pendingAvatar;
  bool _removeAvatar = false;
  int _photoRequest = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didStartLoading) return;
    _didStartLoading = true;

    if (!BackendConfig.isConfigured) {
      _isLoading = false;
      _loadError = 'Configure o Supabase para carregar o perfil.';
      return;
    }

    final sessionProfile = AppSessionScope.maybeOf(context)?.profile;
    if (sessionProfile != null) {
      _applyProfile(sessionProfile);
      _isLoading = false;
      unawaited(_loadPhotoUrl(sessionProfile['foto_caminho'] as String?));
    } else {
      unawaited(_loadProfile());
    }
  }

  @override
  void dispose() {
    _photoRequest++;
    _nameController.dispose();
    _emailController.dispose();
    _departmentController.dispose();
    _phoneController.dispose();
    _extensionController.dispose();
    super.dispose();
  }

  OnSupportRepository get _repository =>
      OnSupportRepository(Supabase.instance.client);

  Future<void> _loadProfile() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final profile = await _repository.currentProfile();
      if (!mounted) return;
      _applyProfile(profile);
      setState(() => _isLoading = false);
      await Future.wait([
        _loadPhotoUrl(profile['foto_caminho'] as String?),
        _loadDepartmentOptions(),
      ]);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = _friendlyError(error, loading: true);
      });
    }
  }

  Future<void> _loadDepartmentOptions() async {
    try {
      final rows = await _repository.listDepartments(activeOnly: true);
      if (!mounted) return;
      setState(() {
        _departmentOptions = [
          for (final row in rows)
            if (row['nome'] is String) row['nome'] as String,
        ];
      });
    } catch (_) {
      // Sem a lista, o campo continua livre e o banco valida ao salvar.
    }
  }

  String? _matchingDepartment(String value) {
    final normalized = value.trim().toLowerCase();
    for (final option in _departmentOptions) {
      if (option.toLowerCase() == normalized) return option;
    }
    return null;
  }

  Widget _buildDepartmentField() {
    if (_departmentOptions.isEmpty) {
      return _field(
        controller: _departmentController,
        label: 'Departamento *',
        hint: 'Ex.: Financeiro',
        icon: Icons.account_tree_outlined,
        validator: ProfileValidation.department,
        capitalization: TextCapitalization.words,
        maxLength: 80,
      );
    }
    final current = _departmentController.text.trim();
    final selected = _matchingDepartment(current);
    return DropdownButtonFormField<String>(
      key: ValueKey('departamento-$selected-${_departmentOptions.length}'),
      initialValue: selected,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: 'Departamento *',
        prefixIcon: const Icon(Icons.account_tree_outlined, size: 19),
        helperText: selected == null && current.isNotEmpty
            ? '"$current" não está mais na lista. Selecione um departamento.'
            : null,
        helperMaxLines: 2,
      ),
      items: [
        for (final option in _departmentOptions)
          DropdownMenuItem(value: option, child: Text(option)),
      ],
      validator: (value) =>
          value == null ? 'Selecione o seu departamento.' : null,
      onChanged: (value) {
        if (value == null) return;
        setState(() => _departmentController.text = value);
      },
    );
  }

  void _applyProfile(Map<String, dynamic> profile) {
    _profile = {...?_profile, ...profile};
    _nameController.text = profile['nome_completo'] as String? ?? '';
    _emailController.text =
        profile['email'] as String? ??
        Supabase.instance.client.auth.currentUser?.email ??
        '';
    _departmentController.text = profile['departamento'] as String? ?? '';
    _phoneController.text = profile['telefone'] as String? ?? '';
    _extensionController.text = profile['ramal'] as String? ?? '';
    _pushNotifications = profile['receber_push'] as bool? ?? true;
    _systemEmails = profile['receber_emails'] as bool? ?? false;
    _themePreference = AppThemePreference.fromDatabase(
      profile['tema_preferido'] as String?,
    );
    _pendingAvatar = null;
    _removeAvatar = false;
  }

  Future<void> _loadPhotoUrl(String? path) async {
    final request = ++_photoRequest;
    if (path == null || path.trim().isEmpty) {
      if (mounted && request == _photoRequest) {
        setState(() => _photoUrl = null);
      }
      return;
    }
    try {
      final url = await _repository.profilePhotoSignedUrl(path);
      if (mounted && request == _photoRequest) {
        setState(() => _photoUrl = url);
      }
    } catch (_) {
      if (mounted && request == _photoRequest) {
        setState(() => _photoUrl = null);
      }
    }
  }

  List<({String field, String error})> get _pendingRequirements {
    final items = <({String field, String? error})>[
      (
        field: 'Nome completo',
        error: ProfileValidation.fullName(_nameController.text),
      ),
      (
        field: 'Departamento',
        error: ProfileValidation.department(_departmentController.text),
      ),
      (
        field: 'Telefone',
        error: ProfileValidation.phone(_phoneController.text),
      ),
    ];
    return items
        .where((item) => item.error != null)
        .map((item) => (field: item.field, error: item.error!))
        .toList(growable: false);
  }

  bool get _formHasErrors =>
      _pendingRequirements.isNotEmpty ||
      ProfileValidation.extension(_extensionController.text) != null;

  Future<void> _selectAvatar() async {
    if (_isSaving) return;
    try {
      final selection = await pickAvatarImage();
      if (!mounted || selection == null) return;
      final error = ProfileValidation.validateAvatar(selection.bytes);
      if (error != null) {
        AppNotification.error(context, error);
        return;
      }
      setState(() {
        _pendingAvatar = selection;
        _removeAvatar = false;
      });
    } on AvatarValidationException catch (error) {
      if (mounted) AppNotification.error(context, error.message);
    } on PlatformException catch (_) {
      if (mounted) {
        AppNotification.error(
          context,
          'Não foi possível abrir a imagem selecionada.',
        );
      }
    } catch (_) {
      if (mounted) {
        AppNotification.error(
          context,
          'Não foi possível selecionar a foto. Tente novamente.',
        );
      }
    }
  }

  void _stageAvatarRemoval() {
    setState(() {
      _pendingAvatar = null;
      _removeAvatar = true;
    });
  }

  void _cancelAvatarChange() {
    setState(() {
      _pendingAvatar = null;
      _removeAvatar = false;
    });
  }

  Future<void> _saveProfile() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final formValid = _formKey.currentState?.validate() ?? false;
    if (!formValid || _formHasErrors) {
      AppNotification.error(
        context,
        'Revise os campos destacados antes de salvar.',
      );
      return;
    }

    setState(() => _isSaving = true);
    Map<String, dynamic>? updatedProfile;
    Object? photoError;
    try {
      updatedProfile = await _repository.updateProfile(
        fullName: _nameController.text,
        department: _departmentController.text,
        phone: _phoneController.text,
        extension: _extensionController.text,
        themePreference: _themePreference.databaseValue,
        pushNotifications: _pushNotifications,
        systemEmails: _systemEmails,
      );

      final existingPath = _profile?['foto_caminho'] as String?;
      try {
        if (_pendingAvatar != null) {
          updatedProfile = {
            ...updatedProfile,
            ...await _repository.uploadProfilePhoto(
              bytes: _pendingAvatar!.bytes,
              contentType: _pendingAvatar!.contentType,
            ),
          };
        } else if (_removeAvatar && existingPath != null) {
          updatedProfile = {
            ...updatedProfile,
            ...await _repository.removeProfilePhoto(),
          };
        }
      } catch (error) {
        photoError = error;
      }

      if (!mounted) return;
      final mergedProfile = <String, dynamic>{...?_profile, ...updatedProfile!};
      _applyProfile(mergedProfile);
      setState(() => _isSaving = false);

      final session = AppSessionScope.maybeOf(context);
      session?.themeController.setPreference(_themePreference);
      await _loadPhotoUrl(mergedProfile['foto_caminho'] as String?);

      if (!mounted) return;
      if (photoError == null) {
        AppNotification.success(
          context,
          widget.onboardingRequired
              ? 'Cadastro concluído. Seu acesso foi liberado.'
              : 'Perfil e preferências atualizados.',
        );
      } else {
        AppNotification.info(
          context,
          'Os dados foram salvos, mas a foto não pôde ser atualizada: '
          '${_friendlyError(photoError)}',
        );
      }

      if (widget.onboardingRequired) {
        if (widget.onProfileCompleted != null) {
          await widget.onProfileCompleted!();
        } else {
          session?.acceptProfile(mergedProfile);
        }
      } else {
        session?.acceptProfile(mergedProfile);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      AppNotification.error(context, _friendlyError(error));
    }
  }

  String _friendlyError(Object error, {bool loading = false}) {
    if (error is AuthException) return error.message;
    if (error is StorageException) return error.message;
    if (error is PostgrestException) {
      if (error.message.contains('Dados do perfil inválidos')) {
        return 'Os dados não passaram pela validação. Revise os campos.';
      }
      if (error.message.contains('Perfil indisponível')) {
        return 'Seu perfil não está disponível para atualização.';
      }
      if (error.message.contains('nome de usuário não pode ser alterado')) {
        return 'O nome completo é definido no cadastro e não pode ser alterado.';
      }
      return error.message;
    }
    if (error is FormatException) return error.message;
    if (error is AvatarValidationException) return error.message;
    return loading
        ? 'Não foi possível carregar o perfil. Tente novamente.'
        : 'Não foi possível salvar as alterações. Tente novamente.';
  }

  Future<void> _changePassword() async {
    final values = await showDialog<({String current, String next})>(
      context: context,
      builder: (_) => const _ChangePasswordDialog(),
    );
    if (!mounted || values == null) return;
    setState(() => _isSaving = true);
    try {
      await _repository.changePassword(
        currentPassword: values.current,
        newPassword: values.next,
      );
      if (mounted) {
        AppNotification.success(context, 'Senha atualizada com segurança.');
      }
    } catch (error) {
      if (mounted) AppNotification.error(context, _friendlyError(error));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sair da conta?'),
        content: const Text('Você precisará entrar novamente para continuar.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Sair'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final session = AppSessionScope.maybeOf(context);
    if (session != null) {
      await session.signOut();
      return;
    }
    await _repository.signOut();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil<void>(
      context,
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  void _handleNavigation(int index) {
    if (index == 3) return;
    if (index == 0) {
      Navigator.popUntil(context, (route) => route.isFirst);
    } else if (index == 1) {
      Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) => TicketsScreen(
            isAdmin: widget.isAdmin,
            canAccessQueue: widget.canAccessQueue,
          ),
        ),
      );
    } else if (index == 2 && widget.canAccessQueue) {
      Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) => TicketsScreen(
            isAdmin: widget.isAdmin,
            canAccessQueue: true,
            queueMode: true,
          ),
        ),
      );
    } else if (index == 4 && widget.isAdmin) {
      Navigator.push<void>(
        context,
        MaterialPageRoute<void>(builder: (_) => const CompanySettingsScreen()),
      );
    } else if (index == 5 && widget.canAccessQueue) {
      Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ProjectsScreen(
            isAdmin: widget.isAdmin,
            canAccessQueue: widget.canAccessQueue,
          ),
        ),
      );
    }
  }

  String get _initials {
    final parts = _nameController.text
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2);
    final initials = parts.map((part) => part[0].toUpperCase()).join();
    return initials.isEmpty ? '?' : initials;
  }

  String get _roleLabel => switch (_profile?['papel']) {
    'super_admin' => 'Super-admin',
    'tecnico' => 'Técnico',
    _ => 'Requerente',
  };

  List<String> get _supportAreas {
    final relations = _profile?['tecnicos_areas'] as List<dynamic>? ?? const [];
    return relations
        .whereType<Map>()
        .map((relation) {
          final area = relation['areas_suporte'];
          return area is Map ? area['nome'] : relation['area_codigo'];
        })
        .whereType<String>()
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final navigation = widget.onboardingRequired
        ? null
        : AppBottomNavBar(
            currentIndex: 3,
            showCompanyTab: widget.isAdmin,
            showQueueTab: widget.canAccessQueue,
            showProjectsTab: widget.canAccessQueue,
            onTap: _handleNavigation,
          );
    return PopScope<void>(
      canPop: !widget.onboardingRequired,
      child: Scaffold(
        backgroundColor: context.appPalette.background,
        appBar: _buildAppBar(),
        bottomNavigationBar: navigation,
        body: AppBottomNavBar.frame(
          context,
          navigation,
          SafeArea(child: _buildBody()),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    final palette = context.appPalette;
    return AppBar(
      automaticallyImplyLeading: !widget.onboardingRequired,
      title: Text(
        widget.onboardingRequired ? 'Complete seu cadastro' : 'Perfil',
        style: GoogleFonts.sora(
          color: palette.brandTitle,
          fontSize: 21,
          fontWeight: FontWeight.w700,
        ),
      ),
      actions: widget.onboardingRequired
          ? [
              IconButton(
                tooltip: 'Sair da conta',
                onPressed: _isSaving ? null : _logout,
                icon: const Icon(Icons.logout_rounded),
              ),
              const SizedBox(width: 8),
            ]
          : null,
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Divider(height: 1, color: palette.cardBorder),
      ),
    );
  }

  Widget _buildBody() {
    final palette = context.appPalette;
    if (_isLoading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: palette.primary),
            const SizedBox(height: 16),
            const Text('Carregando seu perfil...'),
          ],
        ),
      );
    }
    if (_loadError != null) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.person_off_outlined, size: 44, color: palette.error),
                const SizedBox(height: 16),
                Text(
                  _loadError!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: palette.textSecondary),
                ),
                if (BackendConfig.isConfigured) ...[
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: _loadProfile,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Tentar novamente'),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    final desktop = MediaQuery.sizeOf(context).width >= 920;
    return Form(
      key: _formKey,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: ListView(
        padding: EdgeInsets.symmetric(
          horizontal: desktop
              ? AppSpacing.marginDesktop
              : AppSpacing.marginMobile,
          vertical: 24,
        ),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1040),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.onboardingRequired) ...[
                    _buildOnboardingNotice(),
                    const SizedBox(height: 20),
                  ],
                  _buildProfileHeader(),
                  const SizedBox(height: 24),
                  if (desktop)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 6, child: _buildPersonalCard()),
                        const SizedBox(width: 20),
                        Expanded(
                          flex: 5,
                          child: Column(
                            children: [
                              _buildPreferencesCard(),
                              if (!widget.onboardingRequired) ...[
                                const SizedBox(height: 20),
                                const RemoteAccessCard(),
                                const SizedBox(height: 20),
                                _buildSecurityCard(),
                              ],
                            ],
                          ),
                        ),
                      ],
                    )
                  else ...[
                    _buildPersonalCard(),
                    const SizedBox(height: 20),
                    _buildPreferencesCard(),
                    if (!widget.onboardingRequired) ...[
                      const SizedBox(height: 20),
                      const RemoteAccessCard(),
                      const SizedBox(height: 20),
                      _buildSecurityCard(),
                    ],
                  ],
                  const SizedBox(height: 24),
                  _buildSaveBar(),
                  if (!widget.onboardingRequired) ...[
                    const SizedBox(height: 16),
                    Center(
                      child: TextButton.icon(
                        onPressed: _isSaving ? null : _logout,
                        icon: Icon(Icons.logout_rounded, color: palette.error),
                        label: Text(
                          'Sair da conta',
                          style: TextStyle(color: palette.error),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOnboardingNotice() {
    final palette = context.appPalette;
    final pending = _pendingRequirements;
    return _Card(
      accentColor: palette.primary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.fact_check_outlined, color: palette.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Conclua o perfil para acessar o OnSupport',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Os menus ficam bloqueados até que todos os dados obrigatórios sejam validados e salvos.',
                      style: TextStyle(
                        color: palette.textSecondary,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child: pending.isEmpty
                ? Row(
                    key: const ValueKey('profile-ready'),
                    children: [
                      Icon(Icons.check_circle_rounded, color: palette.success),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Todos os campos obrigatórios estão válidos. Salve para liberar o acesso.',
                          style: TextStyle(color: palette.success),
                        ),
                      ),
                    ],
                  )
                : Column(
                    key: ValueKey(pending.map((item) => item.field).join()),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pendências (${pending.length})',
                        style: TextStyle(
                          color: palette.textLabel,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...pending.map(
                        (item) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.radio_button_unchecked_rounded,
                                size: 16,
                                color: palette.error,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${item.field}: ${item.error}',
                                  style: TextStyle(
                                    color: palette.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileHeader() {
    final palette = context.appPalette;
    final hasStoredAvatar =
        (_profile?['foto_caminho'] as String?)?.isNotEmpty == true;
    final hasPendingChange = _pendingAvatar != null || _removeAvatar;
    return _Card(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final narrow = constraints.maxWidth < 590;
          final details = Column(
            crossAxisAlignment: narrow
                ? CrossAxisAlignment.center
                : CrossAxisAlignment.start,
            children: [
              Text(
                _nameController.text.trim().isEmpty
                    ? 'Seu perfil'
                    : _nameController.text.trim(),
                textAlign: narrow ? TextAlign.center : TextAlign.start,
                style: GoogleFonts.sora(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                alignment: narrow ? WrapAlignment.center : WrapAlignment.start,
                spacing: 8,
                runSpacing: 8,
                children: [
                  _Badge(icon: Icons.shield_outlined, label: _roleLabel),
                  ..._supportAreas.map(
                    (area) =>
                        _Badge(icon: Icons.category_outlined, label: area),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                alignment: narrow ? WrapAlignment.center : WrapAlignment.start,
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _isSaving ? null : _selectAvatar,
                    icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                    label: Text(
                      hasStoredAvatar || _pendingAvatar != null
                          ? 'Trocar foto'
                          : 'Selecionar foto',
                    ),
                  ),
                  if (_pendingAvatar != null)
                    TextButton(
                      onPressed: _isSaving ? null : _cancelAvatarChange,
                      child: const Text('Cancelar prévia'),
                    ),
                  if (_removeAvatar)
                    TextButton(
                      onPressed: _isSaving ? null : _cancelAvatarChange,
                      child: const Text('Desfazer remoção'),
                    )
                  else if (hasStoredAvatar || _pendingAvatar != null)
                    TextButton.icon(
                      onPressed: _isSaving ? null : _stageAvatarRemoval,
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        color: palette.error,
                        size: 18,
                      ),
                      label: Text(
                        'Remover',
                        style: TextStyle(color: palette.error),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                hasPendingChange
                    ? 'Prévia local. Salve as alterações para confirmar.'
                    : 'JPEG, PNG ou WebP, com no máximo 2 MB.',
                textAlign: narrow ? TextAlign.center : TextAlign.start,
                style: TextStyle(
                  color: hasPendingChange
                      ? palette.brandTitle
                      : palette.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          );
          if (narrow) {
            return Column(
              children: [_buildAvatar(), const SizedBox(height: 18), details],
            );
          }
          return Row(
            children: [
              _buildAvatar(),
              const SizedBox(width: 22),
              Expanded(child: details),
            ],
          );
        },
      ),
    );
  }

  Widget _buildAvatar() {
    final palette = context.appPalette;
    final Widget content;
    if (_pendingAvatar != null && !_removeAvatar) {
      content = Image.memory(
        _pendingAvatar!.bytes,
        fit: BoxFit.cover,
        gaplessPlayback: true,
      );
    } else if (!_removeAvatar && _photoUrl != null) {
      content = Image.network(
        _photoUrl!,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _avatarFallback(palette),
      );
    } else {
      content = _avatarFallback(palette);
    }

    return Container(
      width: 112,
      height: 112,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: palette.surfaceContainer,
        border: Border.all(color: palette.primary, width: 2),
        boxShadow: [
          BoxShadow(
            color: palette.primary.withValues(alpha: 0.2),
            blurRadius: 20,
          ),
        ],
      ),
      child: content,
    );
  }

  Widget _avatarFallback(AppPalette palette) => Center(
    child: Text(
      _initials,
      style: GoogleFonts.sora(
        color: palette.brandTitle,
        fontSize: 32,
        fontWeight: FontWeight.w700,
      ),
    ),
  );

  Widget _buildPersonalCard() {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _SectionTitle(
            icon: Icons.badge_outlined,
            title: 'Dados do perfil',
            subtitle: 'Os campos marcados com * são obrigatórios.',
          ),
          const SizedBox(height: 20),
          _field(
            controller: _nameController,
            label: 'Nome completo *',
            icon: Icons.person_outline_rounded,
            validator: ProfileValidation.fullName,
            capitalization: TextCapitalization.words,
            maxLength: 120,
            readOnly: true,
            helperText: 'Definido no cadastro e não pode ser alterado.',
          ),
          const SizedBox(height: 14),
          _field(
            controller: _emailController,
            label: 'E-mail corporativo',
            icon: Icons.email_outlined,
            readOnly: true,
          ),
          const SizedBox(height: 14),
          _buildDepartmentField(),
          const SizedBox(height: 14),
          _field(
            controller: _phoneController,
            label: 'Telefone *',
            hint: '+55 (11) 98765-4321',
            icon: Icons.phone_outlined,
            validator: ProfileValidation.phone,
            keyboardType: TextInputType.phone,
            maxLength: 24,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s()-]')),
            ],
          ),
          const SizedBox(height: 14),
          _field(
            controller: _extensionController,
            label: 'Ramal (opcional)',
            hint: 'Ex.: 204',
            icon: Icons.dialpad_outlined,
            validator: ProfileValidation.extension,
            keyboardType: TextInputType.number,
            maxLength: 10,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          ),
        ],
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? hint,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
    TextCapitalization capitalization = TextCapitalization.none,
    List<TextInputFormatter>? inputFormatters,
    int? maxLength,
    bool readOnly = false,
    String? helperText,
  }) {
    final palette = context.appPalette;
    return TextFormField(
      controller: controller,
      readOnly: readOnly,
      validator: validator,
      keyboardType: keyboardType,
      textCapitalization: capitalization,
      inputFormatters: inputFormatters,
      maxLength: maxLength,
      onChanged: readOnly ? null : (_) => setState(() {}),
      style: TextStyle(color: palette.textPrimary),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        helperText: helperText,
        counterText: '',
        prefixIcon: Icon(icon, size: 19),
        suffixIcon: readOnly
            ? Icon(
                Icons.lock_outline_rounded,
                size: 18,
                color: palette.textSecondary,
              )
            : null,
        filled: true,
        fillColor: readOnly
            ? palette.surfaceContainer
            : palette.inputBackground,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: palette.inputBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: palette.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: palette.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: palette.error, width: 1.5),
        ),
      ),
    );
  }

  Widget _buildPreferencesCard() {
    final palette = context.appPalette;
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _SectionTitle(
            icon: Icons.tune_rounded,
            title: 'Preferências',
            subtitle: 'Personalize avisos e aparência do sistema.',
          ),
          const SizedBox(height: 20),
          Text(
            'APARÊNCIA',
            style: TextStyle(
              color: palette.textLabel,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SegmentedButton<AppThemePreference>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: AppThemePreference.light,
                  icon: Icon(Icons.light_mode_outlined),
                  label: Text('Claro'),
                ),
                ButtonSegment(
                  value: AppThemePreference.dark,
                  icon: Icon(Icons.dark_mode_outlined),
                  label: Text('Escuro'),
                ),
                ButtonSegment(
                  value: AppThemePreference.system,
                  icon: Icon(Icons.settings_brightness_outlined),
                  label: Text('Sistema'),
                ),
              ],
              selected: {_themePreference},
              onSelectionChanged: _isSaving
                  ? null
                  : (selection) {
                      setState(() => _themePreference = selection.first);
                    },
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _themePreference == AppThemePreference.system
                ? 'Segue automaticamente o modo definido no dispositivo.'
                : 'A preferência será aplicada em todas as telas após salvar.',
            style: TextStyle(color: palette.textSecondary, fontSize: 12),
          ),
          const SizedBox(height: 18),
          Divider(color: palette.cardBorder),
          _preferenceSwitch(
            title: 'Notificações no sistema',
            subtitle: 'Receba alertas de mensagens e mudanças nos chamados.',
            icon: Icons.notifications_active_outlined,
            value: _pushNotifications,
            onChanged: (value) => setState(() => _pushNotifications = value),
          ),
          Divider(color: palette.cardBorder),
          _preferenceSwitch(
            title: 'Atualizações por e-mail',
            subtitle: 'Receba avisos sobre andamento e avaliação de soluções.',
            icon: Icons.mark_email_unread_outlined,
            value: _systemEmails,
            onChanged: (value) => setState(() => _systemEmails = value),
          ),
        ],
      ),
    );
  }

  Widget _preferenceSwitch({
    required String title,
    required String subtitle,
    required IconData icon,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final palette = context.appPalette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, color: palette.brandTitle, size: 21),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(color: palette.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch(value: value, onChanged: _isSaving ? null : onChanged),
        ],
      ),
    );
  }

  Widget _buildSecurityCard() {
    final palette = context.appPalette;
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _SectionTitle(
            icon: Icons.security_rounded,
            title: 'Segurança',
            subtitle: 'Mantenha suas credenciais atualizadas.',
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _isSaving ? null : _changePassword,
            icon: const Icon(Icons.password_rounded),
            label: const Text('Alterar senha'),
            style: OutlinedButton.styleFrom(
              foregroundColor: palette.textPrimary,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSaveBar() {
    final palette = context.appPalette;
    final valid = !_formHasErrors;
    return _Card(
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 14,
        children: [
          Text(
            valid
                ? 'Tudo pronto para salvar.'
                : 'Preencha corretamente os campos obrigatórios.',
            style: TextStyle(
              color: valid ? palette.success : palette.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
          FilledButton.icon(
            onPressed: _isSaving || !valid ? null : _saveProfile,
            icon: _isSaving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Icon(
                    widget.onboardingRequired
                        ? Icons.lock_open_rounded
                        : Icons.save_rounded,
                  ),
            label: Text(
              _isSaving
                  ? 'Salvando...'
                  : widget.onboardingRequired
                  ? 'Salvar e continuar'
                  : 'Salvar alterações',
            ),
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child, this.accentColor});

  final Widget child;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final palette = context.appPalette;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: palette.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accentColor ?? palette.cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final palette = context.appPalette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: palette.primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: palette.primary, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: TextStyle(color: palette.textSecondary, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = context.appPalette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: palette.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.primary.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: palette.brandTitle),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: palette.brandTitle,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _currentController = TextEditingController();
  final _nextController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _currentController.dispose();
    _nextController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Alterar senha'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _passwordField(_currentController, 'Senha atual'),
              const SizedBox(height: 14),
              _passwordField(
                _nextController,
                'Nova senha',
                validator: (value) {
                  if ((value ?? '').length < 8) {
                    return 'Use pelo menos 8 caracteres.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              _passwordField(
                _confirmController,
                'Confirme a nova senha',
                validator: (value) => value != _nextController.text
                    ? 'As senhas não coincidem.'
                    : null,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            if (!(_formKey.currentState?.validate() ?? false)) return;
            Navigator.pop(context, (
              current: _currentController.text,
              next: _nextController.text,
            ));
          },
          child: const Text('Atualizar senha'),
        ),
      ],
    );
  }

  Widget _passwordField(
    TextEditingController controller,
    String label, {
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: _obscure,
      validator:
          validator ??
          (value) => (value ?? '').isEmpty ? 'Preencha este campo.' : null,
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: IconButton(
          tooltip: _obscure ? 'Mostrar senhas' : 'Ocultar senhas',
          onPressed: () => setState(() => _obscure = !_obscure),
          icon: Icon(
            _obscure
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
          ),
        ),
      ),
    );
  }
}
