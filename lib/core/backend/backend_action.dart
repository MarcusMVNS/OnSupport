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
        if (error.message.contains('Conclua seu perfil')) {
          message = 'Conclua os campos obrigatórios do perfil para acessar esta função.';
        } else if (error.message.contains('Conclua o cadastro da empresa')) {
          message = 'Conclua os campos obrigatórios da empresa para acessar esta função.';
        } else if (error.message.contains('Dados do perfil inválidos')) {
          message = 'Revise os campos destacados antes de salvar o perfil.';
        } else if (error.message.contains('Dados da empresa inválidos')) {
          message = 'Revise os campos destacados antes de salvar a empresa.';
        } else if (error.message.contains('logo da empresa')) {
          message = 'Não foi possível validar a logo selecionada.';
        } else if (error.message.contains('ao menos um super-admin')) {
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
        } else if (error.message.contains('previsão de solução deve estar')) {
          message = 'Escolha uma data e um horário futuros para a previsão.';
        } else if (error.message.contains('nova previsão deve ser diferente')) {
          message = 'Escolha uma previsão diferente da atual.';
        } else if (error.message.contains('não aceita previsão')) {
          message = 'A previsão não pode mais ser alterada neste estado.';
        } else if (error.message.contains('Informe a previsão de solução')) {
          message = 'Informe a previsão de solução antes de enviar a solução.';
        } else if (error.message.contains('técnicos participantes')) {
          message = 'Selecione somente técnicos que atuam na área do projeto.';
        } else if (error.message.contains('Área de projeto inválida')) {
          message = 'Selecione uma área de projeto ativa.';
        } else if (error.message.contains('período') ||
            error.message.contains('data de fim')) {
          message = 'Revise as datas de início e fim do projeto.';
        } else if (error.message.contains('título da tarefa')) {
          message = 'Informe um título de tarefa válido.';
        } else if (error.message.contains('descrição da tarefa')) {
          message = 'Revise a descrição da tarefa antes de salvar.';
        } else if (error.message.contains('Responsáveis da tarefa')) {
          message = 'Selecione somente participantes ativos deste projeto como responsáveis.';
        } else if (error.message.contains('Conclua todas as tarefas')) {
          message = 'Conclua todas as tarefas antes de encerrar o projeto.';
        } else if (error.message.contains('Projeto encerrado') ||
            error.message.contains('projeto encerrado')) {
          message =
              'Este projeto está encerrado e disponível somente para consulta.';
        } else if (error.message.contains('Tarefa indisponível')) {
          message = 'Você não possui acesso a esta tarefa.';
        } else if (error.message.contains('Projeto indisponível')) {
          message = 'Você não possui acesso a este projeto.';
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
