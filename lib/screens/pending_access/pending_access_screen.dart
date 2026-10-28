import 'package:flutter/material.dart';

import '../../core/backend/backend_action.dart';
import '../../core/session/app_session_controller.dart';
import '../dashboard/dashboard_screen.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/theme/app_palette.dart';
import '../login/login_screen.dart';
import '../profile/profile_screen.dart';

/// Tela de Espera da Aprovação do Acesso (Acesso Pendente) do OnSupport.
class PendingAccessScreen extends StatefulWidget {
  const PendingAccessScreen({super.key, this.onProfileChecked});

  final ValueChanged<Map<String, dynamic>>? onProfileChecked;

  @override
  State<PendingAccessScreen> createState() => _PendingAccessScreenState();
}

class _PendingAccessScreenState extends State<PendingAccessScreen>
    with BackendAction<PendingAccessScreen> {
  bool get _isChecking => isSubmitting;

  void _handleCheckStatus() async {
    await runBackendAction((repository) async {
      final profile = await repository.currentProfile();
      if (!mounted) return;
      if (profile['estado'] == 'ativo') {
        if (widget.onProfileChecked != null) {
          widget.onProfileChecked!(profile);
          return;
        }
        final profileCompleted = profile['perfil_completo_em'] != null;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute<void>(
            builder: (_) => profileCompleted
                ? DashboardScreen(
                    userRole: switch (profile['papel']) {
                      'super_admin' => UserRole.admin,
                      'tecnico' => UserRole.technician,
                      _ => UserRole.requester,
                    },
                    userName: profile['nome_completo'] as String,
                  )
                : ProfileScreen(
                    isAdmin: profile['papel'] == 'super_admin',
                    canAccessQueue: false,
                    onboardingRequired: true,
                  ),
          ),
        );
      } else {
        showBackendMessage(
          profile['estado'] == 'pendente'
              ? 'Seu acesso ainda está pendente de aprovação pelo administrador.'
              : 'Seu acesso não está autorizado.',
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.appPalette;
    final textStyles = context.appTextStyles;
    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: 16.0,
              vertical: 24.0,
            ),
            child: Container(
              width: double.infinity,
              constraints: const BoxConstraints(maxWidth: 380),
              padding: const EdgeInsets.symmetric(
                horizontal: 24.0,
                vertical: 36.0,
              ),
              decoration: BoxDecoration(
                color: palette.cardBackground,
                borderRadius: BorderRadius.circular(16.0),
                border: Border.all(color: palette.cardBorder, width: 1.0),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x80000000),
                    blurRadius: 30,
                    offset: Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Ícone de Cadeado com Relógio dentro de container com borda tracejada
                  CustomPaint(
                    painter: DashedRRectPainter(
                      color: palette.textSecondary.withValues(alpha: 0.45),
                      strokeWidth: 1.5,
                      dashLength: 5,
                      dashSpace: 4,
                      radius: 14,
                    ),
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: palette.surfaceContainer,
                        borderRadius: BorderRadius.circular(14.0),
                      ),
                      child: Center(
                        child: Icon(
                          Icons.lock_clock_rounded,
                          size: 34,
                          color: palette.brandTitle,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),

                  // Título: Acesso Pendente
                  Text(
                    'Acesso Pendente',
                    style: textStyles.screenTitle.copyWith(fontSize: 22),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),

                  // Mensagem explicativa
                  Text(
                    'Aguarde a atribuição de acesso pelo administrador do sistema para visualizar o dashboard.',
                    style: textStyles.screenSubtitle.copyWith(
                      fontSize: 14,
                      height: 1.45,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 32),

                  // Botão: Verificar Status
                  MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      onTap: _isChecking ? null : _handleCheckStatus,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        height: 44,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: palette.primary,
                          borderRadius: BorderRadius.circular(6.0),
                          boxShadow: [
                            BoxShadow(
                              color: palette.primary.withValues(
                                alpha: 0.25,
                              ),
                              blurRadius: 12,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (_isChecking) ...[
                              const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 8),
                            ] else ...[
                              const Icon(
                                Icons.refresh_rounded,
                                size: 18,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 8),
                            ],
                            Text(
                              'Verificar Status',
                              style: textStyles.buttonPrimary.copyWith(
                                letterSpacing: 0.2,
                                fontSize: 13.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Botão de texto: Voltar para Login
                  MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      onTap: () async {
                        final session = AppSessionScope.maybeOf(context);
                        if (session != null) {
                          await session.signOut();
                          return;
                        }
                        await runBackendAction((repository) async {
                          await repository.signOut();
                          if (!context.mounted) return;
                          Navigator.pushAndRemoveUntil(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const LoginScreen(),
                            ),
                            (route) => false,
                          );
                        });
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8.0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.exit_to_app_rounded,
                              size: 18,
                              color: palette.textPrimary,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Voltar para Login',
                              style: textStyles.buttonSecondary.copyWith(
                                letterSpacing: 0.2,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),

                  // Rodapé: Indicador de SISTEMA BLOQUEADO
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xFFFF5722), // Ponto laranja/vermelho
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'SISTEMA BLOQUEADO',
                        style: textStyles.fieldLabel.copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.4,
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Painter customizado para desenhar borda tracejada em volta do container de ícone
class DashedRRectPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double dashLength;
  final double dashSpace;
  final double radius;

  const DashedRRectPainter({
    required this.color,
    this.strokeWidth = 1.0,
    this.dashLength = 4.0,
    this.dashSpace = 4.0,
    this.radius = 12.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Radius.circular(radius),
    );

    final path = Path()..addRRect(rrect);
    final metrics = path.computeMetrics();

    for (final metric in metrics) {
      double distance = 0.0;
      while (distance < metric.length) {
        final double length = (distance + dashLength < metric.length)
            ? dashLength
            : metric.length - distance;
        final extractPath = metric.extractPath(distance, distance + length);
        canvas.drawPath(extractPath, paint);
        distance += dashLength + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(covariant DashedRRectPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.dashLength != dashLength ||
        oldDelegate.dashSpace != dashSpace ||
        oldDelegate.radius != radius;
  }
}
