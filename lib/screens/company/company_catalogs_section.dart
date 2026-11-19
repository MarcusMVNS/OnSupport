import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend_config.dart';
import '../../core/backend/onsupport_repository.dart';
import '../../core/constants/support_areas.dart';
import '../../core/theme/app_palette.dart';
import '../../widgets/app_notification.dart';

/// Cadastros mantidos pelo super-admin na tela de empresa:
/// áreas de atuação próprias e departamentos.

String _friendlyError(Object error) {
  if (error is PostgrestException) return error.message;
  if (error is FormatException) return error.message;
  return 'Não foi possível salvar agora. Tente novamente.';
}

String? _validateName(String? value, {required int max}) {
  final text = value?.trim() ?? '';
  if (text.length < 2) return 'Informe pelo menos 2 caracteres.';
  if (text.length > max) return 'Use no máximo $max caracteres.';
  if (RegExp(r'[\n\r\t]').hasMatch(text)) return 'Use uma única linha.';
  return null;
}

class _CatalogCard extends StatelessWidget {
  const _CatalogCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onAction,
    required this.child,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback? onAction;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = context.appPalette;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: palette.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 12,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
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
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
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
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              FilledButton.icon(
                onPressed: onAction,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(actionLabel),
              ),
            ],
          ),
          const SizedBox(height: 18),
          child,
        ],
      ),
    );
  }
}

class _CatalogRow extends StatelessWidget {
  const _CatalogRow({
    required this.title,
    this.subtitle,
    required this.active,
    required this.onEdit,
    required this.onToggle,
  });

  final String title;
  final String? subtitle;
  final bool active;
  final VoidCallback? onEdit;
  final ValueChanged<bool>? onToggle;

  @override
  Widget build(BuildContext context) {
    final palette = context.appPalette;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      decoration: BoxDecoration(
        color: palette.surfaceContainer,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: palette.cardBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: active ? palette.textPrimary : palette.textSecondary,
                    decoration: active ? null : TextDecoration.lineThrough,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty)
                  Text(
                    subtitle!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 12,
                    ),
                  ),
              ],
            ),
          ),
          Tooltip(
            message: active ? 'Ativo' : 'Inativo',
            child: Switch(value: active, onChanged: onToggle),
          ),
          IconButton(
            tooltip: 'Editar',
            icon: const Icon(Icons.edit_outlined, size: 20),
            onPressed: onEdit,
          ),
        ],
      ),
    );
  }
}

class _EmptyMessage extends StatelessWidget {
  const _EmptyMessage(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Text(
      text,
      style: TextStyle(color: context.appPalette.textSecondary, fontSize: 13),
    ),
  );
}

// ---------------------------------------------------------------------------
// Áreas de atuação

class CompanyAreasCard extends StatefulWidget {
  const CompanyAreasCard({super.key});

  @override
  State<CompanyAreasCard> createState() => _CompanyAreasCardState();
}

class _CompanyAreasCardState extends State<CompanyAreasCard> {
  List<Map<String, dynamic>> _areas = const [];
  List<Map<String, dynamic>> _domains = const [];
  bool _loading = true;
  bool _saving = false;
  String? _error;

