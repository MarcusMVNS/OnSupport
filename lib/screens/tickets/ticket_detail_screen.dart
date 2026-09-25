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

/// Item de evento na Linha do Tempo (Timeline) do Chamado
class TimelineEvent {
  final String author;
  final String time;
  final String content;
  final IconData icon;
  final Color iconColor;
  final Color? containerBg;
  final Color? containerBorder;
  final bool isItalic;
  final bool isTechnician;

  TimelineEvent({
    required this.author,
    required this.time,
    required this.content,
    required this.icon,
    this.iconColor = AppColors.brandTitle,
    this.containerBg,
    this.containerBorder,
    this.isItalic = false,
    this.isTechnician = false,
  });
}

/// Tela de Detalhes e Registro do Chamado (TicketDetailScreen)
class TicketDetailScreen extends StatefulWidget {
  final String ticketId;
  final String ticketTitle;
  final String ticketDescription;
  final String ticketCategory;
  final String userName;
  final String department;
  final String slaTime;
  final bool isCritical;
  final bool isAdmin;
  final bool canAccessQueue;
  final bool openedFromQueue;

  const TicketDetailScreen({
    super.key,
    this.ticketId = '#TK-8892',
    this.ticketTitle = 'Meu computador não liga',
    this.ticketDescription = 'O computador parou de funcionar subitamente. Já verifiquei os cabos de energia e tentei trocar de tomada, mas não liga.',
    this.ticketCategory = 'hardware',
    this.userName = 'Carlos Mendes',
    this.department = 'Engenharia',
    this.slaTime = '05m',
    this.isCritical = true,
    this.isAdmin = false,
    this.canAccessQueue = false,
    this.openedFromQueue = false,
  });

  @override
  State<TicketDetailScreen> createState() => _TicketDetailScreenState();
}

