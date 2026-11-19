import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend_action.dart';
import '../../core/backend/backend_config.dart';
import '../../core/backend/onsupport_repository.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/models/project.dart';
import '../../core/theme/app_palette.dart';
import '../../core/validation/project_validation.dart';
import '../../widgets/app_notification.dart';

class ProjectFormScreen extends StatefulWidget {
  const ProjectFormScreen({super.key, required this.isAdmin, this.project});

  final bool isAdmin;
  final ProjectItem? project;

  @override
  State<ProjectFormScreen> createState() => _ProjectFormScreenState();
}

class _ProjectFormScreenState extends State<ProjectFormScreen>
    with BackendAction<ProjectFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _descriptionController;
  late final TextEditingController _detailsController;

  List<Map<String, dynamic>> _areas = const [];
  List<ProjectParticipant> _eligibleParticipants = const [];
  final Set<String> _selectedParticipantIds = {};
  String? _selectedAreaCode;
  DateTime? _startDate;
  DateTime? _endDate;
  String? _periodError;
  String? _catalogError;
  bool _loadingCatalog = false;
  bool _loadingParticipants = false;
  int _participantRequest = 0;

  bool get _readOnly => !widget.isAdmin || widget.project?.canEdit == false;

  OnSupportRepository get _repository =>
      OnSupportRepository(Supabase.instance.client);

  @override
  void initState() {
    super.initState();
    final project = widget.project;
    _descriptionController = TextEditingController(
      text: project?.description ?? '',
    );
    _detailsController = TextEditingController(text: project?.details ?? '');
    _selectedAreaCode = project?.areaCode;
    _startDate = project?.startDate;
    _endDate = project?.endDate;
    _selectedParticipantIds.addAll(
      project?.participants.map((participant) => participant.id) ?? const [],
    );

    if (!_readOnly) {
      if (BackendConfig.isConfigured) {
        _loadCatalog();
      } else {
        _catalogError = 'Configure o Supabase para editar projetos.';
      }
    }
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _detailsController.dispose();
    super.dispose();
  }

  Future<void> _loadCatalog() async {
    setState(() {
      _loadingCatalog = true;
      _catalogError = null;
    });
    try {
      final areas = await _repository.listSupportAreas();
      if (!mounted) return;
      setState(() => _areas = areas);
      final selectedArea = _selectedAreaCode;
      if (selectedArea != null) {
        await _loadEligibleParticipants(selectedArea, keepSelection: true);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _catalogError =
              'Não foi possível carregar as áreas e os participantes.',
        );
      }
    } finally {
      if (mounted) setState(() => _loadingCatalog = false);
    }
  }

  Future<void> _selectArea(String? areaCode) async {
    if (areaCode == _selectedAreaCode) return;
    setState(() {
      _selectedAreaCode = areaCode;
      _selectedParticipantIds.clear();
      _eligibleParticipants = const [];
    });
    if (areaCode != null) {
      await _loadEligibleParticipants(areaCode);
    }
  }

  Future<void> _loadEligibleParticipants(
    String areaCode, {
    bool keepSelection = false,
  }) async {
    final request = ++_participantRequest;
    setState(() => _loadingParticipants = true);
    try {
      final participants = await _repository.listEligibleProjectParticipants(
        areaCode,
      );
      if (!mounted || request != _participantRequest) return;
      final eligibleIds = participants.map((participant) => participant.id);
      setState(() {
        _eligibleParticipants = participants;
        if (keepSelection) {
          _selectedParticipantIds.retainAll(eligibleIds);
        }
      });
    } catch (_) {
      if (!mounted || request != _participantRequest) return;
      setState(() {
        _eligibleParticipants = const [];
        _selectedParticipantIds.clear();
      });
      AppNotification.error(
        context,
        'Não foi possível carregar os participantes desta área.',
      );
    } finally {
      if (mounted && request == _participantRequest) {
        setState(() => _loadingParticipants = false);
      }
    }
  }

  Future<void> _pickDate({required bool start}) async {
    final now = DateTime.now();
    final current = start ? _startDate : _endDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? (start ? now : (_startDate ?? now)),
      firstDate: DateTime(2000),
      lastDate: DateTime(2200),
      helpText: start ? 'Data de início' : 'Data de fim',
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (start) {
        _startDate = picked;
        if (_endDate != null && _endDate!.isBefore(picked)) {
          _endDate = null;
        }
      } else {
        _endDate = picked;
      }
      _periodError = ProjectValidation.period(_startDate, _endDate);
    });
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final validFields = _formKey.currentState?.validate() ?? false;
    final periodError = ProjectValidation.period(_startDate, _endDate);
    setState(() => _periodError = periodError);
    if (!validFields || periodError != null) return;
    if (_catalogError != null || _loadingParticipants || _loadingCatalog) {
      AppNotification.error(
        context,
        'Aguarde o carregamento dos dados do projeto antes de salvar.',
      );
      return;
    }

    await runBackendAction((repository) async {
      await repository.saveProject(
        projectId: widget.project?.id,
        description: _descriptionController.text,
        details: _detailsController.text,
        areaCode: _selectedAreaCode!,
        startDate: _startDate!,
        endDate: _endDate!,
        participantIds: _selectedParticipantIds.toList(growable: false),
      );
      if (mounted) Navigator.pop(context, true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.sizeOf(context).width > 768;
    return Scaffold(
      backgroundColor: context.appPalette.background,
      appBar: AppBar(
        backgroundColor: context.appPalette.surface,
        foregroundColor: context.appPalette.textPrimary,
        title: Text(
          widget.project == null
              ? 'Novo projeto'
              : _readOnly
              ? 'Consultar projeto'
              : 'Editar projeto',
          style: context.appTextStyles.screenTitle.copyWith(fontSize: 20),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: isDesktop
                ? AppSpacing.marginDesktop
                : AppSpacing.marginMobile,
            vertical: 24,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 860),
              child: _readOnly ? _buildReadOnly() : _buildForm(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildReadOnly() {
    final project = widget.project!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ProjectSection(
          title: project.description,
          icon: Icons.folder_copy_rounded,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ReadOnlyValue(label: 'Área', value: project.areaName),
              const SizedBox(height: 16),
              _ReadOnlyValue(
                label: 'Período',
                value:
                    '${_formatDate(project.startDate)} a ${_formatDate(project.endDate)}',
              ),
              const SizedBox(height: 16),
              _ReadOnlyValue(label: 'Detalhamento', value: project.details),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _ProjectSection(
          title: 'Participantes',
          icon: Icons.groups_2_outlined,
          child: project.participants.isEmpty
              ? Text(
                  'Nenhum participante atribuído.',
                  style: context.appTextStyles.screenSubtitle,
                )
              : Column(
                  children: project.participants
                      .map(
                        (participant) =>
                            _ParticipantTile(participant: participant),
                      )
                      .toList(growable: false),
                ),
        ),
      ],
    );
  }

  Widget _buildForm() {
    return Form(
      key: _formKey,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ProjectSection(
            title: 'Dados do projeto',
            icon: Icons.edit_note_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _descriptionController,
                  validator: ProjectValidation.description,
                  maxLength: ProjectValidation.descriptionMaxLength,
                  textCapitalization: TextCapitalization.sentences,
                  style: context.appTextStyles.inputText,
                  decoration: const InputDecoration(
                    labelText: 'Descrição *',
                    hintText: 'Ex.: Implantação do novo sistema de chamados',
                    prefixIcon: Icon(Icons.short_text_rounded),
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _detailsController,
                  validator: ProjectValidation.details,
                  maxLength: ProjectValidation.detailsMaxLength,
                  minLines: 5,
                  maxLines: 10,
                  textCapitalization: TextCapitalization.sentences,
                  style: context.appTextStyles.inputText,
                  decoration: const InputDecoration(
                    labelText: 'Detalhamento *',
                    hintText: 'Descreva o objetivo e o escopo do projeto.',
                    alignLabelWithHint: true,
                    prefixIcon: Padding(
                      padding: EdgeInsets.only(bottom: 112),
                      child: Icon(Icons.notes_rounded),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                if (_loadingCatalog)
                  const LinearProgressIndicator()
                else if (_catalogError != null)
                  _InlineError(
                    message: _catalogError!,
                    onRetry: BackendConfig.isConfigured ? _loadCatalog : null,
                  )
                else
                  DropdownButtonFormField<String>(
                    initialValue: _selectedAreaCode,
                    validator: ProjectValidation.area,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Área *',
                      prefixIcon: Icon(Icons.hub_outlined),
                    ),
                    items: _areas
                        .map(
                          (area) => DropdownMenuItem<String>(
                            value: area['codigo'] as String,
                            child: Text(
                              area['nome'] as String? ??
                                  area['codigo'] as String,
                            ),
                          ),
                        )
                        .toList(growable: false),
                    onChanged: _selectArea,
                  ),
                const SizedBox(height: 18),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final horizontal = constraints.maxWidth >= 560;
                    final start = _DateField(
                      label: 'Data de início *',
                      value: _startDate,
                      onTap: () => _pickDate(start: true),
                    );
                    final end = _DateField(
                      label: 'Data de fim *',
                      value: _endDate,
                      onTap: () => _pickDate(start: false),
                    );
                    return horizontal
                        ? Row(
                            children: [
                              Expanded(child: start),
                              const SizedBox(width: 14),
                              Expanded(child: end),
                            ],
                          )
                        : Column(
                            children: [start, const SizedBox(height: 14), end],
                          );
                  },
                ),
                if (_periodError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _periodError!,
                    style: TextStyle(
                      color: context.appPalette.error,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          _ProjectSection(
            title: 'Participantes',
            icon: Icons.groups_2_outlined,
            subtitle: 'Super-admins podem participar de qualquer projeto. Somente técnicos da área selecionada são exibidos.',
            child: _buildParticipantSelector(),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed:
                isSubmitting ||
                    _loadingCatalog ||
                    _loadingParticipants ||
                    _catalogError != null
                ? null
                : _save,
            icon: isSubmitting
                ? SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: context.appPalette.textSecondary,
                    ),
                  )
                : const Icon(Icons.save_outlined),
            label: Text(
              isSubmitting
                  ? 'Salvando…'
                  : widget.project == null
                  ? 'Criar projeto'
                  : 'Salvar alterações',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildParticipantSelector() {
    if (_selectedAreaCode == null) {
      return Text(
        'Selecione uma área para carregar os participantes elegíveis.',
        style: context.appTextStyles.screenSubtitle,
      );
    }
    if (_loadingParticipants) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_eligibleParticipants.isEmpty) {
      return Text(
        'Nenhum técnico ou super-admin elegível foi encontrado.',
        style: context.appTextStyles.screenSubtitle,
      );
    }
    return Column(
      children: _eligibleParticipants
          .map(
            (participant) => _ParticipantTile(
              participant: participant,
              selected: _selectedParticipantIds.contains(participant.id),
              onChanged: (selected) {
                setState(() {
                  if (selected) {
                    _selectedParticipantIds.add(participant.id);
                  } else {
                    _selectedParticipantIds.remove(participant.id);
                  }
                });
              },
            ),
          )
          .toList(growable: false),
    );
  }
}

class _ProjectSection extends StatelessWidget {
  const _ProjectSection({
    required this.title,
    required this.icon,
    required this.child,
    this.subtitle,
  });

  final String title;
  final IconData icon;
  final Widget child;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.appPalette.cardBackground,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: context.appPalette.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, color: context.appPalette.brandTitle, size: 22),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  title,
                  style: context.appTextStyles.inputText.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                  ),
                ),
              ),
            ],
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 7),
            Text(subtitle!, style: context.appTextStyles.screenSubtitle),
          ],
          const SizedBox(height: 20),
          child,
        ],
      ),
    );
  }
}

