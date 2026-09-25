import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'backend_config.dart';
import 'onsupport_repository.dart';
import '../../widgets/app_notification.dart';

/// Shared loading and error handling for authentication forms.
mixin BackendAction<T extends StatefulWidget> on State<T> {
  bool isSubmitting = false;

  Future<void> runBackendAction(
    Future<void> Function(OnSupportRepository repository) action,
  ) async {
    if (isSubmitting) return;
    if (!BackendConfig.isConfigured) {
      showBackendMessage('Configure o Supabase para acessar o sistema.');
      return;
    }
    setState(() => isSubmitting = true);
    try {
      await action(OnSupportRepository(Supabase.instance.client));
    } on AuthException catch (error) {
      if (mounted) showBackendMessage(error.message);
    } on PostgrestException catch (error) {
      if (mounted) {
        final message = error.message.contains('ao menos um super-admin')
            ? 'A empresa precisa manter ao menos um super-admin ativo.'
            : 'Não foi possível acessar os dados. Verifique seu acesso.';
        showBackendMessage(message);
      }
    } catch (_) {
      if (mounted) {
        showBackendMessage('Não foi possível conectar. Tente novamente.');
      }
    } finally {
      if (mounted) setState(() => isSubmitting = false);
    }
  }

  void showBackendMessage(String message) {
    AppNotification.error(context, message);
  }

  void showBackendSuccess(String message) {
    AppNotification.success(context, message);
  }
}
