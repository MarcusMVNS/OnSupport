import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/onsupport_repository.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/models/ticket_attachment.dart';
import '../../core/theme/app_palette.dart';
import '../../widgets/app_bottom_nav_bar.dart';
import '../../widgets/app_notification.dart';
import '../company/company_settings_screen.dart';
import '../profile/profile_screen.dart';
import '../projects/projects_screen.dart';
import 'ticket_attachment_picker.dart';
import 'tickets_screen.dart';

/// Tipo de remetente da mensagem no chat
enum ChatSender { user, ai }

/// Modelo de mensagem no Chat com IA
class ChatMessage {
  final String text;
  final ChatSender sender;
  final DateTime timestamp;
  final bool hasActionButtons;

  ChatMessage({
    required this.text,
    required this.sender,
    required this.timestamp,
    this.hasActionButtons = false,
  });
}

class _TriageComplementDraft {
  const _TriageComplementDraft({required this.text, required this.attachments});

  final String? text;
  final List<TicketAttachment> attachments;
}

/// Tela de Chatbot com IA para Criação Inteligente de Chamados
class AiChatTicketScreen extends StatefulWidget {
  final bool isAdmin;
  final bool canAccessQueue;

  const AiChatTicketScreen({
    super.key,
    this.isAdmin = false,
    this.canAccessQueue = false,
  });

  @override
  State<AiChatTicketScreen> createState() => _AiChatTicketScreenState();
}

