import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend_config.dart';
import '../../core/backend/onsupport_repository.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/session/app_session_controller.dart';
import '../../core/theme/app_palette.dart';
import '../../widgets/app_bottom_nav_bar.dart';
import '../../widgets/app_notification.dart';
import '../../widgets/app_top_bar.dart';
import '../profile/profile_screen.dart';
import '../projects/projects_screen.dart';
import '../tickets/tickets_screen.dart';
import '../users/user_management_screen.dart';
import 'company_logo_picker.dart';
import 'company_logo_selection.dart';
import 'company_catalogs_section.dart';
import 'company_validation.dart';

/// Cadastro institucional e configurações da empresa, disponível ao
/// super-administrador. Durante o onboarding esta é a única rota montada.
class CompanySettingsScreen extends StatefulWidget {
  const CompanySettingsScreen({
    super.key,
    this.onboardingRequired = false,
    this.onCompanyCompleted,
  });

  final bool onboardingRequired;
  final Future<void> Function()? onCompanyCompleted;

  @override
  State<CompanySettingsScreen> createState() => _CompanySettingsScreenState();
}

class _CompanySettingsScreenState extends State<CompanySettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _legalNameController = TextEditingController();
  final _taxIdController = TextEditingController();
  final _stateRegistrationController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _websiteController = TextEditingController();
  final _postalCodeController = TextEditingController();
  final _streetController = TextEditingController();
  final _numberController = TextEditingController();
  final _complementController = TextEditingController();
  final _districtController = TextEditingController();
  final _cityController = TextEditingController();
  final _stateController = TextEditingController();

  Map<String, dynamic>? _company;
  bool _isLoading = BackendConfig.isConfigured;
  bool _isSaving = false;
  bool _copied = false;
  String? _loadError;
  String? _logoUrl;
  CompanyLogoSelection? _pendingLogo;
  bool _removeLogo = false;
  int _logoRequest = 0;

  OnSupportRepository get _repository =>
      OnSupportRepository(Supabase.instance.client);

  @override
  void initState() {
    super.initState();
    if (BackendConfig.isConfigured) {
      unawaited(_loadCompany());
    } else {
      _isLoading = false;
      _loadError = 'Configure o Supabase para carregar a empresa.';
    }
  }

  @override
  void dispose() {
    _logoRequest++;
    for (final controller in <TextEditingController>[
      _nameController,
      _legalNameController,
      _taxIdController,
      _stateRegistrationController,
      _descriptionController,
      _emailController,
      _phoneController,
      _websiteController,
      _postalCodeController,
      _streetController,
      _numberController,
      _complementController,
      _districtController,
      _cityController,
      _stateController,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadCompany() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final company = await _repository.companyOverview();
      if (!mounted) return;
      _applyCompany(company);
      setState(() => _isLoading = false);
      await _loadLogoUrl(company['logo_caminho'] as String?);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = _friendlyError(error, loading: true);
      });
    }
  }

  void _applyCompany(Map<String, dynamic> company) {
    _company = {...?_company, ...company};
    _nameController.text = company['nome'] as String? ?? '';
    _legalNameController.text = company['razao_social'] as String? ?? '';
    _taxIdController.text = company['cnpj'] as String? ?? '';
    _stateRegistrationController.text =
        company['inscricao_estadual'] as String? ?? '';
    _descriptionController.text = company['descricao'] as String? ?? '';
    _emailController.text = company['email_corporativo'] as String? ?? '';
    _phoneController.text = company['telefone'] as String? ?? '';
    _websiteController.text = company['site'] as String? ?? '';
    _postalCodeController.text = company['cep'] as String? ?? '';
    _streetController.text = company['logradouro'] as String? ?? '';
    _numberController.text = company['numero'] as String? ?? '';
    _complementController.text = company['complemento'] as String? ?? '';
    _districtController.text = company['bairro'] as String? ?? '';
    _cityController.text = company['cidade'] as String? ?? '';
    _stateController.text = company['estado'] as String? ?? '';
    _pendingLogo = null;
    _removeLogo = false;
  }

  Future<void> _loadLogoUrl(String? path) async {
    final request = ++_logoRequest;
    if (path == null || path.trim().isEmpty) {
      if (mounted && request == _logoRequest) {
        setState(() => _logoUrl = null);
      }
      return;
    }
    try {
      final url = await _repository.companyLogoSignedUrl(path);
      if (mounted && request == _logoRequest) {
        setState(() => _logoUrl = url);
      }
    } catch (_) {
      if (mounted && request == _logoRequest) {
        setState(() => _logoUrl = null);
      }
    }
  }

  List<({String field, String error})> get _pendingRequirements {
    final items = <({String field, String? error})>[
      (
        field: 'Nome da empresa',
        error: CompanyValidation.tradeName(_nameController.text),
      ),
      (
        field: 'Razão social',
        error: CompanyValidation.legalName(_legalNameController.text),
      ),
      (field: 'CNPJ', error: CompanyValidation.taxId(_taxIdController.text)),
      (
        field: 'E-mail corporativo',
        error: CompanyValidation.corporateEmail(_emailController.text),
      ),
      (
        field: 'Telefone',
        error: CompanyValidation.phone(_phoneController.text),
      ),
      (
        field: 'CEP',
        error: CompanyValidation.postalCode(_postalCodeController.text),
      ),
      (
        field: 'Logradouro',
        error: CompanyValidation.street(_streetController.text),
      ),
      (
        field: 'Número',
        error: CompanyValidation.addressNumber(_numberController.text),
      ),
      (
        field: 'Bairro',
        error: CompanyValidation.district(_districtController.text),
      ),
      (field: 'Cidade', error: CompanyValidation.city(_cityController.text)),
      (field: 'UF', error: CompanyValidation.state(_stateController.text)),
    ];
    return items
        .where((item) => item.error != null)
        .map((item) => (field: item.field, error: item.error!))
        .toList(growable: false);
  }

  bool get _formHasErrors =>
      _pendingRequirements.isNotEmpty ||
      CompanyValidation.stateRegistration(_stateRegistrationController.text) !=
          null ||
      CompanyValidation.description(_descriptionController.text) != null ||
      CompanyValidation.website(_websiteController.text) != null ||
      CompanyValidation.addressComplement(_complementController.text) != null;

  Future<void> _selectLogo() async {
    if (_isSaving) return;
    try {
      final selection = await pickCompanyLogo();
      if (!mounted || selection == null) return;
      final error = CompanyValidation.validateLogo(selection.bytes);
      if (error != null) {
        AppNotification.error(context, error);
        return;
      }
      setState(() {
        _pendingLogo = selection;
        _removeLogo = false;
      });
    } on CompanyLogoValidationException catch (error) {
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
          'Não foi possível selecionar a logo. Tente novamente.',
        );
      }
    }
  }

  void _stageLogoRemoval() {
    setState(() {
      _pendingLogo = null;
      _removeLogo = true;
    });
  }

  void _cancelLogoChange() {
    setState(() {
      _pendingLogo = null;
      _removeLogo = false;
    });
  }

  Future<void> _saveCompany() async {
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
    final pendingLogo = _pendingLogo;
    final pendingLogoRemoval = _removeLogo;
    Map<String, dynamic>? updatedCompany;
    Object? logoError;
    try {
      updatedCompany = await _repository.updateCompany(
        name: _nameController.text,
        legalName: _legalNameController.text,
        taxId: _taxIdController.text,
        stateRegistration: _stateRegistrationController.text,
        corporateEmail: _emailController.text,
        phone: _phoneController.text,
        website: _websiteController.text,
        description: _descriptionController.text,
        postalCode: _postalCodeController.text,
        street: _streetController.text,
        addressNumber: _numberController.text,
        addressComplement: _complementController.text,
        district: _districtController.text,
        city: _cityController.text,
        state: _stateController.text,
      );

      final existingPath = _company?['logo_caminho'] as String?;
      try {
        if (_pendingLogo != null) {
          updatedCompany = {
            ...updatedCompany,
            ...await _repository.uploadCompanyLogo(
              bytes: _pendingLogo!.bytes,
              contentType: _pendingLogo!.contentType,
            ),
          };
        } else if (_removeLogo && existingPath != null) {
          updatedCompany = {
            ...updatedCompany,
            ...await _repository.removeCompanyLogo(),
          };
        }
      } catch (error) {
        logoError = error;
      }

      if (!mounted) return;
      final mergedCompany = <String, dynamic>{...?_company, ...?updatedCompany};
      _applyCompany(mergedCompany);
      setState(() {
        _isSaving = false;
        if (logoError != null) {
          _pendingLogo = pendingLogo;
          _removeLogo = pendingLogoRemoval;
        }
      });
      await _loadLogoUrl(mergedCompany['logo_caminho'] as String?);

      if (!mounted) return;
      if (logoError == null) {
        AppNotification.success(
          context,
          widget.onboardingRequired
              ? 'Cadastro da empresa concluído. O acesso foi liberado.'
              : 'Dados da empresa atualizados.',
        );
      } else {
        AppNotification.info(
          context,
          'Os dados foram salvos, mas a logo não pôde ser atualizada: '
          '${_friendlyError(logoError)}',
        );
      }

      final session = AppSessionScope.maybeOf(context);
      final completionCallback = widget.onCompanyCompleted;
      if (widget.onboardingRequired && completionCallback != null) {
        await completionCallback();
      } else {
        await session?.refreshProfile();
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
      if (error.code == '23505') {
        if (error.message.contains('empresas_nome_normalizado_key') ||
            error.details.toString().contains(
              'empresas_nome_normalizado_key',
            )) {
          return 'Já existe uma empresa cadastrada com este nome.';
        }
        return 'Este CNPJ já está vinculado a outra empresa.';
      }
      if (error.message.contains('nome da empresa não pode ser alterado')) {
        return 'O nome da empresa é definido no cadastro e não pode ser alterado.';
      }
      if (error.message.contains('Dados da empresa inválidos')) {
        return 'Os dados não passaram pela validação. Revise os campos.';
      }
      if (error.message.contains('Acesso de super-admin')) {
        return 'Somente um super-admin pode alterar os dados da empresa.';
      }
      return error.message;
    }
    if (error is FormatException) return error.message;
    if (error is CompanyLogoValidationException) return error.message;
    return loading
        ? 'Não foi possível carregar a empresa. Tente novamente.'
        : 'Não foi possível salvar as alterações. Tente novamente.';
  }

  Future<void> _logout() async {
    final session = AppSessionScope.maybeOf(context);
    if (session != null) {
      await session.signOut();
    } else {
      await _repository.signOut();
    }
  }

  void _copyCompanyCode() {
    final code = _company?['codigo'] as String?;
    if (code == null || code.isEmpty) return;
    Clipboard.setData(ClipboardData(text: code));
    setState(() => _copied = true);
    AppNotification.info(context, 'Código $code copiado.');
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  void _handleNavigation(int index) {
    if (index == 4) return;
    if (index == 0) {
      Navigator.popUntil(context, (route) => route.isFirst);
    } else if (index == 1 || index == 2) {
      Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) => TicketsScreen(
            isAdmin: true,
            canAccessQueue: true,
            queueMode: index == 2,
          ),
        ),
      );
    } else if (index == 3) {
      Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) =>
              const ProfileScreen(isAdmin: true, canAccessQueue: true),
        ),
      );
    } else if (index == 5) {
      Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) =>
              const ProjectsScreen(isAdmin: true, canAccessQueue: true),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.appPalette;
    final navigation = widget.onboardingRequired
        ? null
        : AppBottomNavBar(
            showCompanyTab: true,
            showQueueTab: true,
            showProjectsTab: true,
            currentIndex: 4,
            onTap: _handleNavigation,
          );
    return Scaffold(
      backgroundColor: palette.background,
      appBar: widget.onboardingRequired ? null : const AppTopBar(),
      bottomNavigationBar: navigation,
      body: AppBottomNavBar.frame(
        context,
        navigation,
        Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 340,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0, -0.7),
                      radius: 1,
                      colors: [
                        palette.primary.withValues(alpha: 0.09),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    final palette = context.appPalette;
    if (_isLoading && _company == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_loadError != null && _company == null) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.business_outlined, size: 46, color: palette.error),
                const SizedBox(height: 16),
                Text(
                  _loadError!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: palette.textSecondary),
                ),
                if (BackendConfig.isConfigured) ...[
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: _loadCompany,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Tentar novamente'),
                  ),
                ],
                if (widget.onboardingRequired) ...[
                  const SizedBox(height: 12),
                  TextButton.icon(
                    onPressed: _logout,
                    icon: const Icon(Icons.logout_rounded),
                    label: const Text('Sair da conta'),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    final desktop = MediaQuery.sizeOf(context).width >= 960;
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
              constraints: const BoxConstraints(maxWidth: 1120),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_isLoading) ...[
                    const LinearProgressIndicator(),
                    const SizedBox(height: 16),
                  ],
                  if (widget.onboardingRequired) ...[
                    _buildOnboardingNotice(),
                    const SizedBox(height: 20),
                  ],
                  _buildHeader(),
                  const SizedBox(height: 20),
                  if (desktop)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 6,
                          child: Column(
                            children: [
                              _buildInstitutionalCard(),
                              const SizedBox(height: 20),
                              _buildAddressCard(),
                            ],
                          ),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          flex: 5,
                          child: Column(
                            children: [
                              _buildContactCard(),
                              if (!widget.onboardingRequired) ...[
                                const SizedBox(height: 20),
                                _buildOperationCard(),
                              ],
                            ],
                          ),
                        ),
                      ],
                    )
                  else ...[
                    _buildInstitutionalCard(),
                    const SizedBox(height: 20),
                    _buildContactCard(),
                    const SizedBox(height: 20),
                    _buildAddressCard(),
                    if (!widget.onboardingRequired) ...[
                      const SizedBox(height: 20),
                      _buildOperationCard(),
                    ],
                  ],
                  const SizedBox(height: 24),
                  _buildSaveBar(),
                  if (!widget.onboardingRequired) ...[
                    const SizedBox(height: 28),
                    if (desktop)
                      const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: CompanyAreasCard()),
                          SizedBox(width: 20),
                          Expanded(child: CompanyDepartmentsCard()),
                        ],
                      )
                    else ...[
                      const CompanyAreasCard(),
                      const SizedBox(height: 20),
                      const CompanyDepartmentsCard(),
                    ],
                  ],
                  if (widget.onboardingRequired) ...[
                    const SizedBox(height: 14),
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
    return _CompanyCard(
      accentColor: palette.primary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.domain_verification_outlined, color: palette.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Conclua o cadastro da empresa',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'O acesso administrativo fica bloqueado até que os dados essenciais sejam validados e salvos.',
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
                    key: const ValueKey('company-ready'),
                    children: [
                      Icon(Icons.check_circle_rounded, color: palette.success),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Todos os campos obrigatórios estão válidos. Salve para liberar o sistema.',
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

  Widget _buildHeader() {
    final palette = context.appPalette;
    final hasStoredLogo =
        (_company?['logo_caminho'] as String?)?.isNotEmpty == true;
    final hasPendingChange = _pendingLogo != null || _removeLogo;
    return _CompanyCard(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final narrow = constraints.maxWidth < 650;
          final details = Column(
            crossAxisAlignment: narrow
                ? CrossAxisAlignment.center
                : CrossAxisAlignment.start,
            children: [
              Text(
                _nameController.text.trim().isEmpty
                    ? 'Identidade da empresa'
                    : _nameController.text.trim(),
                textAlign: narrow ? TextAlign.center : TextAlign.start,
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                'Use uma imagem quadrada ou horizontal com fundo transparente para melhor resultado.',
                textAlign: narrow ? TextAlign.center : TextAlign.start,
                style: TextStyle(color: palette.textSecondary, height: 1.35),
              ),
              const SizedBox(height: 14),
              Wrap(
                alignment: narrow ? WrapAlignment.center : WrapAlignment.start,
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _isSaving ? null : _selectLogo,
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    label: Text(
                      hasStoredLogo || _pendingLogo != null
                          ? 'Trocar logo'
                          : 'Selecionar logo',
                    ),
                  ),
                  if (_pendingLogo != null)
                    TextButton(
                      onPressed: _isSaving ? null : _cancelLogoChange,
                      child: const Text('Cancelar prévia'),
                    ),
                  if (_removeLogo)
                    TextButton(
                      onPressed: _isSaving ? null : _cancelLogoChange,
                      child: const Text('Desfazer remoção'),
                    )
                  else if (hasStoredLogo || _pendingLogo != null)
                    TextButton.icon(
                      onPressed: _isSaving ? null : _stageLogoRemoval,
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        color: palette.error,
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
              if ((_company?['codigo'] as String?)?.isNotEmpty == true) ...[
                const SizedBox(height: 12),
                _buildCompanyCode(),
              ],
            ],
          );

          if (narrow) {
            return Column(
              children: [_buildLogo(), const SizedBox(height: 18), details],
            );
          }
          return Row(
            children: [
              _buildLogo(),
              const SizedBox(width: 24),
              Expanded(child: details),
            ],
          );
        },
      ),
    );
  }

  Widget _buildLogo() {
    final palette = context.appPalette;
    final Widget content;
    if (_pendingLogo != null && !_removeLogo) {
      content = Image.memory(
        _pendingLogo!.bytes,
        fit: BoxFit.contain,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => _logoFallback(),
      );
    } else if (!_removeLogo && _logoUrl != null) {
      content = Image.network(
        _logoUrl!,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => _logoFallback(),
      );
    } else {
      content = _logoFallback();
    }
    return Container(
      width: 132,
      height: 112,
      padding: const EdgeInsets.all(10),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: palette.surfaceContainer,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.primary, width: 2),
        boxShadow: [
          BoxShadow(
            color: palette.primary.withValues(alpha: 0.16),
            blurRadius: 20,
          ),
        ],
      ),
      child: content,
    );
  }

  Widget _logoFallback() => Center(
    child: Text(
      _companyInitials,
      style: TextStyle(
        color: context.appPalette.brandTitle,
        fontSize: 30,
        fontWeight: FontWeight.w800,
      ),
    ),
  );

  Widget _buildCompanyCode() {
    final palette = context.appPalette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: palette.inputBackground,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: palette.inputBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              'Código: ${_company?['codigo']}',
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.textPrimary,
                fontFamily: 'monospace',
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 6),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Copiar código',
            onPressed: _copyCompanyCode,
            icon: Icon(
              _copied ? Icons.check_circle_rounded : Icons.copy_rounded,
              size: 18,
              color: _copied ? palette.success : palette.brandTitle,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInstitutionalCard() => _CompanyCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionTitle(
          icon: Icons.apartment_rounded,
          title: 'Dados institucionais',
          subtitle: 'Os campos marcados com * são obrigatórios.',
        ),
        const SizedBox(height: 20),
        _field(
          controller: _nameController,
          label: 'Nome da empresa *',
          icon: Icons.business_outlined,
          validator: CompanyValidation.tradeName,
          capitalization: TextCapitalization.words,
          maxLength: 120,
          readOnly: true,
          helperText: 'Definido no cadastro e não pode ser alterado.',
        ),
        const SizedBox(height: 14),
        _field(
          controller: _legalNameController,
          label: 'Razão social *',
          hint: 'Ex.: Acme Tecnologia Ltda.',
          icon: Icons.account_balance_outlined,
          validator: CompanyValidation.legalName,
          capitalization: TextCapitalization.words,
          maxLength: 160,
        ),
        const SizedBox(height: 14),
        _fieldRow(
          _field(
            controller: _taxIdController,
            label: 'CNPJ *',
            hint: '00.000.000/0000-00',
            icon: Icons.badge_outlined,
            validator: CompanyValidation.taxId,
            keyboardType: TextInputType.number,
            maxLength: 18,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9./-]')),
            ],
          ),
          _field(
            controller: _stateRegistrationController,
            label: 'Inscrição estadual (opcional)',
            icon: Icons.assignment_ind_outlined,
            validator: CompanyValidation.stateRegistration,
            maxLength: 30,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9.\-/ ]')),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _field(
          controller: _descriptionController,
          label: 'Descrição institucional (opcional)',
          hint: 'Descreva brevemente a atuação da empresa.',
          icon: Icons.notes_rounded,
          validator: CompanyValidation.description,
          capitalization: TextCapitalization.sentences,
          maxLength: 500,
          maxLines: 4,
        ),
      ],
    ),
  );

  Widget _buildContactCard() => _CompanyCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionTitle(
          icon: Icons.contact_phone_outlined,
          title: 'Contato',
          subtitle: 'Canais institucionais usados na operação do suporte.',
        ),
        const SizedBox(height: 20),
        _field(
          controller: _emailController,
          label: 'E-mail corporativo *',
          hint: 'contato@empresa.com.br',
          icon: Icons.email_outlined,
          validator: CompanyValidation.corporateEmail,
          keyboardType: TextInputType.emailAddress,
          maxLength: 254,
        ),
        const SizedBox(height: 14),
        _field(
          controller: _phoneController,
          label: 'Telefone *',
          hint: '+55 (11) 3333-4444',
          icon: Icons.phone_outlined,
          validator: CompanyValidation.phone,
          keyboardType: TextInputType.phone,
          maxLength: 24,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s()-]')),
          ],
        ),
        const SizedBox(height: 14),
        _field(
          controller: _websiteController,
          label: 'Site (opcional)',
          hint: 'empresa.com.br',
          icon: Icons.language_rounded,
          validator: CompanyValidation.website,
          keyboardType: TextInputType.url,
          maxLength: 200,
        ),
      ],
    ),
  );

  Widget _buildAddressCard() => _CompanyCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionTitle(
          icon: Icons.location_on_outlined,
          title: 'Endereço',
          subtitle: 'Opcional. Preencha somente os dados que desejar.',
        ),
        const SizedBox(height: 20),
        _field(
          controller: _postalCodeController,
          label: 'CEP (opcional)',
          hint: '00000-000',
          icon: Icons.pin_drop_outlined,
          validator: CompanyValidation.postalCode,
          keyboardType: TextInputType.number,
          maxLength: 9,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9-]')),
          ],
        ),
        const SizedBox(height: 14),
        _fieldRow(
          _field(
            controller: _streetController,
            label: 'Logradouro (opcional)',
            hint: 'Rua, avenida ou rodovia',
            icon: Icons.signpost_outlined,
            validator: CompanyValidation.street,
            capitalization: TextCapitalization.words,
            maxLength: 160,
          ),
          _field(
            controller: _numberController,
            label: 'Número (opcional)',
            hint: 'Ex.: 120 ou S/N',
            icon: Icons.numbers_rounded,
            validator: CompanyValidation.addressNumber,
            maxLength: 20,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9.\-/ ]')),
            ],
          ),
          secondFlex: 2,
          firstFlex: 5,
        ),
        const SizedBox(height: 14),
        _field(
          controller: _complementController,
          label: 'Complemento (opcional)',
          hint: 'Sala, bloco ou referência',
          icon: Icons.add_location_alt_outlined,
          validator: CompanyValidation.addressComplement,
          capitalization: TextCapitalization.sentences,
          maxLength: 100,
        ),
        const SizedBox(height: 14),
        _field(
          controller: _districtController,
          label: 'Bairro (opcional)',
          icon: Icons.holiday_village_outlined,
          validator: CompanyValidation.district,
          capitalization: TextCapitalization.words,
          maxLength: 100,
        ),
        const SizedBox(height: 14),
        _fieldRow(
          _field(
            controller: _cityController,
            label: 'Cidade (opcional)',
            icon: Icons.location_city_outlined,
            validator: CompanyValidation.city,
            capitalization: TextCapitalization.words,
            maxLength: 100,
          ),
          _field(
            controller: _stateController,
            label: 'UF (opcional)',
            hint: 'SP',
            icon: Icons.map_outlined,
            validator: CompanyValidation.state,
            capitalization: TextCapitalization.characters,
            maxLength: 2,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z]')),
              _UpperCaseTextFormatter(),
            ],
          ),
          firstFlex: 5,
          secondFlex: 2,
        ),
      ],
    ),
  );

  Widget _buildOperationCard() {
    final palette = context.appPalette;
    return _CompanyCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _SectionTitle(
            icon: Icons.monitor_heart_outlined,
            title: 'Operação no OnSupport',
            subtitle: 'Informações atualizadas diretamente da organização.',
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _Metric(
                label: 'Usuários vinculados',
                value: '${_company?['total_usuarios'] ?? 0}',
                icon: Icons.group_outlined,
              ),
              _Metric(
                label: 'Chamados ativos',
                value: '${_company?['chamados_ativos'] ?? 0}',
                icon: Icons.confirmation_number_outlined,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Empresa cadastrada em $_creationDate',
            style: TextStyle(color: palette.textSecondary, fontSize: 12),
          ),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: () => Navigator.push<void>(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const UserManagementScreen(),
              ),
            ),
            icon: const Icon(Icons.manage_accounts_outlined),
            label: const Text('Gerenciar usuários e acessos'),
          ),
        ],
      ),
    );
  }

  Widget _fieldRow(
    Widget first,
    Widget second, {
    int firstFlex = 1,
    int secondFlex = 1,
  }) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < 560) {
        return Column(children: [first, const SizedBox(height: 14), second]);
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: firstFlex, child: first),
          const SizedBox(width: 14),
          Expanded(flex: secondFlex, child: second),
        ],
      );
    },
  );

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
    int maxLines = 1,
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
      maxLines: maxLines,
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
        alignLabelWithHint: maxLines > 1,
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

  Widget _buildSaveBar() {
    final palette = context.appPalette;
    final valid = !_formHasErrors;
    return _CompanyCard(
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
            onPressed: _isSaving || !valid ? null : _saveCompany,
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
                  ? 'Salvar e liberar acesso'
                  : 'Salvar alterações',
            ),
          ),
        ],
      ),
    );
  }

  String get _companyInitials {
    final words = _nameController.text
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .take(2);
    final result = words.map((word) => word[0].toUpperCase()).join();
    return result.isEmpty ? 'ON' : result;
  }

  String get _creationDate {
    final raw = _company?['criado_em'] as String?;
    final date = raw == null ? null : DateTime.tryParse(raw)?.toLocal();
    if (date == null) return '—';
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year}';
  }
}

class _CompanyCard extends StatelessWidget {
  const _CompanyCard({required this.child, this.accentColor});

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

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value, required this.icon});

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final palette = context.appPalette;
    return Container(
      constraints: const BoxConstraints(minWidth: 150),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.cardBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: palette.brandTitle),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              Text(
                label,
                style: TextStyle(color: palette.textSecondary, fontSize: 11),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) => newValue.copyWith(text: newValue.text.toUpperCase());
}
