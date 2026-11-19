import 'dart:async';

import 'package:flutter/material.dart';

import '../core/constants/app_spacing.dart';
import '../core/constants/app_text_styles.dart';
import '../core/theme/app_palette.dart';

enum AppNotificationType { success, error, info, deleted }

/// Exibe um aviso temporário no canto inferior direito da aplicação.
class AppNotification {
  AppNotification._();

  static const notificationKey = ValueKey<String>('app-notification');

  static OverlayEntry? _currentEntry;

  static void success(BuildContext context, String message) =>
      show(context, message: message, type: AppNotificationType.success);

  static void error(BuildContext context, String message) =>
      show(context, message: message, type: AppNotificationType.error);

  static void info(BuildContext context, String message) =>
      show(context, message: message, type: AppNotificationType.info);

  static void deleted(BuildContext context, String message) =>
      show(context, message: message, type: AppNotificationType.deleted);

  static void show(
    BuildContext context, {
    required String message,
    AppNotificationType type = AppNotificationType.info,
    Duration duration = const Duration(seconds: 4),
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    _removeCurrent();

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (overlayContext) => Positioned(
        left: 16,
        right: 16,
        bottom: MediaQuery.viewPaddingOf(overlayContext).bottom + 24,
        child: Align(
          alignment: Alignment.bottomRight,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: _NotificationCard(
              message: message,
              type: type,
              duration: duration,
              onClose: () {
                if (entry.mounted) entry.remove();
                if (identical(_currentEntry, entry)) {
                  _currentEntry = null;
                }
              },
            ),
          ),
        ),
      ),
    );

    _currentEntry = entry;
    overlay.insert(entry);
  }

  static void _removeCurrent() {
    final entry = _currentEntry;
    if (entry?.mounted == true) entry!.remove();
    _currentEntry = null;
  }
}

class _NotificationCard extends StatefulWidget {
  const _NotificationCard({
    required this.message,
    required this.type,
    required this.duration,
    required this.onClose,
  });

  final String message;
  final AppNotificationType type;
  final Duration duration;
  final VoidCallback onClose;

  @override
  State<_NotificationCard> createState() => _NotificationCardState();
}

class _NotificationCardState extends State<_NotificationCard> {
  late final Timer _dismissTimer;

  @override
  void initState() {
    super.initState();
    _dismissTimer = Timer(widget.duration, widget.onClose);
  }

  @override
  void dispose() {
    _dismissTimer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (title, icon, color) = switch (widget.type) {
      AppNotificationType.success => (
        'Ação concluída',
        Icons.check_circle_rounded,
        context.appPalette.success,
      ),
      AppNotificationType.error => (
        'Não foi possível concluir',
        Icons.error_rounded,
        context.appPalette.error,
      ),
      AppNotificationType.deleted => (
        'Item excluído',
        Icons.delete_rounded,
        context.appPalette.error,
      ),
      AppNotificationType.info => (
        'Informação',
        Icons.info_rounded,
        context.appPalette.link,
      ),
    };

    final palette = context.appPalette;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return TweenAnimationBuilder<double>(
      key: AppNotification.notificationKey,
      tween: Tween(begin: reduceMotion ? 1 : 0, end: 1),
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Transform.translate(
        offset: Offset(28 * (1 - value), 0),
        child: Opacity(opacity: value, child: child),
      ),
      child: Semantics(
        liveRegion: true,
        label: '$title. ${widget.message}',
        child: Material(
          color: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: AppSpacing.borderRadiusCard,
              border: Border.all(color: palette.cardBorder),
              boxShadow: [
                BoxShadow(
                  color: palette.shadow,
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(icon, color: color, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppFonts.sans(
                          color: palette.textPrimary,
                          fontSize: AppTypeScale.bodySmall,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        widget.message,
                        style: AppFonts.sans(
                          color: palette.textLabel,
                          fontSize: AppTypeScale.bodySmall,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Fechar notificação',
                  onPressed: widget.onClose,
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    Icons.close_rounded,
                    color: context.appPalette.textSecondary,
                    size: 18,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