class _AiChatTicketScreenState extends State<AiChatTicketScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final int _currentNavIndex = 1; // Aba Tickets

  late List<ChatMessage> _messages;
  String? _triageId;
  List<String> _solutions = const [];
  bool _isLoadingTriage = false;
  bool _isFinalizing = false;
  bool _flowFinished = false;

  @override
  void initState() {
    super.initState();
    _initializeChat();
  }

  OnSupportRepository get _repository =>
      OnSupportRepository(Supabase.instance.client);

  void _initializeChat() {
    _triageId = null;
    _solutions = const [];
    _isLoadingTriage = false;
    _isFinalizing = false;
    _flowFinished = false;
    _messages = [
      ChatMessage(
        text: 'Descreva o seu problema de TI em uma mensagem. Vou analisar e sugerir duas verificações antes de registrar o chamado.',
        sender: ChatSender.ai,
        timestamp: DateTime.now(),
      ),
    ];
  }

  void _resetChat() {
    setState(_initializeChat);
    _messageController.clear();
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _handleNavTap(int index) {
    if (index == _currentNavIndex) return;

    if (index == 0) {
      Navigator.popUntil(context, (route) => route.isFirst);
    } else if (index == 1) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => TicketsScreen(
            isAdmin: widget.isAdmin,
            canAccessQueue: widget.canAccessQueue,
          ),
        ),
      );
    } else if (index == 2 && widget.canAccessQueue) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => TicketsScreen(
            isAdmin: widget.isAdmin,
            canAccessQueue: true,
            queueMode: true,
          ),
        ),
      );
    } else if (index == 3) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ProfileScreen(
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
      Navigator.pushReplacement<void, void>(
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

  Future<void> _handleSendMessage() async {
    final text = _messageController.text.trim();
    if (text.length < 3 ||
        _isLoadingTriage ||
        _isFinalizing ||
        _triageId != null ||
        _flowFinished) {
      return;
    }

    setState(() {
      _messages.add(
        ChatMessage(
          text: text,
          sender: ChatSender.user,
          timestamp: DateTime.now(),
        ),
      );
      _messageController.clear();
      _isLoadingTriage = true;
    });

    _scrollToBottom();

    try {
      final result = await _repository.startAiTriage(text);
      if (!mounted) return;
      setState(() {
        _isLoadingTriage = false;
        _triageId = result.inScope ? result.triageId : null;
        _solutions = result.solutions;
        _flowFinished = !result.inScope;
        _messages.add(
          ChatMessage(
            text: result.message,
            sender: ChatSender.ai,
            timestamp: DateTime.now(),
            hasActionButtons: result.inScope,
          ),
        );
      });
      _scrollToBottom();
    } on TriageException catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoadingTriage = false;
        _messages.add(
          ChatMessage(
            text: error.message,
            sender: ChatSender.ai,
            timestamp: DateTime.now(),
          ),
        );
      });
      _scrollToBottom();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoadingTriage = false;
        _messages.add(
          ChatMessage(
            text: 'Não foi possível interpretar a resposta da triagem.',
            sender: ChatSender.ai,
            timestamp: DateTime.now(),
          ),
        );
      });
      _scrollToBottom();
    }
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _finishTriage(bool resolved) async {
    final triageId = _triageId;
    if (triageId == null || _isFinalizing) return;

    final complement = resolved ? null : await _requestComplement();
    if (!resolved && complement == null) return;

    setState(() => _isFinalizing = true);
    try {
      final completion = resolved
          ? TriageCompletionResult(
              ticketId: await _repository.finishAiTriage(
                triageId: triageId,
                resolved: true,
              ),
            )
          : await _repository.finishAiTriageWithComplement(
              triageId: triageId,
              complement: complement!.text,
              attachments: complement.attachments,
            );
      if (!mounted) return;
      final ticketId = completion.ticketId;
      final displayId = '#${ticketId.substring(0, 8).toUpperCase()}';
      setState(() {
        _isFinalizing = false;
        _flowFinished = true;
        _messages.add(
          ChatMessage(
            text: resolved
                ? 'Ótimo! O atendimento $displayId foi documentado e encerrado pela IA.'
                : 'O chamado $displayId foi documentado e enviado para a Fila de atendimento.',
            sender: ChatSender.ai,
            timestamp: DateTime.now(),
          ),
        );
      });
      final successMessage = resolved
          ? 'Atendimento $displayId criado e encerrado pela IA.'
          : 'Chamado $displayId criado e enviado para a fila.';
      if (completion.attachmentsFailed > 0) {
        AppNotification.info(
          context,
          '$successMessage ${completion.attachmentsFailed} anexo(s) não foram enviados.',
        );
      } else {
        AppNotification.success(context, successMessage);
      }
      _scrollToBottom();
    } catch (_) {
      if (!mounted) return;
      setState(() => _isFinalizing = false);
      AppNotification.error(
        context,
        'Não foi possível registrar o resultado. Tente novamente.',
      );
    }
  }

  Future<_TriageComplementDraft?> _requestComplement() async {
    final controller = TextEditingController();
    final attachments = <TicketAttachment>[];
    String? validationMessage;

    final result = await showDialog<_TriageComplementDraft>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: context.appPalette.cardBackground,
          title: const Text('Complementar chamado'),
          content: SizedBox(
            width: 600,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Conte o que aconteceu após as tentativas e adicione evidências que possam ajudar a equipe técnica.',
                    style: context.appTextStyles.screenSubtitle,
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: controller,
                    minLines: 4,
                    maxLines: 8,
                    maxLength: 4000,
                    autofocus: true,
                    style: context.appTextStyles.inputText,
                    decoration: const InputDecoration(
                      labelText: 'Informações adicionais (opcional)',
                      hintText: 'Ex.: o equipamento acendeu, mas continua sem exibir imagem.',
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      try {
                        final selected = await pickTicketAttachments();
                        if (!dialogContext.mounted || selected.isEmpty) return;
                        if (attachments.length + selected.length > 5) {
                          setDialogState(
                            () => validationMessage =
                                'É permitido enviar no máximo 5 anexos.',
                          );
                          return;
                        }
                        setDialogState(() {
                          attachments.addAll(selected);
                          validationMessage = null;
                        });
                      } on TicketAttachmentException catch (error) {
                        if (dialogContext.mounted) {
                          setDialogState(
                            () => validationMessage = error.message,
                          );
                        }
                      }
                    },
                    icon: const Icon(Icons.attach_file_rounded, size: 18),
                    label: const Text('ADICIONAR IMAGENS OU ARQUIVOS'),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Até 5 arquivos de 5 MB cada: JPEG, PNG, WebP, PDF ou TXT.',
                    style: context.appTextStyles.screenSubtitle.copyWith(
                      fontSize: 11,
                    ),
                  ),
                  if (attachments.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    ...attachments.asMap().entries.map((entry) {
                      final attachment = entry.value;
                      final isImage = attachment.contentType.startsWith(
                        'image/',
                      );
                      return Container(
                        margin: const EdgeInsets.only(bottom: 7),
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: context.appPalette.surfaceContainer,
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(
                            color: context.appPalette.cardBorder,
                          ),
                        ),
                        child: Row(
                          children: [
                            if (isImage)
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: Image.memory(
                                  attachment.bytes,
                                  width: 42,
                                  height: 42,
                                  fit: BoxFit.cover,
                                ),
                              )
                            else
                              SizedBox(
                                width: 42,
                                height: 42,
                                child: Icon(
                                  attachment.contentType == 'application/pdf'
                                      ? Icons.picture_as_pdf_outlined
                                      : Icons.description_outlined,
                                ),
                              ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                attachment.fileName,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: context.appTextStyles.fieldLabel,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Remover anexo',
                              onPressed: () => setDialogState(
                                () => attachments.removeAt(entry.key),
                              ),
                              icon: const Icon(Icons.close_rounded, size: 18),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                  if (validationMessage != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      validationMessage!,
                      style: TextStyle(color: context.appPalette.error),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('CANCELAR'),
            ),
            ElevatedButton.icon(
              onPressed: () {
                final text = controller.text.trim();
                if (text.isNotEmpty && text.length < 3) {
                  setDialogState(
                    () => validationMessage = 'Escreva pelo menos 3 caracteres ou deixe o texto vazio.',
                  );
                  return;
                }
                Navigator.pop(
                  dialogContext,
                  _TriageComplementDraft(
                    text: text.isEmpty ? null : text,
                    attachments: List.unmodifiable(attachments),
                  ),
                );
              },
              icon: const Icon(Icons.send_rounded, size: 18),
              label: const Text('ENVIAR PARA A FILA'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 768;

    final navigation = AppBottomNavBar(
      currentIndex: _currentNavIndex,
      showCompanyTab: widget.isAdmin,
      showQueueTab: widget.canAccessQueue,
      showProjectsTab: widget.canAccessQueue,
      onTap: _handleNavTap,
    );
    return Scaffold(
      backgroundColor: context.appPalette.background,
      appBar: _buildTopAppBar(),
      bottomNavigationBar: navigation,
      body: AppBottomNavBar.frame(
        context,
        navigation,
        SafeArea(
          child: Center(
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop
                    ? AppSpacing.marginDesktop
                    : AppSpacing.marginMobile,
                vertical: 16.0,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 780),
                child: Container(
                  decoration: BoxDecoration(
                    color: context.appPalette.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(20.0),
                    border: Border.all(
                      color: context.appPalette.cardBorder,
                      width: 1.0,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x66000000),
                        blurRadius: 24,
                        offset: Offset(0, 8),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20.0),
                    child: Column(
                      children: [
                        // 1. Header do Chatbot
                        _buildChatHeader(),

                        // 2. Área de Mensagens
                        Expanded(
                          child: ListView(
                            controller: _scrollController,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16.0,
                              vertical: 18.0,
                            ),
                            children: [
                              // Timestamp Centralizado
                              Center(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12.0,
                                    vertical: 4.0,
                                  ),
                                  decoration: BoxDecoration(
                                    color: context.appPalette.surfaceContainer,
                                    borderRadius: BorderRadius.circular(12.0),
                                    border: Border.all(
                                      color: context.appPalette.cardBorder,
                                      width: 1.0,
                                    ),
                                  ),
                                  child: Text(
                                    'Hoje, 14:32',
                                    style: GoogleFonts.inter(
                                      fontSize: 11,
                                      color: context.appPalette.textSecondary,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 20),

                              // Mensagens do Chat
                              ..._messages.map((msg) {
                                if (msg.sender == ChatSender.user) {
                                  return _buildUserMessage(msg.text);
                                } else {
                                  return _buildAiMessage(
                                    msg.text,
                                    hasActions: msg.hasActionButtons,
                                  );
                                }
                              }),
                              if (_isLoadingTriage) _buildLoadingMessage(),
                            ],
                          ),
                        ),

                        // 3. Barra de Digitação de Mensagem
                        _buildChatInput(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// TopAppBar com logotipo e avatar
  PreferredSizeWidget _buildTopAppBar() {
    return AppBar(
      backgroundColor: context.appPalette.surface.withValues(alpha: 0.85),
      elevation: 0,
      centerTitle: false,
      title: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: context.appPalette.brandTitle.withValues(alpha: 0.35),
                width: 1.0,
              ),
              gradient: const RadialGradient(
                colors: [Color(0xFF0066FF), Color(0xFF001849)],
              ),
            ),
            child: Center(
              child: Icon(
                Icons.terminal_rounded,
                size: 18,
                color: context.appPalette.brandTitle,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            'OnSupport',
            style: context.appTextStyles.brandLogo.copyWith(fontSize: 22),
          ),
        ],
      ),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1.0),
        child: Container(color: context.appPalette.cardBorder, height: 1.0),
      ),
    );
  }

  /// 1. Cabeçalho Interno do Chat
  Widget _buildChatHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18.0, vertical: 14.0),
      decoration: BoxDecoration(
        color: context.appPalette.surfaceContainer,
        border: Border(
          bottom: BorderSide(color: context.appPalette.cardBorder, width: 1.0),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              // Ícone com glow azul e indicador AI
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: context.appPalette.primary.withValues(alpha: 0.2),
                  border: Border.all(
                    color: context.appPalette.primary.withValues(alpha: 0.4),
                    width: 1.0,
                  ),
                ),
                child: Center(
                  child: Icon(
                    Icons.smart_toy_rounded,
                    size: 20,
                    color: context.appPalette.brandTitle,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'OnSupport AI Assistant',
                    style: GoogleFonts.sora(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: context.appPalette.brandTitle,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'ATIVO',
                    style: GoogleFonts.inter(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: context.appPalette.success,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ],
          ),
          IconButton(
            icon: Icon(
              Icons.refresh_rounded,
              color: context.appPalette.textSecondary,
              size: 20,
            ),
            onPressed: _isLoadingTriage || _isFinalizing ? null : _resetChat,
            tooltip: 'Reiniciar Chat',
          ),
        ],
      ),
    );
  }

  /// Balão de Mensagem do Usuário
  Widget _buildUserMessage(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Flexible(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 520),
              padding: const EdgeInsets.all(16.0),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    context.appPalette.primary.withValues(alpha: 0.25),
                    context.appPalette.primary.withValues(alpha: 0.12),
                  ],
                ),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16.0),
                  bottomLeft: Radius.circular(16.0),
                  bottomRight: Radius.circular(16.0),
                  topRight: Radius.circular(4.0),
                ),
                border: Border.all(
                  color: context.appPalette.brandTitle.withValues(alpha: 0.25),
                  width: 1.0,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x1A0066FF),
                    blurRadius: 12,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Text(
                text,
                style: GoogleFonts.inter(
                  fontSize: 14,
                  height: 1.4,
                  color: context.appPalette.textPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Balão de Mensagem da IA com Sugestões e Botões de Ação
  Widget _buildAiMessage(String text, {bool hasActions = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Avatar do Bot
          Container(
            width: 32,
            height: 32,
            margin: const EdgeInsets.only(top: 4.0, right: 10.0),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: context.appPalette.surfaceContainer,
              border: Border.all(
                color: context.appPalette.cardBorder,
                width: 1.0,
              ),
            ),
            child: Center(
              child: Icon(
                Icons.smart_toy_rounded,
                size: 16,
                color: context.appPalette.brandTitle,
              ),
            ),
          ),

          // Caixa da Resposta da IA
          Flexible(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 560),
              padding: const EdgeInsets.all(18.0),
              decoration: BoxDecoration(
                color: context.appPalette.surfaceContainer,
                borderRadius: const BorderRadius.only(
                  topRight: Radius.circular(16.0),
                  bottomLeft: Radius.circular(16.0),
                  bottomRight: Radius.circular(16.0),
                  topLeft: Radius.circular(4.0),
                ),
                border: Border.all(
                  color: context.appPalette.cardBorder,
                  width: 1.0,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    text,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      height: 1.4,
                      color: context.appPalette.textPrimary,
                    ),
                  ),

                  // Soluções Rápidas de Triagem
                  if (hasActions && !_flowFinished) ...[
                    const SizedBox(height: 14),
                    for (var index = 0; index < _solutions.length; index++) ...[
                      _buildSolutionCard(index, _solutions[index]),
                      if (index < _solutions.length - 1)
                        const SizedBox(height: 10),
                    ],
                    const SizedBox(height: 14),

                    Divider(color: context.appPalette.cardBorder, height: 1),
                    const SizedBox(height: 10),

                    Text(
                      'Alguma dessas ações resolveu o problema?',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontStyle: FontStyle.italic,
                        color: context.appPalette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Botões de Ação
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final isMobile = constraints.maxWidth < 400;

                        final buttonFuncionou = ElevatedButton(
                          onPressed: _isFinalizing
                              ? null
                              : () => _finishTriage(true),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: context.appPalette.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14.0,
                              vertical: 12.0,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8.0),
                            ),
                            elevation: 4,
                            shadowColor: const Color(0x660066FF),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.check_circle_outline_rounded,
                                size: 16,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Deu certo',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        );

                        final buttonNaoFuncionou = OutlinedButton(
                          onPressed: _isFinalizing
                              ? null
                              : () => _finishTriage(false),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: context.appPalette.textPrimary,
                            side: BorderSide(
                              color: context.appPalette.inputBorder,
                            ),
                            backgroundColor:
                                context.appPalette.surfaceContainerHigh,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14.0,
                              vertical: 12.0,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8.0),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.error_outline_rounded,
                                size: 16,
                                color: context.appPalette.error,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Não deu certo',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        );

                        if (isMobile) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              buttonFuncionou,
                              const SizedBox(height: 8),
                              buttonNaoFuncionou,
                            ],
                          );
                        }

                        return Row(
                          children: [
                            Expanded(child: buttonFuncionou),
                            const SizedBox(width: 8),
                            Expanded(child: buttonNaoFuncionou),
                          ],
                        );
                      },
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

  Widget _buildSolutionCard(int index, String solution) {
    return Container(
      padding: const EdgeInsets.all(12.0),
      decoration: BoxDecoration(
        color: context.appPalette.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(10.0),
        border: Border.all(color: context.appPalette.cardBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: context.appPalette.primary.withValues(alpha: 0.18),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                '${index + 1}',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: context.appPalette.brandTitle,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              solution,
              style: GoogleFonts.inter(
                fontSize: 13,
                height: 1.35,
                color: context.appPalette.textLabel,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingMessage() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Row(
        children: [
          const SizedBox(
            width: 32,
            height: 32,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 12),
          Text(
            'Analisando o problema...',
            style: GoogleFonts.inter(
              fontSize: 13,
              color: context.appPalette.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  /// 3. Campo Inferior de Digitação
  Widget _buildChatInput() {
    final inputEnabled =
        !_isLoadingTriage &&
        !_isFinalizing &&
        _triageId == null &&
        !_flowFinished;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
      decoration: BoxDecoration(
        color: context.appPalette.surface,
        border: Border(
          top: BorderSide(color: context.appPalette.cardBorder, width: 1.0),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _messageController,
              enabled: inputEnabled,
              maxLength: 4000,
              buildCounter: (
                context, {
                required currentLength,
                required isFocused,
                required maxLength,
              }) => null,
              onSubmitted: inputEnabled ? (_) => _handleSendMessage() : null,
              style: context.appTextStyles.inputText,
              decoration: InputDecoration(
                hintText: _flowFinished
                    ? 'Triagem concluída'
                    : _triageId != null
                    ? 'Informe se uma das soluções funcionou'
                    : 'Descreva o problema de TI...',
                hintStyle: context.appTextStyles.inputPlaceholder,
                filled: true,
                fillColor: context.appPalette.inputBackground,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16.0,
                  vertical: 12.0,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10.0),
                  borderSide: BorderSide(color: context.appPalette.inputBorder),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10.0),
                  borderSide: BorderSide(
                    color: context.appPalette.inputBorderFocused,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          IconButton(
            onPressed: inputEnabled ? _handleSendMessage : null,
            style: IconButton.styleFrom(
              backgroundColor: context.appPalette.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10.0),
              ),
              padding: const EdgeInsets.all(12.0),
            ),
            icon: _isLoadingTriage
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Icon(Icons.send_rounded, size: 18),
          ),
        ],
      ),
    );
  }
}
