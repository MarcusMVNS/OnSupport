import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/onsupport_repository.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/constants/app_text_styles.dart';
import '../../widgets/app_bottom_nav_bar.dart';
import '../../widgets/app_notification.dart';
import '../company/company_settings_screen.dart';
import '../profile/profile_screen.dart';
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

    setState(() => _isFinalizing = true);
    try {
      final ticketId = await _repository.finishAiTriage(
        triageId: triageId,
        resolved: resolved,
      );
      if (!mounted) return;
      final displayId = '#${ticketId.substring(0, 8).toUpperCase()}';
      setState(() {
        _isFinalizing = false;
        _flowFinished = true;
        _messages.add(
          ChatMessage(
            text: resolved
                ? 'Ótimo! O atendimento $displayId foi documentado como resolvido pela IA.'
                : 'O chamado $displayId foi documentado e enviado para a Fila de atendimento.',
            sender: ChatSender.ai,
            timestamp: DateTime.now(),
          ),
        );
      });
      AppNotification.success(
        context,
        resolved
            ? 'Atendimento $displayId criado e registrado como resolvido pela IA.'
            : 'Chamado $displayId criado e enviado para a fila.',
      );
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

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 768;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: _buildTopAppBar(),
      bottomNavigationBar: AppBottomNavBar(
        currentIndex: _currentNavIndex,
        showCompanyTab: widget.isAdmin,
        showQueueTab: widget.canAccessQueue,
        onTap: _handleNavTap,
      ),
      body: SafeArea(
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
                  color: AppColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(20.0),
                  border: Border.all(color: AppColors.cardBorder, width: 1.0),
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
                                  color: Colors.white.withValues(alpha: 0.05),
                                  borderRadius: BorderRadius.circular(12.0),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.08),
                                    width: 1.0,
                                  ),
                                ),
                                child: Text(
                                  'Hoje, 14:32',
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    color: AppColors.textGray,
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
    );
  }

  /// TopAppBar com logotipo e avatar
  PreferredSizeWidget _buildTopAppBar() {
    return AppBar(
      backgroundColor: AppColors.surface.withValues(alpha: 0.85),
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
                color: Colors.white.withValues(alpha: 0.2),
                width: 1.0,
              ),
              gradient: const RadialGradient(
                colors: [Color(0xFF0066FF), Color(0xFF001849)],
              ),
            ),
            child: const Center(
              child: Icon(
                Icons.terminal_rounded,
                size: 18,
                color: AppColors.brandTitle,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            'OnSupport',
            style: AppTextStyles.brandLogo.copyWith(fontSize: 22),
          ),
        ],
      ),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1.0),
        child: Container(color: const Color(0x1AFFFFFF), height: 1.0),
      ),
    );
  }

  /// 1. Cabeçalho Interno do Chat
  Widget _buildChatHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18.0, vertical: 14.0),
      decoration: const BoxDecoration(
        color: AppColors.surfaceContainer,
        border: Border(
          bottom: BorderSide(color: Color(0x14FFFFFF), width: 1.0),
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
                  color: AppColors.primaryButton.withValues(alpha: 0.2),
                  border: Border.all(
                    color: AppColors.primaryButton.withValues(alpha: 0.4),
                    width: 1.0,
                  ),
                ),
                child: const Center(
                  child: Icon(
                    Icons.smart_toy_rounded,
                    size: 20,
                    color: AppColors.brandTitle,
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
                      color: AppColors.brandTitle,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'ATIVO',
                    style: GoogleFonts.inter(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFFC3F400),
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ],
          ),
          IconButton(
            icon: const Icon(
              Icons.refresh_rounded,
              color: AppColors.textGray,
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
                    AppColors.primaryButton.withValues(alpha: 0.25),
                    AppColors.primaryButton.withValues(alpha: 0.12),
                  ],
                ),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16.0),
                  bottomLeft: Radius.circular(16.0),
                  bottomRight: Radius.circular(16.0),
                  topRight: Radius.circular(4.0),
                ),
                border: Border.all(
                  color: AppColors.brandTitle.withValues(alpha: 0.25),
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
                  color: AppColors.textWhite,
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
              color: AppColors.surfaceContainer,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.1),
                width: 1.0,
              ),
            ),
            child: const Center(
              child: Icon(
                Icons.smart_toy_rounded,
                size: 16,
                color: AppColors.brandTitle,
              ),
            ),
          ),

          // Caixa da Resposta da IA
          Flexible(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 560),
              padding: const EdgeInsets.all(18.0),
              decoration: BoxDecoration(
                color: AppColors.surfaceContainer,
                borderRadius: const BorderRadius.only(
                  topRight: Radius.circular(16.0),
                  bottomLeft: Radius.circular(16.0),
                  bottomRight: Radius.circular(16.0),
                  topLeft: Radius.circular(4.0),
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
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
                      color: AppColors.textWhite,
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

                    const Divider(color: Color(0x14FFFFFF), height: 1),
                    const SizedBox(height: 10),

                    Text(
                      'Alguma dessas ações resolveu o problema?',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontStyle: FontStyle.italic,
                        color: AppColors.textGray,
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
                            backgroundColor: AppColors.primaryButton,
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
                              const Icon(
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
                            foregroundColor: AppColors.textWhite,
                            side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.15),
                            ),
                            backgroundColor: Colors.white.withValues(
                              alpha: 0.04,
                            ),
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
                              const Icon(
                                Icons.error_outline_rounded,
                                size: 16,
                                color: AppColors.error,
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
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(10.0),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: AppColors.primaryButton.withValues(alpha: 0.18),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                '${index + 1}',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.brandTitle,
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
                color: AppColors.textLabel,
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
            style: GoogleFonts.inter(fontSize: 13, color: AppColors.textGray),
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
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: Color(0x14FFFFFF), width: 1.0)),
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
              style: AppTextStyles.inputText,
              decoration: InputDecoration(
                hintText: _flowFinished
                    ? 'Triagem concluída'
                    : _triageId != null
                    ? 'Informe se uma das soluções funcionou'
                    : 'Descreva o problema de TI...',
                hintStyle: AppTextStyles.inputPlaceholder,
                filled: true,
                fillColor: AppColors.inputBackground,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16.0,
                  vertical: 12.0,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10.0),
                  borderSide: const BorderSide(color: AppColors.inputBorder),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10.0),
                  borderSide: const BorderSide(
                    color: AppColors.inputBorderFocused,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          IconButton(
            onPressed: inputEnabled ? _handleSendMessage : null,
            style: IconButton.styleFrom(
              backgroundColor: AppColors.primaryButton,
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
                : const Icon(Icons.send_rounded, size: 18),
          ),
        ],
      ),
    );
  }
}
