import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend_action.dart';
import '../../core/backend/backend_config.dart';
import '../../core/backend/onsupport_repository.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/constants/support_areas.dart';
import '../../widgets/app_bottom_nav_bar.dart';
import '../../widgets/app_notification.dart';
import '../company/company_settings_screen.dart';
import '../profile/profile_screen.dart';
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
  final ScrollController _conversationController = ScrollController();
  static const int _similarPageSize = 3;
  Map<String, dynamic>? _details;
  List<Map<String, dynamic>> _similarTickets = [];
  bool _loading = BackendConfig.isConfigured;
  bool _loadingSimilar = false;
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
  List<String> get _aiSolutions =>
      (_details?['solucoes_ia'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toList(growable: false);

  bool get _isRequester => _details?['eh_requerente'] == true;
  bool get _canTreat => _details?['pode_tratar'] == true;
  bool get _isResolved => _ticket['estado'] == 'resolvido';
  bool get _resolvedByAi =>
      _isResolved && _ticket['resolvido_por'] == 'ia';
  bool get _awaitingApproval => _ticket['estado'] == 'aguardando_aprovacao';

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
      final shouldLoadSimilar = details['pode_tratar'] == true &&
          (resetSimilar || _details == null);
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
        _similarTickets = [
          ..._similarTickets,
          ...rows.take(_similarPageSize),
        ];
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
        backgroundColor: AppColors.cardBackground,
        title: Text(title),
        content: SizedBox(
          width: 520,
          child: TextField(
            controller: controller,
            maxLength: 4000,
            minLines: 4,
            maxLines: 8,
            autofocus: true,
            style: AppTextStyles.inputText,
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

  Future<void> _proposeSolution() async {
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

  Future<void> _acceptSolution() async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: const Text('Confirmar solução'),
        content: const Text(
          'Ao confirmar, o chamado será encerrado como resolvido.',
        ),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: _buildTopAppBar(),
      bottomNavigationBar: AppBottomNavBar(
        currentIndex: _currentNavIndex,
        showCompanyTab: widget.isAdmin,
        showQueueTab: widget.canAccessQueue,
        onTap: _handleNavTap,
      ),
      body: SafeArea(child: _buildBody()),
    );
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_loadError != null || _details == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                color: AppColors.error,
                size: 34,
              ),
              const SizedBox(height: 12),
              Text(
                _loadError ?? 'Chamado indisponível.',
                style: AppTextStyles.screenSubtitle,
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
          AppNotification.error(context, 'Não foi possível atualizar o chamado.');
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
                          const SizedBox(height: 18),
                          _buildConversationCard(),
                        ],
                      );
                      final side = Column(
                        children: [
                          _buildAssignmentCard(),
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
      backgroundColor: AppColors.surface.withValues(alpha: 0.9),
      elevation: 0,
      title: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [Color(0xFF0066FF), Color(0xFF001849)],
              ),
            ),
            child: const Icon(
              Icons.terminal_rounded,
              size: 18,
              color: AppColors.brandTitle,
            ),
          ),
          const SizedBox(width: 10),
          Text(
            'OnSupport',
            style: AppTextStyles.brandLogo.copyWith(fontSize: 22),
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
        icon: const Icon(Icons.arrow_back_rounded, size: 18),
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
            children: [
              Text(
                '#${id.substring(0, 8).toUpperCase()}',
                style: AppTextStyles.sectionHeader,
              ),
              _statusBadge(_ticket['estado'] as String? ?? 'aberto'),
              _smallBadge(SupportAreas.label(category), AppColors.brandTitle),
              _smallBadge(
                _isRequester ? 'Visão do requerente' : 'Visão técnica',
                const Color(0xFF74D7FF),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            _ticket['titulo'] as String? ?? 'Chamado',
            style: AppTextStyles.screenTitle.copyWith(fontSize: 26),
          ),
          const SizedBox(height: 8),
          Text(
            _isRequester
                ? 'Acompanhe as interações e avalie a solução enviada pela equipe.'
                : 'Solicitante: ${_requester['nome_completo'] ?? 'Usuário'} • ${_requester['email'] ?? 'E-mail indisponível'}',
            style: AppTextStyles.screenSubtitle,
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
                      backgroundColor: AppColors.surfaceContainer,
                      side: const BorderSide(color: AppColors.cardBorder),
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
          color: AppColors.textLabel,
          fontSize: 14,
          height: 1.55,
        ),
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
      title: 'Conversa do chamado',
      trailing: _smallBadge(
        '${_messages.length} ${_messages.length == 1 ? 'mensagem' : 'mensagens'}',
        AppColors.textGray,
      ),
      child: Column(
        children: [
          Container(
            height: threadHeight,
            decoration: BoxDecoration(
              color: AppColors.background.withValues(alpha: 0.42),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.cardBorder),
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
          if (_isResolved)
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
            const Icon(
              Icons.chat_bubble_outline_rounded,
              color: AppColors.textGray,
              size: 32,
            ),
            const SizedBox(height: 10),
            Text(
              _isRequester
                  ? 'Envie uma mensagem para complementar seu chamado.'
                  : 'Inicie o atendimento e converse com o requerente.',
              textAlign: TextAlign.center,
              style: AppTextStyles.screenSubtitle,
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
        ? AppColors.primaryButton.withValues(alpha: 0.2)
        : technicalAuthor
        ? const Color(0xFF18304A)
        : AppColors.surfaceContainer;
    final accentColor = own
        ? AppColors.brandTitle
        : technicalAuthor
        ? const Color(0xFF74D7FF)
        : const Color(0xFFC3F400);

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
                        Text(author, style: AppTextStyles.fieldLabel),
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
                        color: AppColors.textLabel,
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
                          color: AppColors.textGray,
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
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.cardBorder),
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
              style: AppTextStyles.inputText,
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
                : const Icon(Icons.send_rounded, size: 20),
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
        color: const Color(0xFFC3F400).withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: const Color(0xFFC3F400).withValues(alpha: 0.25),
        ),
      ),
      child: Text(
        _resolvedByAi
            ? 'Conversa encerrada após a solução da triagem automática.'
            : 'Conversa encerrada após a aprovação da solução.',
        textAlign: TextAlign.center,
        style: GoogleFonts.inter(
          color: const Color(0xFFC3F400),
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
              _resolvedByAi
                  ? 'Resolvido pela triagem automática, sem atribuição à equipe técnica.'
                  : _isRequester
                  ? 'Aguardando a primeira interação da equipe técnica.'
                  : 'Nenhum responsável interagiu neste chamado.',
              style: AppTextStyles.screenSubtitle,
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
                    style: AppTextStyles.screenSubtitle,
                  ),
                  const SizedBox(height: 9),
                ],
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _technicians
                      .map(
                        (technician) {
                          final name =
                              technician['nome_completo'] as String? ??
                              'Responsável';
                          final role = technician['papel'] as String?;
                          return _smallBadge(
                            role == null ? name : '$name · ${_roleLabel(role)}',
                            const Color(0xFF74D7FF),
                          );
                        },
                      )
                      .toList(growable: false),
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
          if (_resolvedByAi)
            _buildAiResolution()
          else if (_solutions.isEmpty)
            Text(
              _isRequester
                  ? 'A equipe ainda não enviou uma solução para aprovação.'
                  : 'Registre a solução quando o problema estiver corrigido.',
              style: AppTextStyles.screenSubtitle,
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
              style: AppTextStyles.screenSubtitle.copyWith(
                color: const Color(0xFFFFD166),
              ),
            ),
          ] else if (_canTreat && !_isResolved && !_awaitingApproval) ...[
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: isSubmitting ? null : _proposeSolution,
              icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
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
        color: const Color(0xFFC3F400).withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: const Color(0xFFC3F400).withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Resolvido durante a triagem automática',
                  style: AppTextStyles.fieldLabel,
                ),
              ),
              _smallBadge('Resolvido pela IA', const Color(0xFFC3F400)),
            ],
          ),
          const SizedBox(height: 9),
          if (_aiSolutions.isEmpty)
            Text(
              'A orientação usada na resolução não está disponível.',
              style: AppTextStyles.screenSubtitle,
            )
          else
            ..._aiSolutions.map(
              (solution) => Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 2),
                      child: Icon(
                        Icons.check_circle_rounded,
                        color: Color(0xFFC3F400),
                        size: 16,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        solution,
                        style: GoogleFonts.inter(
                          color: AppColors.textLabel,
                          fontSize: 13,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSolutionHistoryItem(Map<String, dynamic> solution) {
    final state = solution['estado'] as String? ?? 'aguardando';
    final color = switch (state) {
      'aceita' => const Color(0xFFC3F400),
      'recusada' => AppColors.error,
      _ => const Color(0xFFFFD166),
    };
    final label = switch (state) {
      'aceita' => 'Aceita',
      'recusada' => 'Recusada',
      _ => 'Aguardando aprovação',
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
                  style: AppTextStyles.fieldLabel,
                ),
              ),
              _smallBadge(label, color),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            solution['conteudo'] as String? ?? '',
            style: GoogleFonts.inter(
              color: AppColors.textLabel,
              fontSize: 13,
              height: 1.45,
            ),
          ),
          if (state == 'recusada') ...[
            const SizedBox(height: 9),
            Text(
              'Justificativa: ${solution['justificativa_recusa'] ?? ''}',
              style: GoogleFonts.inter(
                color: AppColors.error,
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
              AppColors.brandTitle,
            ),
      child: _buildSimilarTicketsContent(),
    );
  }

  Widget _buildSimilarTicketsContent() {
    if (_similarTickets.isEmpty) {
      if (_loadingSimilar) {
        return const Center(child: CircularProgressIndicator());
      }
      if (_similarLoadError != null) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_similarLoadError!, style: AppTextStyles.screenSubtitle),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _reloadSimilarTickets,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('TENTAR NOVAMENTE'),
            ),
          ],
        );
      }
      return Text(
        'Nenhum chamado resolvido semelhante foi encontrado.',
        style: AppTextStyles.screenSubtitle,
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
            style: AppTextStyles.screenSubtitle.copyWith(color: AppColors.error),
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
    final keywords =
        (ticket['palavras_chave'] as List<dynamic>? ?? const [])
            .whereType<String>()
            .join(', ');
    final wordsInCommon = (ticket['palavras_em_comum'] as num? ?? 0).toInt();

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.cardBorder),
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
                  style: AppTextStyles.fieldLabel,
                ),
              ),
              if (wordsInCommon > 0)
                _smallBadge(
                  '$wordsInCommon ${wordsInCommon == 1 ? 'termo' : 'termos'}',
                  const Color(0xFFC3F400),
                ),
            ],
          ),
          if (keywords.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              keywords,
              style: GoogleFonts.inter(
                color: AppColors.brandTitle,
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
            style: AppTextStyles.screenSubtitle,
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
              icon: const Icon(Icons.open_in_new_rounded, size: 16),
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
              Icon(icon, color: AppColors.brandTitle, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: AppTextStyles.screenTitle.copyWith(fontSize: 16),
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
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.cardBorder),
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

  Widget _statusBadge(String status) {
    final color = switch (status) {
      'resolvido' => const Color(0xFFC3F400),
      'aguardando_aprovacao' => const Color(0xFFFFD166),
      'em_andamento' => const Color(0xFF74D7FF),
      'em_analise' => AppColors.brandTitle,
      _ => AppColors.error,
    };
    final label = switch (status) {
      'resolvido' => 'Resolvido',
      'aguardando_aprovacao' => 'Aguardando aprovação',
      'em_andamento' => 'Em andamento',
      'em_analise' => 'Em análise',
      _ => 'Aberto',
    };
    return _smallBadge(label, color);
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
}