class _TicketDetailScreenState extends State<TicketDetailScreen>
    with BackendAction<TicketDetailScreen> {
  int get _currentNavIndex => widget.openedFromQueue ? 2 : 1;

  late List<TimelineEvent> _timelineEvents;
  List<String> _assignedTechnicians = [];
  bool _loadingAssignments = false;

  @override
  void initState() {
    super.initState();
    _timelineEvents = [
      TimelineEvent(
        author: widget.userName,
        time: '08:02 AM',
        content: widget.ticketTitle,
        icon: Icons.person_rounded,
        iconColor: AppColors.textGray,
        containerBg: AppColors.surfaceContainerHigh.withValues(alpha: 0.5),
        containerBorder: Colors.white.withValues(alpha: 0.05),
      ),
      TimelineEvent(
        author: 'IA OnSupport',
        time: '08:03 AM',
        content: 'Sugeri verificar cabos e descarregar estática. O usuário informou que não funcionou.',
        icon: Icons.smart_toy_rounded,
        iconColor: AppColors.brandTitle,
        containerBg: AppColors.primaryButton.withValues(alpha: 0.12),
        containerBorder: AppColors.brandTitle.withValues(alpha: 0.25),
      ),
      TimelineEvent(
        author: 'Sistema Automático',
        time: '08:04 AM',
        content: 'Chamado escalado para suporte técnico após tentativa de solução via IA.',
        icon: Icons.settings_rounded,
        iconColor: AppColors.textGray,
        isItalic: true,
      ),
      TimelineEvent(
        author: 'Técnico Responsável',
        time: 'Agora',
        content: 'Aguardando sua ação...',
        icon: Icons.support_agent_rounded,
        iconColor: AppColors.brandTitle,
        isItalic: true,
        isTechnician: true,
      ),
    ];
    if (BackendConfig.isConfigured) {
      _loadAssignedTechnicians();
    }
  }

  Future<void> _loadAssignedTechnicians() async {
    setState(() => _loadingAssignments = true);
    try {
      final rows = await OnSupportRepository(Supabase.instance.client)
          .listAssignedTechnicians(widget.ticketId);
      if (!mounted) return;
      setState(() {
        _assignedTechnicians = rows
            .map((row) => row['nome_completo'] as String)
            .toList(growable: false);
      });
    } catch (_) {
      // O restante do chamado continua disponível se os responsáveis falharem.
    } finally {
      if (mounted) setState(() => _loadingAssignments = false);
    }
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

  Future<void> _showResponseDialog() async {
    final responseController = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppColors.cardBackground,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.0),
          side: const BorderSide(color: AppColors.cardBorder),
        ),
        child: Container(
          width: 480,
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.reply_rounded,
                        color: AppColors.brandTitle,
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Responder Chamado',
                        style: GoogleFonts.sora(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textWhite,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      color: AppColors.textGray,
                      size: 20,
                    ),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: responseController,
                maxLines: 4,
                style: AppTextStyles.inputText,
                decoration: InputDecoration(
                  hintText:
                      'Digite a resposta ou atualização para este chamado...',
                  hintStyle: AppTextStyles.inputPlaceholder,
                  filled: true,
                  fillColor: AppColors.inputBackground,
                  contentPadding: const EdgeInsets.all(14.0),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8.0),
                    borderSide: const BorderSide(color: AppColors.inputBorder),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8.0),
                    borderSide: const BorderSide(
                      color: AppColors.inputBorderFocused,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: isSubmitting
                    ? null
                    : () async {
                        final text = responseController.text.trim();
                        if (text.isEmpty) return;

                        await runBackendAction((repository) async {
                          await repository.sendMessage(widget.ticketId, text);
                          if (!mounted) return;
                          setState(() {
                            _timelineEvents.insert(
                              _timelineEvents.length - 1,
                              TimelineEvent(
                                author: 'Você (Suporte)',
                                time: 'Agora',
                                content: text,
                                icon: Icons.support_agent_rounded,
                                iconColor: AppColors.brandTitle,
                                containerBg: AppColors.primaryButton.withValues(
                                  alpha: 0.15,
                                ),
                                containerBorder: AppColors.brandTitle
                                    .withValues(alpha: 0.3),
                              ),
                            );
                          });
                          if (ctx.mounted) Navigator.pop(ctx);
                          await _loadAssignedTechnicians();
                          if (mounted) {
                            AppNotification.success(
                              context,
                              'Resposta registrada no chamado.',
                            );
                          }
                        });
                      },
                icon: const Icon(Icons.send_rounded, size: 16),
                label: Text(
                  'Enviar Resposta',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryButton,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14.0),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8.0),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    responseController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 992;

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
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: isDesktop
                ? AppSpacing.marginDesktop
                : AppSpacing.marginMobile,
            vertical: 20.0,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1200),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Botão Voltar para Lista
                  _buildBackButton(),
                  const SizedBox(height: 16),

                  // Layout Principal: 2 Colunas no Desktop ou 1 Coluna no Mobile
                  if (isDesktop)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Coluna Esquerda: Dados do Chamado, Bento SLA & Descrição
                        Expanded(
                          flex: 11,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildTicketHeader(),
                              const SizedBox(height: 20),
                              _buildBentoGrid(),
                              const SizedBox(height: 20),
                              _buildDescriptionCard(),
                            ],
                          ),
                        ),
                        const SizedBox(width: 24),

                        // Coluna Direita: Timeline de Histórico & Ações
                        Expanded(flex: 9, child: _buildTimelineCard()),
                      ],
                    )
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildTicketHeader(),
                        const SizedBox(height: 20),
                        _buildBentoGrid(),
                        const SizedBox(height: 20),
                        _buildDescriptionCard(),
                        const SizedBox(height: 24),
                        _buildTimelineCard(),
                      ],
                    ),

                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// TopAppBar com logotipo e avatar técnico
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

  /// Botão de Voltar para Lista
  Widget _buildBackButton() {
    return InkWell(
      onTap: () => Navigator.pop(context),
      borderRadius: BorderRadius.circular(6.0),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4.0, horizontal: 2.0),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.arrow_back_rounded,
              size: 18,
              color: AppColors.textGray,
            ),
            const SizedBox(width: 8),
            Text(
              'Voltar para Lista',
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textGray,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Cabeçalho do Chamado (Tags, Título e Solicitante)
  Widget _buildTicketHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Tags: ID + Badge Crítico
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 10.0,
                vertical: 4.0,
              ),
              decoration: BoxDecoration(
                color: AppColors.primaryButton.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(4.0),
                border: Border.all(
                  color: AppColors.brandTitle.withValues(alpha: 0.3),
                  width: 1.0,
                ),
              ),
              child: Text(
                widget.ticketId,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.brandTitle,
                ),
              ),
            ),
            const SizedBox(width: 10),
            if (widget.isCritical)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10.0,
                  vertical: 4.0,
                ),
                decoration: BoxDecoration(
                  color: const Color(0x26FFB4AB),
                  borderRadius: BorderRadius.circular(20.0),
                  border: Border.all(
                    color: const Color(0x4DFFB4AB),
                    width: 1.0,
                  ),
                  boxShadow: const [
                    BoxShadow(color: Color(0x33FFB4AB), blurRadius: 8),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0xFFFFB4AB),
                        boxShadow: [
                          BoxShadow(color: Color(0xFFFFB4AB), blurRadius: 6),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'CRÍTICO',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFFFFB4AB),
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),

        // Título do Chamado
        Text(
          widget.ticketTitle,
          style: GoogleFonts.sora(
            fontSize: 26,
            fontWeight: FontWeight.w700,
            color: AppColors.textWhite,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 10),

        // Solicitante & Departamento
        Row(
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.surfaceContainerHigh,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(13.0),
                child: Image.network(
                  'https://lh3.googleusercontent.com/aida-public/AB6AXuD7C7I6peFtbulsAB5bfIkZAtoEaWIKPWRP7htnhNlbl9pGd1BHC1bCfjm-nY-aqX7uYngOIrH3wR1AL-iOkDZHbpjykWirWK4yqIUXkcJbpdXV68e_Qh0-nVCpgZTpt4FM0elyhPAiTUsqVZtg9o2nAw2NPbdUJ6xrxiX932h7e6VYUaj_3sA-_kv2yTepNSjIgNb1XbfFjgNYqfLXImMoj28OSeGknBSRcFmA0zuUquTfwE6VFE96AQ',
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => const Icon(
                    Icons.person_rounded,
                    size: 16,
                    color: AppColors.textGray,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${widget.userName} • ${widget.department}',
              style: GoogleFonts.inter(fontSize: 13, color: AppColors.textGray),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildMetadataBadge(
              Icons.category_outlined,
              SupportAreas.label(widget.ticketCategory),
              AppColors.brandTitle,
            ),
            if (_loadingAssignments)
              _buildMetadataBadge(
                Icons.hourglass_top_rounded,
                'Carregando responsáveis',
                AppColors.textGray,
              )
            else if (_assignedTechnicians.isEmpty)
              _buildMetadataBadge(
                Icons.group_outlined,
                'Sem técnico atribuído',
                AppColors.textGray,
              )
            else
              ..._assignedTechnicians.map(
                (name) => _buildMetadataBadge(
                  Icons.engineering_outlined,
                  name,
                  const Color(0xFF74D7FF),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildMetadataBadge(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  /// Grid Bento de Indicadores (SLA + Ambiente)
  Widget _buildBentoGrid() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 460;

        final slaCard = Container(
          padding: const EdgeInsets.all(18.0),
          decoration: BoxDecoration(
            color: AppColors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(14.0),
            border: Border.all(color: AppColors.cardBorder, width: 1.0),
            gradient: LinearGradient(
              colors: [const Color(0x1AFFB4AB), Colors.transparent],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'SLA RESOLUÇÃO',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textGray,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const Icon(
                    Icons.timer_rounded,
                    size: 18,
                    color: Color(0xFFFFB4AB),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    widget.slaTime,
                    style: GoogleFonts.sora(
                      fontSize: 34,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFFFFB4AB),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'restante',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      color: const Color(0xB3FFB4AB),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Barra de Progresso do SLA
              Container(
                height: 4,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(2.0),
                ),
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: 0.92,
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFB4AB),
                      borderRadius: BorderRadius.circular(2.0),
                      boxShadow: const [
                        BoxShadow(color: Color(0xFFFFB4AB), blurRadius: 8),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );

        final ambienteCard = Container(
          padding: const EdgeInsets.all(18.0),
          decoration: BoxDecoration(
            color: AppColors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(14.0),
            border: Border.all(color: AppColors.cardBorder, width: 1.0),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'AMBIENTE',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textGray,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const Icon(
                    Icons.computer_rounded,
                    size: 18,
                    color: AppColors.brandTitle,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Sistema',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      color: AppColors.textGray,
                    ),
                  ),
                  Text(
                    'Dell Latitude 5420',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textWhite,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Divider(color: Color(0x0FFFFFFF), height: 1),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'IP Origem',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      color: AppColors.textGray,
                    ),
                  ),
                  Text(
                    'Hardware / Estação',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textWhite,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );

        if (isNarrow) {
          return Column(
            children: [slaCard, const SizedBox(height: 14), ambienteCard],
          );
        }

        return Row(
          children: [
            Expanded(child: slaCard),
            const SizedBox(width: 16),
            Expanded(child: ambienteCard),
          ],
        );
      },
    );
  }

  /// Card de Descrição Original do Chamado
  Widget _buildDescriptionCard() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14.0),
        border: Border.all(color: AppColors.cardBorder, width: 1.0),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A0066FF),
            blurRadius: 16,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14.0),
        child: Stack(
          children: [
            // Linha lateral azul
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 3.5,
              child: Container(color: AppColors.primaryButton),
            ),
            Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.description_rounded,
                        size: 20,
                        color: AppColors.brandTitle,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Descrição Original',
                        style: GoogleFonts.sora(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.brandTitle,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    widget.ticketDescription,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      height: 1.5,
                      color: AppColors.textWhite.withValues(alpha: 0.9),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Card da Linha do Tempo (Histórico & Interações)
  Widget _buildTimelineCard() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(color: AppColors.cardBorder, width: 1.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header da Timeline
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 18.0,
              vertical: 14.0,
            ),
            decoration: const BoxDecoration(
              color: AppColors.surfaceContainer,
              borderRadius: BorderRadius.vertical(top: Radius.circular(16.0)),
              border: Border(
                bottom: BorderSide(color: Color(0x14FFFFFF), width: 1.0),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.history_rounded,
                      size: 20,
                      color: AppColors.brandTitle,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Histórico & Interações',
                      style: GoogleFonts.sora(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textWhite,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8.0,
                    vertical: 3.0,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primaryButton.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(4.0),
                  ),
                  child: Text(
                    '${_timelineEvents.length} Eventos',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.brandTitle,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Lista de Eventos da Timeline
          Padding(
            padding: const EdgeInsets.all(20.0),
            child: ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _timelineEvents.length,
              itemBuilder: (context, index) {
                final event = _timelineEvents[index];
                final isLast = index == _timelineEvents.length - 1;

                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Ícone e Linha Vertical
                      Column(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: event.isTechnician
                                  ? AppColors.primaryButton.withValues(
                                      alpha: 0.2,
                                    )
                                  : AppColors.surfaceContainerHigh,
                              border: Border.all(
                                color: event.isTechnician
                                    ? AppColors.primaryButton
                                    : Colors.white.withValues(alpha: 0.1),
                                width: event.isTechnician ? 1.5 : 1.0,
                              ),
                            ),
                            child: Center(
                              child: Icon(
                                event.icon,
                                size: 18,
                                color: event.iconColor,
                              ),
                            ),
                          ),
                          if (!isLast)
                            Expanded(
                              child: Container(
                                width: 2,
                                margin: const EdgeInsets.symmetric(
                                  vertical: 4.0,
                                ),
                                decoration: const BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      Color(0x800066FF),
                                      Color(0x1AFFFFFF),
                                    ],
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(width: 14),

                      // Conteúdo do Evento
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(bottom: isLast ? 0 : 20.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    event.author,
                                    style: GoogleFonts.inter(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: event.author == 'IA OnSupport'
                                          ? AppColors.brandTitle
                                          : AppColors.textWhite,
                                    ),
                                  ),
                                  Text(
                                    event.time,
                                    style: GoogleFonts.inter(
                                      fontSize: 11,
                                      color: AppColors.textGray,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              if (event.containerBg != null)
                                Container(
                                  padding: const EdgeInsets.all(12.0),
                                  decoration: BoxDecoration(
                                    color: event.containerBg,
                                    borderRadius: BorderRadius.circular(8.0),
                                    border: Border.all(
                                      color:
                                          event.containerBorder ??
                                          Colors.white.withValues(alpha: 0.05),
                                    ),
                                  ),
                                  child: Text(
                                    event.content,
                                    style: GoogleFonts.inter(
                                      fontSize: 13,
                                      height: 1.4,
                                      color: AppColors.textWhite.withValues(
                                        alpha: 0.9,
                                      ),
                                      fontStyle: event.isItalic
                                          ? FontStyle.italic
                                          : FontStyle.normal,
                                    ),
                                  ),
                                )
                              else
                                Text(
                                  event.content,
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    height: 1.4,
                                    color: AppColors.textGray,
                                    fontStyle: event.isItalic
                                        ? FontStyle.italic
                                        : FontStyle.normal,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),

          // Botão Inferior Responder
          Container(
            padding: const EdgeInsets.all(16.0),
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(color: Color(0x14FFFFFF), width: 1.0),
              ),
            ),
            child: ElevatedButton.icon(
              onPressed: _showResponseDialog,
              icon: const Icon(Icons.send_rounded, size: 16),
              label: Text(
                'Responder',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryButton,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14.0),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8.0),
                ),
                elevation: 4,
                shadowColor: const Color(0x660066FF),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
