import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend_action.dart';
import '../../core/backend/backend_config.dart';
import '../../core/backend/onsupport_repository.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/constants/support_areas.dart';
import '../../core/models/ticket_report.dart';
import '../../core/models/ticket_status.dart';
import '../../core/theme/app_palette.dart';
import '../../widgets/app_bottom_nav_bar.dart';
import '../../widgets/app_notification.dart';
import '../company/company_settings_screen.dart';
import '../profile/profile_screen.dart';
import '../projects/projects_screen.dart';
import 'ticket_report_preview_screen.dart';
import 'tickets_screen.dart';

class TicketDetailScreen extends StatefulWidget {
  const TicketDetailScreen({
    super.key,
    required this.ticketId,
    this.isAdmin = false,
    this.canAccessQueue = false,
    this.openedFromQueue = false,
    this.openedFromSimilar = false,
  });

  final String ticketId;
  final bool isAdmin;
  final bool canAccessQueue;
  final bool openedFromQueue;
  final bool openedFromSimilar;

  @override
  State<TicketDetailScreen> createState() => _TicketDetailScreenState();
}

class _TicketDetailScreenState extends State<TicketDetailScreen>
    with BackendAction<TicketDetailScreen> {
  final TextEditingController _messageController = TextEditingController();
  final TextEditingController _internalNoteController = TextEditingController();
  final ScrollController _conversationController = ScrollController();
  static const int _similarPageSize = 3;
  Map<String, dynamic>? _details;
  List<Map<String, dynamic>> _similarTickets = [];
  bool _loading = BackendConfig.isConfigured;
  bool _loadingSimilar = false;
  bool _loadingAiSuggestions = false;
  bool _hasMoreSimilar = false;
  String? _loadError;
  String? _similarLoadError;

  int get _currentNavIndex => widget.openedFromQueue ? 2 : 1;

  OnSupportRepository get _repository =>
      OnSupportRepository(Supabase.instance.client);

  Map<String, dynamic> get _ticket =>
      Map<String, dynamic>.from(_details?['chamado'] as Map? ?? const {});

  Map<String, dynamic> get _requester =>
      Map<String, dynamic>.from(_details?['requerente'] as Map? ?? const {});

  List<Map<String, dynamic>> get _messages => _mapList('mensagens');
  List<Map<String, dynamic>> get _technicians => _mapList('tecnicos');
  List<Map<String, dynamic>> get _solutions => _mapList('solucoes');
  List<Map<String, dynamic>> get _complements => _mapList('complementos');
  List<Map<String, dynamic>> get _internalNotes => _mapList('notas_internas');
  List<Map<String, dynamic>> get _additionalAiSuggestions =>
      _mapList('sugestoes_ia_adicionais');
  List<Map<String, dynamic>> get _forecastHistory =>
      _mapList('historico_previsoes');
  List<String> get _aiSolutions =>
      (_details?['solucoes_ia'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toList(growable: false);

  bool get _isRequester => _details?['eh_requerente'] == true;
  bool get _canTreat => _details?['pode_tratar'] == true;
  TicketStatus get _ticketStatus =>
      TicketStatus.fromDatabase(_ticket['estado']);
  bool get _isClosed => _ticketStatus.isClosed;
  bool get _closedByAi => _isClosed && _ticket['resolvido_por'] == 'ia';
  bool get _isSolved => _ticketStatus == TicketStatus.solved;

  Map<String, dynamic>? get _pendingSolution {
    for (final solution in _solutions) {
      if (solution['estado'] == 'aguardando') return solution;
    }
    return null;
  }

  List<Map<String, dynamic>> _mapList(String key) {
    final values = _details?[key] as List<dynamic>? ?? const [];
    return values
        .whereType<Map>()
        .map(Map<String, dynamic>.from)
        .toList(growable: false);
  }

  @override
  void initState() {
    super.initState();
    if (BackendConfig.isConfigured) {
      _loadTicket();
    } else {
      _loadError = 'Configure o Supabase para carregar o chamado.';
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    _internalNoteController.dispose();
    _conversationController.dispose();
    super.dispose();
  }

  Future<bool> _loadTicket({
    bool showLoader = true,
    bool resetSimilar = false,
  }) async {
    if (showLoader) {
      setState(() {
        _loading = true;
        _loadError = null;
      });
    }

    try {
      final details = await _repository.ticketDetails(widget.ticketId);
      final shouldLoadSimilar =
          details['pode_tratar'] == true && (resetSimilar || _details == null);
      List<Map<String, dynamic>>? similar;
      bool? hasMoreSimilar;
      String? similarLoadError;
      if (shouldLoadSimilar) {
        try {
          final rows = await _repository.similarTickets(
            widget.ticketId,
            limit: _similarPageSize + 1,
          );
          similar = rows.take(_similarPageSize).toList(growable: false);
          hasMoreSimilar = rows.length > _similarPageSize;
        } catch (_) {
          similar = [];
          hasMoreSimilar = false;
          similarLoadError = 'Não foi possível buscar chamados semelhantes.';
        }
      }
      if (!mounted) return false;
      setState(() {
        _details = details;
        if (details['pode_tratar'] != true) {
          _similarTickets = [];
          _hasMoreSimilar = false;
          _similarLoadError = null;
        } else if (shouldLoadSimilar) {
          _similarTickets = similar!;
          _hasMoreSimilar = hasMoreSimilar!;
          _similarLoadError = similarLoadError;
        }
        _loadError = null;
      });
      _scrollConversationToEnd();
      return true;
    } catch (_) {
      if (mounted && _details == null) {
        setState(() => _loadError = 'Não foi possível carregar o chamado.');
      }
      return false;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _reloadSimilarTickets() async {
    if (_loadingSimilar) return;
    setState(() {
      _loadingSimilar = true;
      _similarLoadError = null;
    });
    try {
      final rows = await _repository.similarTickets(
        widget.ticketId,
        limit: _similarPageSize + 1,
      );
      if (!mounted) return;
      setState(() {
        _similarTickets = rows.take(_similarPageSize).toList(growable: false);
        _hasMoreSimilar = rows.length > _similarPageSize;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _similarLoadError =
              'Não foi possível buscar chamados semelhantes.',
        );
      }
    } finally {
      if (mounted) setState(() => _loadingSimilar = false);
    }
  }

  Future<void> _loadMoreSimilarTickets() async {
    if (_loadingSimilar || !_hasMoreSimilar) return;
    setState(() {
      _loadingSimilar = true;
      _similarLoadError = null;
    });
    try {
      final rows = await _repository.similarTickets(
        widget.ticketId,
        limit: _similarPageSize + 1,
        offset: _similarTickets.length,
      );
      if (!mounted) return;
      setState(() {
        _similarTickets = [..._similarTickets, ...rows.take(_similarPageSize)];
        _hasMoreSimilar = rows.length > _similarPageSize;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _similarLoadError =
              'Não foi possível carregar mais chamados semelhantes.',
        );
      }
    } finally {
      if (mounted) setState(() => _loadingSimilar = false);
    }
  }

  Future<void> _openSimilarTicket(Map<String, dynamic> ticket) async {
    final ticketId = ticket['id'];
    if (ticketId is! String) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => TicketDetailScreen(
          ticketId: ticketId,
          isAdmin: widget.isAdmin,
          canAccessQueue: widget.canAccessQueue,
          openedFromQueue: widget.openedFromQueue,
          openedFromSimilar: true,
        ),
      ),
    );
    if (mounted) await _loadTicket(showLoader: false);
  }

  void _scrollConversationToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_conversationController.hasClients) return;
      _conversationController.animateTo(
        _conversationController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
    });
  }

  void _handleNavTap(int index) {
    if (index == 0) {
      Navigator.popUntil(context, (route) => route.isFirst);
    } else if (index == 1 || (index == 2 && widget.canAccessQueue)) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => TicketsScreen(
            isAdmin: widget.isAdmin,
            canAccessQueue: widget.canAccessQueue,
            queueMode: index == 2,
          ),
        ),
        (route) => route.isFirst,
      );
    } else if (index == 3) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ProfileScreen(
            isAdmin: widget.isAdmin,
            canAccessQueue: widget.canAccessQueue,
          ),
        ),
      );
    } else if (index == 4 && widget.isAdmin) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const CompanySettingsScreen()),
      );
    } else if (index == 5 && widget.canAccessQueue) {
      Navigator.pushAndRemoveUntil<void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ProjectsScreen(
            isAdmin: widget.isAdmin,
            canAccessQueue: widget.canAccessQueue,
          ),
        ),
        (route) => route.isFirst,
      );
    }
  }

  Future<String?> _requestText({
    required String title,
    required String label,
    required String hint,
    required String actionLabel,
    int minLength = 3,
  }) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: context.appPalette.cardBackground,
        title: Text(title),
        content: SizedBox(
          width: 520,
          child: TextField(
            controller: controller,
            maxLength: 4000,
            minLines: 4,
            maxLines: 8,
            autofocus: true,
            style: context.appTextStyles.inputText,
            decoration: InputDecoration(labelText: label, hintText: hint),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('CANCELAR'),
          ),
          ElevatedButton(
            onPressed: () {
              final text = controller.text.trim();
              if (text.length < minLength) {
                AppNotification.error(
                  dialogContext,
                  'Escreva pelo menos $minLength caracteres.',
                );
                return;
              }
              Navigator.pop(dialogContext, text);
            },
            child: Text(actionLabel),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> _sendMessage() async {
    final message = _messageController.text.trim();
    if (message.length < 3) {
      AppNotification.error(
        context,
        'Escreva uma mensagem com pelo menos 3 caracteres.',
      );
      return;
    }

    await runBackendAction((repository) async {
      await repository.sendMessage(widget.ticketId, message);
      _messageController.clear();
      if (mounted) FocusScope.of(context).unfocus();
      final refreshed = await _loadTicket(showLoader: false);
      if (mounted) {
        showBackendSuccess(
          refreshed
              ? 'Interação registrada no chamado.'
              : 'Interação registrada. Atualize a tela para ver a atribuição.',
        );
      }
    });
  }

  Future<void> _sendInternalNote() async {
    final note = _internalNoteController.text.trim();
    if (note.length < 3) {
      AppNotification.error(
        context,
        'Escreva uma nota interna com pelo menos 3 caracteres.',
      );
      return;
    }

    await runBackendAction((repository) async {
      await repository.addInternalNote(widget.ticketId, note);
      _internalNoteController.clear();
      if (mounted) FocusScope.of(context).unfocus();
      final refreshed = await _loadTicket(showLoader: false);
      if (mounted) {
        showBackendSuccess(
          refreshed
              ? 'Nota interna registrada para a equipe técnica.'
              : 'Nota registrada. Atualize a tela para consultar o histórico.',
        );
      }
    });
  }

  Future<void> _requestMoreAiSuggestions() async {
    if (_loadingAiSuggestions) return;
    setState(() => _loadingAiSuggestions = true);
    try {
      await _repository.requestMoreAiSuggestions(widget.ticketId);
      final refreshed = await _loadTicket(showLoader: false);
      if (mounted) {
        AppNotification.success(
          context,
          refreshed
              ? 'Duas novas sugestões foram adicionadas ao chamado.'
              : 'Sugestões geradas. Atualize a tela para consultá-las.',
        );
      }
    } on TriageException catch (error) {
      if (mounted) AppNotification.error(context, error.message);
    } catch (_) {
      if (mounted) {
        AppNotification.error(
          context,
          'Não foi possível gerar novas sugestões agora.',
        );
      }
    } finally {
      if (mounted) setState(() => _loadingAiSuggestions = false);
    }
  }

  Future<void> _copyAttachmentLink(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (mounted) {
      AppNotification.success(context, 'Link temporário do anexo copiado.');
    }
  }

  Future<void> _proposeSolution() async {
    if (_dateFromValue(_ticket['previsao_solucao_em']) == null) {
      AppNotification.info(
        context,
        'Informe primeiro a previsão de solução para orientar o requerente.',
      );
      final forecastSaved = await _setSolutionForecast();
      if (!forecastSaved || !mounted) return;
    }

    final solution = await _requestText(
      title: 'Propor solução',
      label: 'Solução aplicada',
      hint: 'Descreva o que foi feito, o resultado obtido e qualquer orientação necessária.',
      actionLabel: 'ENVIAR PARA APROVAÇÃO',
    );
    if (solution == null || !mounted) return;

    await runBackendAction((repository) async {
      await repository.proposeTicketSolution(widget.ticketId, solution);
      final refreshed = await _loadTicket(showLoader: false);
      if (mounted) {
        showBackendSuccess(
          refreshed
              ? 'Solução enviada para aprovação do requerente.'
              : 'Solução enviada. Atualize a tela para acompanhar a aprovação.',
        );
      }
    });
  }

  Future<bool> _setSolutionForecast() async {
    final now = DateTime.now();
    final current = _dateFromValue(_ticket['previsao_solucao_em']);
    final initial = current != null && current.isAfter(now)
        ? current
        : now.add(const Duration(days: 1));
    final lastYear = initial.year > now.year + 5 ? initial.year : now.year + 5;

    final selectedDate = await showDatePicker(
      context: context,
      initialDate: DateUtils.dateOnly(initial),
      firstDate: DateUtils.dateOnly(now),
      lastDate: DateTime(lastYear, 12, 31),
      helpText: 'DATA PREVISTA PARA SOLUÇÃO',
      cancelText: 'CANCELAR',
      confirmText: 'CONTINUAR',
    );
    if (selectedDate == null || !mounted) return false;

    final selectedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
      helpText: 'HORÁRIO PREVISTO',
      cancelText: 'CANCELAR',
      confirmText: 'DEFINIR',
    );
    if (selectedTime == null || !mounted) return false;

    final forecast = DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
      selectedTime.hour,
      selectedTime.minute,
    );
    if (!forecast.isAfter(DateTime.now())) {
      AppNotification.error(
        context,
        'Escolha uma data e um horário futuros para a previsão.',
      );
      return false;
    }

    var saved = false;
    await runBackendAction((repository) async {
      await repository.setTicketSolutionForecast(widget.ticketId, forecast);
      saved = true;
      final refreshed = await _loadTicket(showLoader: false);
      if (mounted) {
        showBackendSuccess(
          refreshed ? 'Previsão de solução atualizada.' : 'Previsão atualizada. Recarregue a tela para consultar o histórico.',
        );
      }
    });
    return saved;
  }

  Future<void> _acceptSolution() async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: context.appPalette.cardBackground,
        title: const Text('Confirmar solução'),
        content: const Text('Ao confirmar, o chamado passará para Encerrado.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('CANCELAR'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('ACEITAR E ENCERRAR'),
          ),
        ],
      ),
    );
    if (accepted != true || !mounted) return;

    await runBackendAction((repository) async {
      await repository.reviewTicketSolution(
        ticketId: widget.ticketId,
        accepted: true,
      );
      final refreshed = await _loadTicket(showLoader: false);
      if (mounted) {
        showBackendSuccess(
          refreshed
              ? 'Solução aceita. Chamado encerrado.'
              : 'Solução aceita. Atualize a tela para ver o encerramento.',
        );
      }
    });
  }

  Future<void> _rejectSolution() async {
    final reason = await _requestText(
      title: 'Recusar solução',
      label: 'Justificativa obrigatória',
      hint: 'Explique o que ainda não foi resolvido ou o que voltou a falhar.',
      actionLabel: 'RECUSAR E REABRIR',
    );
    if (reason == null || !mounted) return;

    await runBackendAction((repository) async {
      await repository.reviewTicketSolution(
        ticketId: widget.ticketId,
        accepted: false,
        reason: reason,
      );
      final refreshed = await _loadTicket(showLoader: false);
      if (mounted) {
        showBackendSuccess(
          refreshed
              ? 'Solução recusada. Chamado voltou para andamento.'
              : 'Solução recusada. Atualize a tela para ver a reabertura.',
        );
      }
    });
  }

  Future<void> _issueReport() async {
    if (_details == null) return;

    TicketReportKind? kind = TicketReportKind.receipt;
    if (_canTreat) {
      kind = await showDialog<TicketReportKind>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: context.appPalette.cardBackground,
          title: const Text('Emitir relatório'),
          content: SizedBox(
            width: 520,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Escolha o documento que deseja visualizar antes da impressão.',
                  style: context.appTextStyles.screenSubtitle,
                ),
                const SizedBox(height: 16),
                _buildReportKindOption(
                  dialogContext: dialogContext,
                  kind: TicketReportKind.receipt,
                  icon: Icons.receipt_long_outlined,
                ),
                const SizedBox(height: 10),
                _buildReportKindOption(
                  dialogContext: dialogContext,
                  kind: TicketReportKind.technical,
                  icon: Icons.engineering_outlined,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('CANCELAR'),
            ),
          ],
        ),
      );
    }
    if (kind == null || !mounted) return;

    try {
      final report = TicketReportData.fromVisibleDetails(
        details: Map<String, dynamic>.from(_details!),
        kind: kind,
      );
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => TicketReportPreviewScreen(data: report),
        ),
      );
    } on FormatException catch (error) {
      if (mounted) AppNotification.error(context, error.message);
    } catch (_) {
      if (mounted) {
        AppNotification.error(
          context,
          'Não foi possível preparar o relatório deste chamado.',
        );
      }
    }
  }

  Widget _buildReportKindOption({
    required BuildContext dialogContext,
    required TicketReportKind kind,
    required IconData icon,
  }) {
    return Material(
      color: context.appPalette.surfaceContainer,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => Navigator.pop(dialogContext, kind),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: context.appPalette.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, color: context.appPalette.brandTitle),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(kind.title, style: context.appTextStyles.fieldLabel),
                    const SizedBox(height: 3),
                    Text(
                      kind.description,
                      style: context.appTextStyles.screenSubtitle.copyWith(
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right_rounded,
                color: context.appPalette.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.appPalette.background,
      appBar: _buildTopAppBar(),
      bottomNavigationBar: AppBottomNavBar(
        currentIndex: _currentNavIndex,
        showCompanyTab: widget.isAdmin,
        showQueueTab: widget.canAccessQueue,
        showProjectsTab: widget.canAccessQueue,
        onTap: _handleNavTap,
      ),
      body: SafeArea(child: _buildBody()),
    );
  }

  Widget _buildBody() {
    if (_loading) return Center(child: CircularProgressIndicator());
    if (_loadError != null || _details == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline_rounded,
                color: context.appPalette.error,
                size: 34,
              ),
              const SizedBox(height: 12),
              Text(
                _loadError ?? 'Chamado indisponível.',
                style: context.appTextStyles.screenSubtitle,
                textAlign: TextAlign.center,
              ),
              if (BackendConfig.isConfigured) ...[
                const SizedBox(height: 10),
                TextButton(
                  onPressed: () => _loadTicket(),
                  child: const Text('TENTAR NOVAMENTE'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () async {
        final refreshed = await _loadTicket(
          showLoader: false,
          resetSimilar: true,
        );
        if (!refreshed && mounted) {
          AppNotification.error(
            context,
            'Não foi possível atualizar o chamado.',
          );
        }
      },
      child: ListView(
        padding: EdgeInsets.symmetric(
          horizontal: MediaQuery.sizeOf(context).width > 900
              ? AppSpacing.marginDesktop
              : AppSpacing.marginMobile,
          vertical: 20,
        ),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildBackButton(),
                  const SizedBox(height: 16),
                  _buildHeaderCard(),
                  const SizedBox(height: 18),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth >= 900;
                      final main = Column(
                        children: [
                          _buildDescriptionCard(),
                          if (_aiSolutions.isNotEmpty || _canTreat) ...[
                            const SizedBox(height: 18),
                            _buildAiGuidanceCard(),
                          ],
                          if (_complements.isNotEmpty) ...[
                            const SizedBox(height: 18),
                            _buildComplementsCard(),
                          ],
                          const SizedBox(height: 18),
                          _buildConversationCard(),
                          if (_canTreat) ...[
                            const SizedBox(height: 18),
                            _buildInternalNotesCard(),
                          ],
                        ],
                      );
                      final side = Column(
                        children: [
                          _buildAssignmentCard(),
                          const SizedBox(height: 18),
                          _buildForecastCard(),
                          const SizedBox(height: 18),
                          _buildSolutionCard(),
                          if (_canTreat) ...[
                            const SizedBox(height: 18),
                            _buildSimilarTicketsCard(),
                          ],
                        ],
                      );
                      if (!wide) {
                        return Column(
                          children: [main, const SizedBox(height: 18), side],
                        );
                      }
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 7, child: main),
                          const SizedBox(width: 20),
                          Expanded(flex: 4, child: side),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildTopAppBar() {
    return AppBar(
      backgroundColor: context.appPalette.surface.withValues(alpha: 0.9),
      elevation: 0,
      title: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [Color(0xFF0066FF), Color(0xFF001849)],
              ),
            ),
            child: Icon(
              Icons.terminal_rounded,
              size: 18,
              color: context.appPalette.brandTitle,
            ),
          ),
          const SizedBox(width: 10),
          Text(
            'OnSupport',
            style: context.appTextStyles.brandLogo.copyWith(fontSize: 22),
          ),
        ],
      ),
    );
  }

  Widget _buildBackButton() {
    final label = widget.openedFromSimilar
        ? 'Voltar para o chamado anterior'
        : widget.openedFromQueue
        ? 'Voltar para a fila'
        : 'Voltar';
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: () => Navigator.pop(context),
        icon: Icon(Icons.arrow_back_rounded, size: 18),
        label: Text(label),
      ),
    );
  }

  Widget _buildHeaderCard() {
    final id = _ticket['id'] as String;
    final category = _ticket['categoria'] as String?;
    final keywords = (_ticket['palavras_chave'] as List<dynamic>? ?? const [])
        .whereType<String>()
        .toList(growable: false);

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '#${id.substring(0, 8).toUpperCase()}',
                style: context.appTextStyles.sectionHeader,
              ),
              _statusBadge(_ticket['estado'] as String? ?? 'novo'),
              _smallBadge(
                SupportAreas.label(category),
                context.appPalette.brandTitle,
              ),
              _smallBadge(
                _isRequester ? 'Visão do requerente' : 'Visão técnica',
                context.appPalette.link,
              ),
              OutlinedButton.icon(
                key: const ValueKey('emitir-relatorio-chamado'),
                onPressed: _issueReport,
                icon: const Icon(Icons.print_outlined, size: 17),
                label: const Text('EMITIR RELATÓRIO'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            _ticket['titulo'] as String? ?? 'Chamado',
            style: context.appTextStyles.screenTitle.copyWith(fontSize: 26),
          ),
          const SizedBox(height: 8),
          Text(
            _isRequester
                ? 'Acompanhe as interações e avalie a solução enviada pela equipe.'
                : 'Solicitante: ${_requester['nome_completo'] ?? 'Usuário'} • ${_requester['email'] ?? 'E-mail indisponível'}',
            style: context.appTextStyles.screenSubtitle,
          ),
          if (keywords.isNotEmpty && _canTreat) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: keywords
                  .map(
                    (keyword) => Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text(keyword),
                      backgroundColor: context.appPalette.surfaceContainer,
                      side: BorderSide(color: context.appPalette.cardBorder),
                    ),
                  )
                  .toList(growable: false),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDescriptionCard() {
    return _sectionCard(
      icon: Icons.subject_rounded,
      title: 'Descrição do chamado',
      child: Text(
        _ticket['descricao'] as String? ?? 'Descrição indisponível.',
        style: GoogleFonts.inter(
          color: context.appPalette.textLabel,
          fontSize: 14,
          height: 1.55,
        ),
      ),
    );
  }

  Widget _buildAiGuidanceCard() {
    final canRequest = _canTreat && !_isClosed;
    return _sectionCard(
      icon: Icons.auto_awesome_outlined,
      title: 'Orientações da IA',
      trailing: _aiSolutions.isEmpty
          ? null
          : _smallBadge('Triagem inicial', context.appPalette.brandTitle),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_aiSolutions.isEmpty)
            Text(
              'Este chamado não possui orientações registradas na triagem inicial.',
              style: context.appTextStyles.screenSubtitle,
            )
          else ...[
            Text(
              _isRequester
                  ? 'Estas foram as orientações apresentadas antes da criação do chamado.'
                  : 'Orientações que o requerente tentou durante a triagem inicial:',
              style: context.appTextStyles.screenSubtitle,
            ),
            const SizedBox(height: 10),
            ..._aiSolutions.asMap().entries.map(
              (entry) => _buildAiSuggestionItem(
                entry.value,
                entry.key + 1,
                context.appPalette.brandTitle,
              ),
            ),
          ],
          if (_canTreat && _additionalAiSuggestions.isNotEmpty) ...[
            const SizedBox(height: 12),
            Divider(color: context.appPalette.cardBorder),
            const SizedBox(height: 8),
            ..._additionalAiSuggestions.map(_buildAiSuggestionBatch),
          ],
          if (canRequest) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: context.appPalette.link.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Text(
                'As sugestões adicionais usam o relato, conversa, complementos e notas internas. Valide cada orientação antes de aplicá-la.',
                style: context.appTextStyles.screenSubtitle.copyWith(
                  fontSize: 11,
                ),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _loadingAiSuggestions
                  ? null
                  : _requestMoreAiSuggestions,
              icon: _loadingAiSuggestions
                  ? const SizedBox(
                      width: 17,
                      height: 17,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.auto_awesome_rounded, size: 18),
              label: Text(
                _loadingAiSuggestions
                    ? 'GERANDO SUGESTÕES...'
                    : 'SOLICITAR MAIS DUAS SUGESTÕES',
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAiSuggestionBatch(Map<String, dynamic> batch) {
    final suggestions = (batch['sugestoes'] as List<dynamic>? ?? const [])
        .whereType<String>()
        .toList(growable: false);
    final author = batch['solicitado_por_nome'] as String? ?? 'Equipe técnica';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: context.appPalette.surfaceContainer,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: context.appPalette.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Sugestões adicionais · $author',
            style: context.appTextStyles.fieldLabel,
          ),
          const SizedBox(height: 3),
          Text(
            _formatDate(batch['criado_em']),
            style: context.appTextStyles.screenSubtitle.copyWith(fontSize: 10),
          ),
          const SizedBox(height: 9),
          ...suggestions.asMap().entries.map(
            (entry) => _buildAiSuggestionItem(
              entry.value,
              entry.key + 1,
              context.appPalette.link,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAiSuggestionItem(String suggestion, int index, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withValues(alpha: 0.13),
            ),
            child: Text(
              '$index',
              style: GoogleFonts.inter(
                color: color,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              suggestion,
              style: GoogleFonts.inter(
                color: context.appPalette.textLabel,
                fontSize: 13,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildComplementsCard() {
    return _sectionCard(
      icon: Icons.post_add_rounded,
      title: 'Complementos após a triagem',
      trailing: _smallBadge(
        '${_complements.length} ${_complements.length == 1 ? 'registro' : 'registros'}',
        context.appPalette.link,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: _complements
            .map(_buildComplementItem)
            .toList(growable: false),
      ),
    );
  }

  Widget _buildComplementItem(Map<String, dynamic> complement) {
    final attachments = (complement['anexos'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map(Map<String, dynamic>.from)
        .toList(growable: false);
    final content = complement['conteudo'] as String?;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.appPalette.surfaceContainer,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: context.appPalette.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  complement['autor_nome'] as String? ?? 'Requerente',
                  style: context.appTextStyles.fieldLabel,
                ),
              ),
              Text(
                _formatDate(complement['criado_em']),
                style: context.appTextStyles.screenSubtitle.copyWith(
                  fontSize: 10,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            content == null || content.isEmpty
                ? 'O requerente informou que as orientações não resolveram o problema.'
                : content,
            style: GoogleFonts.inter(
              color: context.appPalette.textLabel,
              fontSize: 13,
              height: 1.45,
            ),
          ),
          if (attachments.isNotEmpty) ...[
            const SizedBox(height: 11),
            ...attachments.map(_buildAttachmentItem),
          ],
        ],
      ),
    );
  }

  Widget _buildAttachmentItem(Map<String, dynamic> attachment) {
    final name = attachment['nome_arquivo'] as String? ?? 'Anexo';
    final type = attachment['tipo_mime'] as String? ?? '';
    final url = attachment['url_assinada'] as String?;
    final size = (attachment['tamanho_bytes'] as num?)?.toInt() ?? 0;
    final isImage = type.startsWith('image/');

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: context.appPalette.background.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isImage && url != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(7),
              child: Image.network(
                url,
                height: 180,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const SizedBox(
                  height: 80,
                  child: Center(child: Icon(Icons.broken_image_outlined)),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          Row(
            children: [
              Icon(
                isImage
                    ? Icons.image_outlined
                    : type == 'application/pdf'
                    ? Icons.picture_as_pdf_outlined
                    : Icons.description_outlined,
                size: 19,
                color: context.appPalette.link,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.appTextStyles.fieldLabel.copyWith(
                        fontSize: 11,
                      ),
                    ),
                    Text(
                      _formatFileSize(size),
                      style: context.appTextStyles.screenSubtitle.copyWith(
                        fontSize: 9,
                      ),
                    ),
                  ],
                ),
              ),
              if (url != null)
                IconButton(
                  tooltip: 'Copiar link temporário',
                  onPressed: () => _copyAttachmentLink(url),
                  icon: const Icon(Icons.link_rounded, size: 19),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Widget _buildInternalNotesCard() {
    return _sectionCard(
      icon: Icons.lock_outline_rounded,
      title: 'Notas técnicas internas',
      trailing: _smallBadge('Somente equipe', _warningColor),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _warningColor.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: _warningColor.withValues(alpha: 0.25)),
            ),
            child: Text(
              'Este conteúdo não aparece para o requerente. Use para investigação, procedimentos, consultas e contexto técnico.',
              style: context.appTextStyles.screenSubtitle.copyWith(
                fontSize: 11,
              ),
            ),
          ),
          if (_internalNotes.isEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Nenhuma nota interna registrada.',
              style: context.appTextStyles.screenSubtitle,
            ),
          ] else ...[
            const SizedBox(height: 12),
            ..._internalNotes.map(_buildInternalNoteItem),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _internalNoteController,
            enabled: !isSubmitting,
            minLines: 3,
            maxLines: 10,
            maxLength: 8000,
            style: GoogleFonts.robotoMono(
              color: context.appPalette.textPrimary,
              fontSize: 12,
              height: 1.45,
            ),
            decoration: const InputDecoration(
              labelText: 'Nova nota interna',
              hintText: 'Registre evidências, consultas, tabelas ou procedimentos técnicos...',
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              onPressed: isSubmitting ? null : _sendInternalNote,
              icon: const Icon(Icons.lock_rounded, size: 17),
              label: const Text('SALVAR NOTA INTERNA'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInternalNoteItem(Map<String, dynamic> note) {
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: context.appPalette.surfaceContainer,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: _warningColor.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  note['autor_nome'] as String? ?? 'Equipe técnica',
                  style: context.appTextStyles.fieldLabel,
                ),
              ),
              Text(
                _formatDate(note['criado_em']),
                style: context.appTextStyles.screenSubtitle.copyWith(
                  fontSize: 10,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SelectableText(
            note['conteudo'] as String? ?? '',
            style: GoogleFonts.robotoMono(
              color: context.appPalette.textLabel,
              fontSize: 12,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConversationCard() {
    final currentUserId = BackendConfig.isConfigured
        ? Supabase.instance.client.auth.currentUser?.id
        : null;
    final threadHeight = (_messages.length * 104.0 + 40)
        .clamp(210.0, 520.0)
        .toDouble();
    return _sectionCard(
      icon: Icons.forum_outlined,
      title: 'Conversa pública',
      trailing: _smallBadge(
        '${_messages.length} ${_messages.length == 1 ? 'mensagem' : 'mensagens'}',
        context.appPalette.textSecondary,
      ),
      child: Column(
        children: [
          Container(
            height: threadHeight,
            decoration: BoxDecoration(
              color: context.appPalette.background.withValues(alpha: 0.42),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: context.appPalette.cardBorder),
            ),
            child: _messages.isEmpty
                ? _buildEmptyConversation()
                : ListView.separated(
                    controller: _conversationController,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 18,
                    ),
                    itemCount: _messages.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 13),
                    itemBuilder: (context, index) =>
                        _buildChatMessage(_messages[index], currentUserId),
                  ),
          ),
          const SizedBox(height: 12),
          if (_canTreat) ...[
            Row(
              children: [
                Icon(
                  Icons.visibility_outlined,
                  size: 15,
                  color: context.appPalette.link,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Mensagens desta conversa são visíveis ao requerente.',
                    style: context.appTextStyles.screenSubtitle.copyWith(
                      fontSize: 10,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          if (_isClosed)
            _buildClosedConversationNotice()
          else
            _buildMessageComposer(),
        ],
      ),
    );
  }

  Widget _buildEmptyConversation() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.chat_bubble_outline_rounded,
              color: context.appPalette.textSecondary,
              size: 32,
            ),
            const SizedBox(height: 10),
            Text(
              _isRequester
                  ? 'Envie uma mensagem para complementar seu chamado.'
                  : 'Inicie o atendimento e converse com o requerente.',
              textAlign: TextAlign.center,
              style: context.appTextStyles.screenSubtitle,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChatMessage(
    Map<String, dynamic> message,
    String? currentUserId,
  ) {
    final own = message['autor_id'] == currentUserId;
    final authorRole = message['autor_papel'] as String?;
    final requesterAuthor = message['autor_id'] == _requester['id'];
    final technicalAuthor =
        !requesterAuthor &&
        (authorRole == 'tecnico' || authorRole == 'super_admin');
    final author = own
        ? 'Você'
        : (_isRequester && technicalAuthor
              ? 'Equipe técnica'
              : message['autor_nome'] as String? ?? 'Usuário');
    final role = own
        ? (_isRequester ? 'Requerente' : 'Equipe técnica')
        : technicalAuthor
        ? (_isRequester ? 'Atendimento' : _roleLabel(authorRole))
        : 'Requerente';
    final bubbleColor = own
        ? context.appPalette.primary.withValues(alpha: 0.2)
        : technicalAuthor
        ? context.appPalette.link.withValues(alpha: 0.12)
        : context.appPalette.surfaceContainer;
    final accentColor = own
        ? context.appPalette.brandTitle
        : technicalAuthor
        ? context.appPalette.link
        : context.appPalette.success;

    return LayoutBuilder(
      builder: (context, constraints) => Align(
        alignment: own ? Alignment.centerRight : Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (!own) ...[
              _chatAvatar(technicalAuthor, accentColor),
              const SizedBox(width: 8),
            ],
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: constraints.maxWidth * 0.78,
              ),
              child: Container(
                padding: const EdgeInsets.fromLTRB(13, 10, 13, 9),
                decoration: BoxDecoration(
                  color: bubbleColor,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(15),
                    topRight: const Radius.circular(15),
                    bottomLeft: Radius.circular(own ? 15 : 4),
                    bottomRight: Radius.circular(own ? 4 : 15),
                  ),
                  border: Border.all(color: accentColor.withValues(alpha: 0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 7,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(author, style: context.appTextStyles.fieldLabel),
                        Text(
                          role,
                          style: GoogleFonts.inter(
                            color: accentColor,
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      message['conteudo'] as String? ?? '',
                      style: GoogleFonts.inter(
                        color: context.appPalette.textLabel,
                        fontSize: 13,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        _formatDate(message['criado_em']),
                        style: GoogleFonts.inter(
                          color: context.appPalette.textSecondary,
                          fontSize: 9,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (own) ...[
              const SizedBox(width: 8),
              _chatAvatar(technicalAuthor, accentColor),
            ],
          ],
        ),
      ),
    );
  }

  Widget _chatAvatar(bool technicalAuthor, Color color) {
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.13),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Icon(
        technicalAuthor
            ? Icons.support_agent_rounded
            : Icons.person_outline_rounded,
        size: 17,
        color: color,
      ),
    );
  }

  Widget _buildMessageComposer() {
    return Container(
      padding: const EdgeInsets.fromLTRB(13, 8, 8, 8),
      decoration: BoxDecoration(
        color: context.appPalette.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.appPalette.cardBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: _messageController,
              enabled: !isSubmitting,
              minLines: 1,
              maxLines: 5,
              maxLength: 4000,
              style: context.appTextStyles.inputText,
              decoration: InputDecoration(
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                counterText: '',
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                hintText: _isRequester
                    ? 'Escreva para a equipe técnica...'
                    : 'Escreva para o requerente...',
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            tooltip: 'Enviar mensagem',
            onPressed: isSubmitting ? null : _sendMessage,
            icon: isSubmitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(Icons.send_rounded, size: 20),
          ),
        ],
      ),
    );
  }

  Widget _buildClosedConversationNotice() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: context.appPalette.success.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: context.appPalette.success.withValues(alpha: 0.25),
        ),
      ),
      child: Text(
        _closedByAi
            ? 'Conversa encerrada após a solução da triagem automática.'
            : 'Conversa encerrada após a aprovação da solução.',
        textAlign: TextAlign.center,
        style: GoogleFonts.inter(
          color: context.appPalette.success,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  String _roleLabel(String? role) => switch (role) {
    'super_admin' => 'Super-admin',
    'tecnico' => 'Técnico',
    _ => 'Requerente',
  };

  Widget _buildAssignmentCard() {
    return _sectionCard(
      icon: Icons.groups_outlined,
      title: _isRequester
          ? 'Responsáveis pelo atendimento'
          : 'Responsáveis atribuídos',
      child: _technicians.isEmpty
          ? Text(
              _closedByAi
                  ? 'Encerrado pela triagem automática, sem atribuição à equipe técnica.'
                  : _isRequester
                  ? 'Aguardando a primeira interação da equipe técnica.'
                  : 'Nenhum responsável interagiu neste chamado.',
              style: context.appTextStyles.screenSubtitle,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_isRequester) ...[
                  Text(
                    _technicians.length == 1
                        ? 'Este chamado está atribuído a:'
                        : 'Este chamado está atribuído a '
                              '${_technicians.length} responsáveis:',
                    style: context.appTextStyles.screenSubtitle,
                  ),
                  const SizedBox(height: 9),
                ],
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _technicians
                      .map((technician) {
                        final name =
                            technician['nome_completo'] as String? ??
                            'Responsável';
                        final role = technician['papel'] as String?;
                        return _smallBadge(
                          role == null ? name : '$name · ${_roleLabel(role)}',
                          context.appPalette.link,
                        );
                      })
                      .toList(growable: false),
                ),
              ],
            ),
    );
  }

  Widget _buildForecastCard() {
    final forecast = _dateFromValue(_ticket['previsao_solucao_em']);
    final canEdit =
        _canTreat &&
        (_ticketStatus == TicketStatus.newTicket ||
            _ticketStatus == TicketStatus.inProgress);
    final activeTicket = !_isClosed && !_isSolved;

    return _sectionCard(
      icon: Icons.event_available_outlined,
      title: activeTicket ? 'Previsão de solução' : 'Última previsão informada',
      trailing: _forecastHistory.isEmpty
          ? null
          : _smallBadge(
              '${_forecastHistory.length} ${_forecastHistory.length == 1 ? 'alteração' : 'alterações'}',
              context.appPalette.link,
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: context.appPalette.surfaceContainer,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: context.appPalette.cardBorder),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  forecast == null
                      ? Icons.event_busy_outlined
                      : Icons.calendar_month_rounded,
                  color: forecast == null
                      ? context.appPalette.textSecondary
                      : context.appPalette.brandTitle,
                  size: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        forecast == null
                            ? 'Ainda não informada'
                            : _formatForecastDate(forecast),
                        style: context.appTextStyles.fieldLabel.copyWith(
                          color: forecast == null
                              ? context.appPalette.textSecondary
                              : context.appPalette.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        forecast == null
                            ? (_isRequester
                                  ? 'A equipe informará uma estimativa durante a análise.'
                                  : 'Defina uma estimativa para orientar o requerente.')
                            : 'Estimativa informada pela equipe de atendimento.',
                        style: context.appTextStyles.screenSubtitle.copyWith(
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: context.appPalette.link.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 17,
                  color: context.appPalette.link,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    'Esta data é uma estimativa operacional, não um prazo garantido. Ela pode ser atualizada conforme a análise avançar.',
                    style: GoogleFonts.inter(
                      color: context.appPalette.textSecondary,
                      fontSize: 11,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (canEdit) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: isSubmitting ? null : () => _setSolutionForecast(),
              icon: Icon(Icons.edit_calendar_outlined, size: 18),
              label: Text(
                forecast == null ? 'DEFINIR PREVISÃO' : 'ATUALIZAR PREVISÃO',
              ),
            ),
          ],
          if (_forecastHistory.isNotEmpty) ...[
            const SizedBox(height: 8),
            Theme(
              data: Theme.of(context)
                  .copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: EdgeInsets.zero,
                dense: true,
                title: Text(
                  'Histórico de alterações',
                  style: context.appTextStyles.fieldLabel.copyWith(
                    fontSize: 12,
                  ),
                ),
                children: _forecastHistory
                    .map(_buildForecastHistoryItem)
                    .toList(growable: false),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildForecastHistoryItem(Map<String, dynamic> entry) {
    final previous = _dateFromValue(entry['previsao_anterior']);
    final next = _dateFromValue(entry['nova_previsao']);
    final changedAt = _dateFromValue(entry['alterado_em']);
    final author = entry['definido_por_nome'] as String? ?? 'Equipe técnica';

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: context.appPalette.surfaceContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            previous == null
                ? 'Primeira previsão: ${_formatForecastDate(next)}'
                : '${_formatForecastDate(previous)} → ${_formatForecastDate(next)}',
            style: context.appTextStyles.fieldLabel.copyWith(fontSize: 11),
          ),
          const SizedBox(height: 4),
          Text(
            '$author · ${_formatDate(changedAt?.toIso8601String())}',
            style: context.appTextStyles.screenSubtitle.copyWith(fontSize: 10),
          ),
        ],
      ),
    );
  }

  Widget _buildSolutionCard() {
    final pending = _pendingSolution;
    return _sectionCard(
      icon: Icons.task_alt_rounded,
      title: 'Resolução',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_closedByAi)
            _buildAiResolution()
          else if (_solutions.isEmpty)
            Text(
              _isRequester
                  ? 'A equipe ainda não enviou uma solução para aprovação.'
                  : 'Registre a solução quando o problema estiver corrigido.',
              style: context.appTextStyles.screenSubtitle,
            )
          else
            ..._solutions.map(_buildSolutionHistoryItem),
          if (pending != null && _isRequester) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: isSubmitting ? null : _rejectSolution,
                    child: const Text('RECUSAR'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: isSubmitting ? null : _acceptSolution,
                    child: const Text('ACEITAR'),
                  ),
                ),
              ],
            ),
          ] else if (pending != null && _canTreat) ...[
            const SizedBox(height: 10),
            Text(
              'Aguardando a aprovação do requerente.',
              style: context.appTextStyles.screenSubtitle.copyWith(
                color: _warningColor,
              ),
            ),
          ] else if (_canTreat && !_isClosed && !_isSolved) ...[
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: isSubmitting ? null : _proposeSolution,
              icon: Icon(Icons.check_circle_outline_rounded, size: 18),
              label: const Text('PROPOR SOLUÇÃO'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAiResolution() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.appPalette.success.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: context.appPalette.success.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Encerrado durante a triagem automática',
                  style: context.appTextStyles.fieldLabel,
                ),
              ),
              _smallBadge('Encerrado pela IA', context.appPalette.success),
            ],
          ),
          const SizedBox(height: 9),
          Text(
            _aiSolutions.isEmpty
                ? 'A orientação usada na resolução não está disponível.'
                : 'O requerente confirmou que uma das orientações registradas na seção “Orientações da IA” resolveu o problema.',
            style: context.appTextStyles.screenSubtitle,
          ),
        ],
      ),
    );
  }

  Widget _buildSolutionHistoryItem(Map<String, dynamic> solution) {
    final state = solution['estado'] as String? ?? 'aguardando';
    final color = switch (state) {
      'aceita' => context.appPalette.success,
      'recusada' => context.appPalette.error,
      _ => _warningColor,
    };
    final label = switch (state) {
      'aceita' => 'Aceita',
      'recusada' => 'Recusada',
      _ => 'Solucionado',
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _isRequester
                      ? 'Solução proposta pela equipe'
                      : 'Proposta por ${solution['proposta_por_nome'] ?? 'Técnico'}',
                  style: context.appTextStyles.fieldLabel,
                ),
              ),
              _smallBadge(label, color),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            solution['conteudo'] as String? ?? '',
            style: GoogleFonts.inter(
              color: context.appPalette.textLabel,
              fontSize: 13,
              height: 1.45,
            ),
          ),
          if (state == 'recusada') ...[
            const SizedBox(height: 9),
            Text(
              'Justificativa: ${solution['justificativa_recusa'] ?? ''}',
              style: GoogleFonts.inter(
                color: context.appPalette.error,
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSimilarTicketsCard() {
    return _sectionCard(
      icon: Icons.manage_search_rounded,
      title: 'Chamados semelhantes',
      trailing: _similarTickets.isEmpty
          ? null
          : _smallBadge(
              '${_similarTickets.length} carregados',
              context.appPalette.brandTitle,
            ),
      child: _buildSimilarTicketsContent(),
    );
  }

  Widget _buildSimilarTicketsContent() {
    if (_similarTickets.isEmpty) {
      if (_loadingSimilar) {
        return Center(child: CircularProgressIndicator());
      }
      if (_similarLoadError != null) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _similarLoadError!,
              style: context.appTextStyles.screenSubtitle,
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _reloadSimilarTickets,
              icon: Icon(Icons.refresh_rounded, size: 18),
              label: const Text('TENTAR NOVAMENTE'),
            ),
          ],
        );
      }
      return Text(
        'Nenhum chamado encerrado semelhante foi encontrado.',
        style: context.appTextStyles.screenSubtitle,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ..._similarTickets.map(_buildSimilarTicketItem),
        if (_similarLoadError != null) ...[
          Text(
            _similarLoadError!,
            textAlign: TextAlign.center,
            style: context.appTextStyles.screenSubtitle.copyWith(
              color: context.appPalette.error,
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (_loadingSimilar)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_hasMoreSimilar)
          OutlinedButton.icon(
            onPressed: _loadMoreSimilarTickets,
            icon: Icon(
              _similarLoadError == null
                  ? Icons.expand_more_rounded
                  : Icons.refresh_rounded,
              size: 18,
            ),
            label: Text(
              _similarLoadError == null ? 'VER MAIS 3' : 'TENTAR NOVAMENTE',
            ),
          ),
      ],
    );
  }

  Widget _buildSimilarTicketItem(Map<String, dynamic> ticket) {
    final ticketId = ticket['id'];
    final keywords = (ticket['palavras_chave'] as List<dynamic>? ?? const [])
        .whereType<String>()
        .join(', ');
    final wordsInCommon = (ticket['palavras_em_comum'] as num? ?? 0).toInt();

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.appPalette.surfaceContainer,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: context.appPalette.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  ticket['titulo'] as String? ?? 'Chamado',
                  style: context.appTextStyles.fieldLabel,
                ),
              ),
              if (wordsInCommon > 0)
                _smallBadge(
                  '$wordsInCommon ${wordsInCommon == 1 ? 'termo' : 'termos'}',
                  context.appPalette.success,
                ),
            ],
          ),
          if (keywords.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              keywords,
              style: GoogleFonts.inter(
                color: context.appPalette.brandTitle,
                fontSize: 11,
              ),
            ),
          ],
          const SizedBox(height: 7),
          Text(
            ticket['solucao_registrada'] as String? ??
                'Consulte o histórico para avaliar a resolução.',
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: context.appTextStyles.screenSubtitle,
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              key: ticketId is String
                  ? ValueKey('consultar-chamado-$ticketId')
                  : null,
              onPressed: ticketId is String
                  ? () => _openSimilarTicket(ticket)
                  : null,
              icon: Icon(Icons.open_in_new_rounded, size: 16),
              label: const Text('CONSULTAR CHAMADO'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionCard({
    required IconData icon,
    required String title,
    required Widget child,
    Widget? trailing,
  }) {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, color: context.appPalette.brandTitle, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: context.appTextStyles.screenTitle.copyWith(
                    fontSize: 16,
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  Widget _card({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.appPalette.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.appPalette.cardBorder),
      ),
      child: child,
    );
  }

  Widget _smallBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Color get _warningColor => Theme.of(context).brightness == Brightness.light
      ? const Color(0xFF7A5700)
      : const Color(0xFFFFD166);

  Widget _statusBadge(String status) {
    final ticketStatus = TicketStatus.fromDatabase(status);
    final color = switch (ticketStatus) {
      TicketStatus.closed => context.appPalette.success,
      TicketStatus.solved => _warningColor,
      TicketStatus.inProgress => context.appPalette.link,
      TicketStatus.newTicket => context.appPalette.error,
    };
    return _smallBadge(ticketStatus.label, color);
  }

  String _formatDate(dynamic value) {
    final date = value is String ? DateTime.tryParse(value)?.toLocal() : null;
    if (date == null) return 'Agora';
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$day/$month $hour:$minute';
  }

  DateTime? _dateFromValue(dynamic value) =>
      value is String ? DateTime.tryParse(value)?.toLocal() : null;

  String _formatForecastDate(DateTime? date) {
    if (date == null) return 'Data indisponível';
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year.toString();
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$day/$month/$year às $hour:$minute';
  }
}
