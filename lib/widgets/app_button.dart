import 'package:flutter/material.dart';

import '../core/theme/app_palette.dart';

/// Ação principal da tela (ex.: "Entrar"). Ocupa a largura disponível.
///
/// Baseado em [FilledButton]: herda do tema o foco de teclado, o estado
/// desabilitado e a semântica de botão.
class AppPrimaryButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final double height;

  const AppPrimaryButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.height = 44.0,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: height,
      child: FilledButton(
        onPressed: onPressed,
        child: _ButtonContent(label: label, icon: icon, iconFirst: false),
      ),
    );
  }
}

/// Ação secundária (ex.: "Criar conta"): contorno neutro.
class AppSecondaryButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final double height;

  const AppSecondaryButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.height = 44.0,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: height,
      child: OutlinedButton(
        onPressed: onPressed,
        child: _ButtonContent(label: label, icon: icon, iconFirst: false),
      ),
    );
  }
}

/// Ação de menor peso no rodapé (ex.: "Registrar empresa e admin").
class AppAdminRegisterButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final double height;

  const AppAdminRegisterButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.height = 44.0,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.appPalette;
    return SizedBox(
      width: double.infinity,
      height: height,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(foregroundColor: palette.brandTitle),
        child: _ButtonContent(label: label, icon: icon, iconFirst: true),
      ),
    );
  }
}

class _ButtonContent extends StatelessWidget {
  const _ButtonContent({
    required this.label,
    required this.icon,
    required this.iconFirst,
  });

  final String label;
  final IconData? icon;
  final bool iconFirst;

  @override
  Widget build(BuildContext context) {
    final label = Text(
      this.label,
      overflow: TextOverflow.ellipsis,
      maxLines: 1,
    );
    if (icon == null) return label;
    final text = Flexible(child: label);
    final glyph = Icon(icon, size: 18);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: iconFirst
          ? [glyph, const SizedBox(width: 8), text]
          : [text, const SizedBox(width: 8), glyph],
    );
  }
}
