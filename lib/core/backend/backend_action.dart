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
        late final String message;
        if (error.message.contains('ao menos um super-admin')) {
          message = 'A empresa precisa manter ao menos um super-admin ativo.';
        } else if (error.message.contains('área de atuação')) {
          message = 'Defina uma área de atuação para o técnico.';
        } else if (error.message.contains('Justifique a recusa')) {
          message = 'Informe por que a solução não resolveu o problema.';
        } else if (error.message.contains('não aceita uma nova solução')) {
          message = 'Este chamado não aceita uma nova solução agora.';
        } else if (error.message.contains('aguardando avaliação')) {
          message = 'Não há uma solução aguardando sua avaliação.';
        } else if (error.message.contains('Somente o requerente')) {
          message = 'Somente o requerente pode avaliar esta solução.';
        } else if (error.message.contains('Acesso técnico ao chamado')) {
          message = 'Sua área técnica não permite tratar este chamado.';
        } else {
          message = 'Não foi possível acessar os dados. Verifique seu acesso.';
        }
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