  OnSupportRepository? get _repository => BackendConfig.isConfigured
      ? OnSupportRepository(Supabase.instance.client)
      : null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repository = _repository;
    if (repository == null) {
      setState(() {
        _loading = false;
        _error = 'Configure o Supabase para gerenciar as áreas.';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        repository.listCompanyAreas(),
        repository.listSupportDomains(),
      ]);
      if (!mounted) return;
      setState(() {
        _areas = results[0];
        _domains = results[1];
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Não foi possível carregar as áreas de atuação.';
      });
    }
  }

  Future<void> _save({
    String? code,
    required String name,
    String? description,
    required String domain,
    required bool active,
  }) async {
    final repository = _repository;
    if (repository == null || _saving) return;
    setState(() => _saving = true);
    try {
      await repository.saveSupportArea(
        code: code,
        name: name,
        description: description,
        domain: domain,
        active: active,
      );
      if (!mounted) return;
      AppNotification.success(
        context,
        code == null
            ? 'Área de atuação criada.'
            : 'Área de atuação atualizada.',
      );
      await _load();
    } catch (error) {
      if (mounted) AppNotification.error(context, _friendlyError(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _openEditor([Map<String, dynamic>? area]) async {
    final result = await showDialog<_AreaDraft>(
      context: context,
      builder: (_) => _AreaDialog(area: area, domains: _domains),
    );
    if (result == null) return;
    await _save(
      code: area?['codigo'] as String?,
      name: result.name,
      description: result.description,
      domain: result.domain,
      active: result.active,
    );
  }

  @override
  Widget build(BuildContext context) {
    final standard = _areas.where((area) => area['empresa_id'] == null);
    final custom = _areas.where((area) => area['empresa_id'] != null).toList();
    final palette = context.appPalette;
    return _CatalogCard(
      icon: Icons.hub_outlined,
      title: 'Áreas de atuação',
      subtitle: 'Defina áreas próprias da empresa. Elas podem ser atribuídas a técnicos e projetos, e a triagem com IA passa a direcionar chamados para elas.',
      actionLabel: 'Nova área',
      onAction: _loading || _saving || _error != null ? null : _openEditor,
      child: _loading
          ? const LinearProgressIndicator()
          : _error != null
          ? Row(
              children: [
                Expanded(child: _EmptyMessage(_error!)),
                TextButton(onPressed: _load, child: const Text('Recarregar')),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (custom.isEmpty)
                  const _EmptyMessage(
                    'Nenhuma área própria cadastrada. A empresa usa as áreas padrão abaixo.',
                  )
                else
                  for (final area in custom)
                    _CatalogRow(
                      title: area['nome'] as String? ?? '',
                      subtitle: area['descricao'] as String?,
                      active: area['ativo'] == true,
                      onEdit: _saving ? null : () => _openEditor(area),
                      onToggle: _saving
                          ? null
                          : (value) => _save(
                              code: area['codigo'] as String,
                              name: area['nome'] as String,
                              description: area['descricao'] as String?,
                              domain: area['dominio_codigo'] as String,
                              active: value,
                            ),
                    ),
                const SizedBox(height: 12),
                Text(
                  'Áreas padrão (não editáveis)',
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final area in standard)
                      Chip(
                        label: Text(
                          SupportAreas.label(area['codigo'] as String?),
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
              ],
            ),
    );
  }
}

class _AreaDraft {
  const _AreaDraft({
    required this.name,
    required this.description,
    required this.domain,
    required this.active,
  });

  final String name;
  final String? description;
  final String domain;
  final bool active;
}

class _AreaDialog extends StatefulWidget {
  const _AreaDialog({required this.area, required this.domains});

  final Map<String, dynamic>? area;
  final List<Map<String, dynamic>> domains;

  @override
  State<_AreaDialog> createState() => _AreaDialogState();
}

class _AreaDialogState extends State<_AreaDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _nameController = TextEditingController(
    text: widget.area?['nome'] as String? ?? '',
  );
  late final _descriptionController = TextEditingController(
    text: widget.area?['descricao'] as String? ?? '',
  );
  late String _domain = _initialDomain();
  late bool _active = widget.area?['ativo'] as bool? ?? true;

  String _initialDomain() {
    final current = widget.area?['dominio_codigo'] as String?;
    final codes = widget.domains.map((domain) => domain['codigo']).toSet();
    if (current != null && codes.contains(current)) return current;
    if (codes.contains('servicos_gerais')) return 'servicos_gerais';
    return widget.domains.isEmpty
        ? 'servicos_gerais'
        : widget.domains.first['codigo'] as String;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final description = _descriptionController.text.trim();
    Navigator.pop(
      context,
      _AreaDraft(
        name: _nameController.text.trim(),
        description: description.isEmpty ? null : description,
        domain: _domain,
        active: _active,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.area == null ? 'Nova área de atuação' : 'Editar área de atuação',
      ),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _nameController,
                  autofocus: true,
                  maxLength: 60,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Nome *',
                    hintText: 'Ex.: ERP Protheus',
                  ),
                  validator: (value) => _validateName(value, max: 60),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _descriptionController,
                  maxLength: 300,
                  decoration: const InputDecoration(
                    labelText: 'O que esta área atende (opcional)',
                    hintText: 'Ex.: faturamento, notas fiscais e estoque',
                    helperText: 'Ajuda a IA a direcionar os chamados.',
                  ),
                  validator: (value) {
                    final text = value?.trim() ?? '';
                    if (text.isEmpty) return null;
                    if (text.length < 3) return 'Use pelo menos 3 caracteres.';
                    if (RegExp(r'[\n\r\t]').hasMatch(text)) {
                      return 'Use uma única linha.';
                    }
                    return null;
                  },
                ),
                if (widget.domains.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: _domain,
                    decoration: const InputDecoration(labelText: 'Domínio'),
                    items: [
                      for (final domain in widget.domains)
                        DropdownMenuItem(
                          value: domain['codigo'] as String,
                          child: Text(domain['nome'] as String? ?? ''),
                        ),
                    ],
                    onChanged: (value) =>
                        setState(() => _domain = value ?? _domain),
                  ),
                ],
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Área ativa'),
                  subtitle: const Text(
                    'Áreas inativas não recebem novos técnicos, projetos ou chamados.',
                  ),
                  value: _active,
                  onChanged: (value) => setState(() => _active = value),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Salvar')),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Departamentos

class CompanyDepartmentsCard extends StatefulWidget {
  const CompanyDepartmentsCard({super.key});

  @override
  State<CompanyDepartmentsCard> createState() => _CompanyDepartmentsCardState();
}

class _CompanyDepartmentsCardState extends State<CompanyDepartmentsCard> {
  List<Map<String, dynamic>> _departments = const [];
  bool _loading = true;
  bool _saving = false;
  String? _error;

  OnSupportRepository? get _repository => BackendConfig.isConfigured
      ? OnSupportRepository(Supabase.instance.client)
      : null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repository = _repository;
    if (repository == null) {
      setState(() {
        _loading = false;
        _error = 'Configure o Supabase para gerenciar os departamentos.';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final departments = await repository.listDepartments();
      if (!mounted) return;
      setState(() {
        _departments = departments;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Não foi possível carregar os departamentos.';
      });
    }
  }

  Future<void> _save({
    String? id,
    required String name,
    required bool active,
  }) async {
    final repository = _repository;
    if (repository == null || _saving) return;
    setState(() => _saving = true);
    try {
      await repository.saveDepartment(id: id, name: name, active: active);
      if (!mounted) return;
      AppNotification.success(
        context,
        id == null ? 'Departamento criado.' : 'Departamento atualizado.',
      );
      await _load();
    } catch (error) {
      if (mounted) AppNotification.error(context, _friendlyError(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _openEditor([Map<String, dynamic>? department]) async {
    final controller = TextEditingController(
      text: department?['nome'] as String? ?? '',
    );
    final formKey = GlobalKey<FormState>();
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        void submit() {
          if (formKey.currentState?.validate() ?? false) {
            Navigator.pop(dialogContext, controller.text.trim());
          }
        }

        return AlertDialog(
          title: Text(
            department == null ? 'Novo departamento' : 'Editar departamento',
          ),
          content: SizedBox(
            width: 400,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: controller,
                    autofocus: true,
                    maxLength: 80,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Nome *',
                      hintText: 'Ex.: Financeiro',
                    ),
                    validator: (value) => _validateName(value, max: 80),
                    onFieldSubmitted: (_) => submit(),
                  ),
                  if (department != null)
                    Text(
                      'Os perfis que usam este departamento serão atualizados com o novo nome.',
                      style: TextStyle(
                        color: dialogContext.appPalette.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            FilledButton(onPressed: submit, child: const Text('Salvar')),
          ],
        );
      },
    );
    controller.dispose();
    if (name == null) return;
    await _save(
      id: department?['id'] as String?,
      name: name,
      active: department?['ativo'] as bool? ?? true,
    );
  }

  @override
  Widget build(BuildContext context) {
    return _CatalogCard(
      icon: Icons.account_tree_outlined,
      title: 'Departamentos',
      subtitle: 'Com departamentos ativos cadastrados, os membros passam a escolher um deles no perfil.',
      actionLabel: 'Novo departamento',
      onAction: _loading || _saving || _error != null ? null : _openEditor,
      child: _loading
          ? const LinearProgressIndicator()
          : _error != null
          ? Row(
              children: [
                Expanded(child: _EmptyMessage(_error!)),
                TextButton(onPressed: _load, child: const Text('Recarregar')),
              ],
            )
          : _departments.isEmpty
          ? const _EmptyMessage(
              'Nenhum departamento cadastrado. Enquanto a lista estiver vazia, o departamento do perfil é preenchido livremente.',
            )
          : Column(
              children: [
                for (final department in _departments)
                  _CatalogRow(
                    title: department['nome'] as String? ?? '',
                    active: department['ativo'] == true,
                    onEdit: _saving ? null : () => _openEditor(department),
                    onToggle: _saving
                        ? null
                        : (value) => _save(
                            id: department['id'] as String,
                            name: department['nome'] as String,
                            active: value,
                          ),
                  ),
              ],
            ),
    );
  }
}
