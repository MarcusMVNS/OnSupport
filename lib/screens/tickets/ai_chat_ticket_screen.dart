import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/constants/app_text_styles.dart';
import '../../widgets/app_bottom_nav_bar.dart';
import '../profile/profile_screen.dart';

/// Tipo de remetente da mensagem no chat
enum ChatSender {
  user,
  ai,
}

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

  const AiChatTicketScreen({
    super.key,
    this.isAdmin = false,
  });

  @override
  State<AiChatTicketScreen> createState() => _AiChatTicketScreenState();
}

class _AiChatTicketScreenState extends State<AiChatTicketScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  int _currentNavIndex = 1; // Aba Tickets

  late List<ChatMessage> _messages;
  bool _isTicketCreated = false;

  @override
  void initState() {
    super.initState();
    _initChat();
  }

  void _initChat() {
    setState(() {
      _isTicketCreated = false;
      _problemResolved = false;
      _messages = [
        ChatMessage(
          text: 'Meu computador não liga e não dá sinal de vida.',
          sender: ChatSender.user,
          timestamp: DateTime.now().subtract(const Duration(minutes: 2)),
        ),
        ChatMessage(
          text:
              'Entendido. Antes de abrirmos um chamado, tente estas duas soluções rápidas:',
          sender: ChatSender.ai,
          timestamp: DateTime.now().subtract(const Duration(minutes: 1)),
          hasActionButtons: true,
        ),
      ];
    });
  }

  bool _problemResolved = false;

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _handleNavTap(int index) {
    if (index == _currentNavIndex) return;

    if (index == 0) {
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      }
    } else if (index == 3) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ProfileScreen(isAdmin: widget.isAdmin),
        ),
      ).then((_) {
        if (mounted) setState(() => _currentNavIndex = 1);
      });
    } else {
      setState(() => _currentNavIndex = index);
    }
  }

  void _handleSendMessage() {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    setState(() {
      _messages.add(
        ChatMessage(
          text: text,
          sender: ChatSender.user,
          timestamp: DateTime.now(),
        ),
      );
      _messageController.clear();
    });

    _scrollToBottom();

    // Resposta automática da IA simulada
    Future.delayed(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      setState(() {
        _messages.add(
          ChatMessage(
            text:
                'Obrigado pelo detalhe adicional. Nossos sistemas registraram essa informação no seu chamado em andamento.',
            sender: ChatSender.ai,
            timestamp: DateTime.now(),
          ),
        );
      });
      _scrollToBottom();
    });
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

  void _handleWorked() {
    setState(() {
      _problemResolved = true;
      _messages.add(
        ChatMessage(
          text:
              'Excelente! Ficamos felizes que o problema foi solucionado com sucesso. O atendimento foi encerrado.',
          sender: ChatSender.ai,
          timestamp: DateTime.now(),
        ),
      );
    });
    _scrollToBottom();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.check_circle_rounded,
                color: Color(0xFFC3F400), size: 20),
            SizedBox(width: 8),
            Text('Problema solucionado! Atendimento finalizado.'),
          ],
        ),
        backgroundColor: AppColors.cardBackground,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8.0),
          side: const BorderSide(color: AppColors.cardBorder),
        ),
      ),
    );
  }

  void _handleOpenTicket() {
    setState(() {
      _isTicketCreated = true;
      _messages.add(
        ChatMessage(
          text:
              'Chamado #TK-8910 criado com sucesso e encaminhado com prioridade para a nossa equipe técnica! Você pode acompanhar o status pela aba Tickets.',
          sender: ChatSender.ai,
          timestamp: DateTime.now(),
        ),
      );
    });
    _scrollToBottom();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.confirmation_number_rounded,
                color: AppColors.primaryButton, size: 20),
            SizedBox(width: 8),
            Text('Chamado #TK-8910 registrado com sucesso!'),
          ],
        ),
        backgroundColor: AppColors.cardBackground,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8.0),
          side: const BorderSide(color: AppColors.cardBorder),
        ),
      ),
    );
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
                  border: Border.all(
                    color: AppColors.cardBorder,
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
                colors: [
                  Color(0xFF0066FF),
                  Color(0xFF001849),
                ],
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
      actions: [
        IconButton(
          icon: const Icon(Icons.more_vert, color: AppColors.textGray),
          onPressed: () {},
        ),
        GestureDetector(
          onTap: () => _handleNavTap(3),
          child: Container(
            margin: const EdgeInsets.only(right: 16.0),
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.primaryButton.withValues(alpha: 0.6),
                width: 1.5,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18.0),
              child: Image.network(
                'https://lh3.googleusercontent.com/aida-public/AB6AXuBLEGsQj9wuARgPJZjOHw4wyrwX9BcgOSFa-D3SC5VFGXxtileiMo_MIMTvy5vu_jjv6YG1-fjyYGJeVoSbaan3fH6U6FpxT1XP9z7F3Sll1mPKkpNzwtqPWo06rElnfEiPZxzT0RVJs9bT5XtNAG7jsMd5FMjrxAY_EU1YmH6ebpfIgAuADHuYbY64ImJr_lgtkCI6d5m4xdcBzzadrvkbnd52QsSY4eYnmg1q8asILHqJ1k__YSu53Q',
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    color: AppColors.surfaceContainer,
                    child: const Icon(
                      Icons.person_rounded,
                      size: 20,
                      color: AppColors.brandTitle,
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1.0),
        child: Container(
          color: const Color(0x1AFFFFFF),
          height: 1.0,
        ),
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
            icon: const Icon(Icons.refresh_rounded,
                color: AppColors.textGray, size: 20),
            onPressed: _initChat,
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
                  if (hasActions && !_problemResolved && !_isTicketCreated) ...[
                    const SizedBox(height: 14),

                    // Solução 1: Cabo de força
                    Container(
                      padding: const EdgeInsets.all(12.0),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.04),
                        borderRadius: BorderRadius.circular(10.0),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.06),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.power_rounded,
                            color: AppColors.primaryButton,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Verifique se o cabo de força está bem conectado na fonte e na tomada.',
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                height: 1.35,
                                color: AppColors.textLabel,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Solução 2: Descarga estática
                    Container(
                      padding: const EdgeInsets.all(12.0),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.04),
                        borderRadius: BorderRadius.circular(10.0),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.06),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.timer_rounded,
                            color: AppColors.primaryButton,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Tente segurar o botão de ligar por 15 segundos para descarregar a energia estática.',
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                height: 1.35,
                                color: AppColors.textLabel,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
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
                          onPressed: _handleWorked,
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
                              const Icon(Icons.check_circle_outline_rounded,
                                  size: 16),
                              const SizedBox(width: 6),
                              Text(
                                'Funcionou! (Encerrar)',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        );

                        final buttonNaoFuncionou = OutlinedButton(
                          onPressed: _handleOpenTicket,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.textWhite,
                            side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.15),
                            ),
                            backgroundColor: Colors.white.withValues(alpha: 0.04),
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
                              const Icon(Icons.error_outline_rounded,
                                  size: 16, color: AppColors.error),
                              const SizedBox(width: 6),
                              Text(
                                'Não funcionou (Abrir Chamado)',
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

  /// 3. Campo Inferior de Digitação
  Widget _buildChatInput() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(color: Color(0x14FFFFFF), width: 1.0),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _messageController,
              onSubmitted: (_) => _handleSendMessage(),
              style: AppTextStyles.inputText,
              decoration: InputDecoration(
                hintText: 'Sua resposta...',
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
                  borderSide:
                      const BorderSide(color: AppColors.inputBorderFocused),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          IconButton(
            onPressed: _handleSendMessage,
            style: IconButton.styleFrom(
              backgroundColor: AppColors.primaryButton,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10.0),
              ),
              padding: const EdgeInsets.all(12.0),
            ),
            icon: const Icon(Icons.send_rounded, size: 18),
          ),
        ],
      ),
    );
  }
}