class _ParticipantTile extends StatelessWidget {
  const _ParticipantTile({
    required this.participant,
    this.selected,
    this.onChanged,
  });

  final ProjectParticipant participant;
  final bool? selected;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final roleLabel = participant.isAdmin ? 'Super-admin' : 'Técnico';
    final subtitleParts = <String>[
      if (participant.email != null) participant.email!,
      roleLabel,
    ];
    if (participant.isTechnician && participant.areas.isNotEmpty) {
      subtitleParts.add(participant.areas.join(', '));
    }
    final subtitle = subtitleParts.join(' • ');
    final avatar = CircleAvatar(
      backgroundColor: context.appPalette.primary.withValues(alpha: 0.13),
      foregroundColor: context.appPalette.brandTitle,
      child: Icon(
        participant.isAdmin
            ? Icons.admin_panel_settings_outlined
            : Icons.engineering_outlined,
        size: 20,
      ),
    );

    if (onChanged == null || selected == null) {
      return ListTile(
        contentPadding: EdgeInsets.zero,
        leading: avatar,
        title: Text(participant.name, style: context.appTextStyles.inputText),
        subtitle: Text(subtitle),
      );
    }
    return CheckboxListTile(
      value: selected,
      onChanged: (value) => onChanged!(value == true),
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.trailing,
      secondary: avatar,
      activeColor: context.appPalette.primary,
      title: Text(participant.name, style: context.appTextStyles.inputText),
      subtitle: Text(subtitle),
    );
  }
}

class _ReadOnlyValue extends StatelessWidget {
  const _ReadOnlyValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label.toUpperCase(), style: context.appTextStyles.sectionHeader),
        const SizedBox(height: 6),
        Text(
          value,
          style: context.appTextStyles.inputText.copyWith(height: 1.45),
        ),
      ],
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final DateTime? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: const Icon(Icons.calendar_today_outlined),
          suffixIcon: const Icon(Icons.arrow_drop_down_rounded),
        ),
        child: Text(
          value == null ? 'Selecionar data' : _formatDate(value!),
          style: value == null
              ? context.appTextStyles.inputPlaceholder
              : context.appTextStyles.inputText,
        ),
      ),
    );
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.appPalette.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: context.appPalette.error.withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: context.appPalette.error),
          const SizedBox(width: 9),
          Expanded(child: Text(message)),
          if (onRetry != null)
            TextButton(
              onPressed: onRetry,
              child: const Text('Tentar novamente'),
            ),
        ],
      ),
    );
  }
}

String _formatDate(DateTime date) {
  String twoDigits(int number) => number.toString().padLeft(2, '0');
  return '${twoDigits(date.day)}/${twoDigits(date.month)}/${date.year}';
}
