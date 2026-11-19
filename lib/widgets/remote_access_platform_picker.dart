import 'package:flutter/material.dart';

import '../core/constants/app_spacing.dart';
import '../core/constants/app_text_styles.dart';
import '../core/models/remote_access.dart';
import '../core/theme/app_palette.dart';

/// Seletor de plataforma de acesso remoto no mesmo estilo do [AppTextField].
class RemoteAccessPlatformPicker extends StatelessWidget {
  const RemoteAccessPlatformPicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  final String? value;
  final ValueChanged<String?> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final palette = context.appPalette;
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: palette.inputBackground,
        borderRadius: AppSpacing.borderRadiusControl,
        border: Border.all(color: palette.inputBorder),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String?>(
          value: value,
          isExpanded: true,
          dropdownColor: palette.surface,
          borderRadius: AppSpacing.borderRadiusCard,
          icon: Icon(Icons.expand_more_rounded, color: palette.textSecondary),
          style: AppFonts.sans(
            color: palette.textPrimary,
            fontSize: AppTypeScale.body,
          ),
          items: [
            DropdownMenuItem<String?>(
              value: null,
              child: Text(
                'Não informar',
                style: AppFonts.sans(
                  color: palette.textSecondary,
                  fontSize: AppTypeScale.body,
                ),
              ),
            ),
            for (final entry in RemoteAccess.platforms.entries)
              DropdownMenuItem<String?>(
                value: entry.key,
                child: Text(entry.value),
              ),
          ],
          onChanged: enabled ? onChanged : null,
        ),
      ),
    );
  }
}
