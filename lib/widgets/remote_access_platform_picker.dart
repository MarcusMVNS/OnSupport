import 'package:flutter/material.dart';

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
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: palette.inputBackground,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: palette.inputBorder),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String?>(
          value: value,
          isExpanded: true,
          dropdownColor: palette.cardBackground,
          style: TextStyle(color: palette.textPrimary, fontSize: 14),
          items: [
            DropdownMenuItem<String?>(
              value: null,
              child: Text(
                'Não informar',
                style: TextStyle(color: palette.textSecondary),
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
