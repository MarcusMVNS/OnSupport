import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend_config.dart';
import '../../core/backend/onsupport_repository.dart';
import '../../core/models/remote_access.dart';
import '../../core/theme/app_palette.dart';
import '../../widgets/app_notification.dart';

/// Cartão do perfil para informar a ferramenta e o código de acesso remoto.
/// O código só é exibido ao técnico nos chamados que ele pode atender.
class RemoteAccessCard extends StatefulWidget {
  const RemoteAccessCard({super.key});

  @override
  State<RemoteAccessCard> createState() => _RemoteAccessCardState();
}

class _RemoteAccessCardState extends State<RemoteAccessCard> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  String? _platform;
  String? _savedPlatform;
  String _savedCode = '';
  bool _loading = true;
  bool _saving = false;

  OnSupportRepository? get _repository => BackendConfig.isConfigured
      ? OnSupportRepository(Supabase.instance.client)
      : null;

  bool get _changed =>
      _platform != _savedPlatform || _codeController.text.trim() != _savedCode;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final repository = _repository;
    if (repository == null) {
      setState(() => _loading = false);
      return;
    }
    try {
      final row = await repository.myRemoteAccess();
      if (!mounted) return;
      setState(() {
        _savedPlatform = row?['plataforma'] as String?;
        _savedCode = row == null
            ? ''
            : RemoteAccess.format(_savedPlatform, row['codigo'] as String);
        _platform = _savedPlatform;
        _codeController.text = _savedCode;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    final repository = _repository;
    if (repository == null || _saving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      final clearing = _platform == null;
      await repository.saveRemoteAccess(
        platform: _platform,
        code: clearing ? null : _codeController.text,
      );
      if (!mounted) return;
      AppNotification.success(
        context,
        clearing ? 'Acesso remoto removido.' : 'Acesso remoto salvo.',
      );
      await _load();
    } on PostgrestException catch (error) {
      if (mounted) AppNotification.error(context, error.message);
    } catch (_) {
      if (mounted) {
        AppNotification.error(context, 'Não foi possível salvar agora.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.appPalette;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: palette.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.cardBorder),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: palette.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.screen_share_outlined,
                    color: palette.primary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Acesso remoto',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Visível somente para a equipe técnica que atende seus chamados. Nunca informe a senha da ferramenta.',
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
            const SizedBox(height: 16),
            if (_loading)
              const LinearProgressIndicator()
            else ...[
              DropdownButtonFormField<String?>(
                initialValue: _platform,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Plataforma',
                  prefixIcon: Icon(Icons.devices_outlined, size: 19),
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Não informar'),
                  ),
                  for (final entry in RemoteAccess.platforms.entries)
                    DropdownMenuItem<String?>(
                      value: entry.key,
                      child: Text(entry.value),
                    ),
                ],
                onChanged: _saving
                    ? null
                    : (value) => setState(() {
                        _platform = value;
                        if (value == null) _codeController.clear();
                      }),
              ),
              if (_platform != null) ...[
                const SizedBox(height: 14),
                TextFormField(
                  controller: _codeController,
                  enabled: !_saving,
                  maxLength: 60,
                  decoration: InputDecoration(
                    labelText: 'ID / código de acesso',
                    hintText: RemoteAccess.hint(_platform),
                    counterText: '',
                    prefixIcon: const Icon(Icons.pin_outlined, size: 19),
                  ),
                  validator: (value) => RemoteAccess.validate(_platform, value),
                  onChanged: (_) => setState(() {}),
                ),
              ],
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: _saving || !_changed ? null : _save,
                icon: _saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_outlined, size: 18),
                label: const Text('Salvar acesso remoto'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
