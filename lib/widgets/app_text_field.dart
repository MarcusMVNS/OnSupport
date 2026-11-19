import 'package:flutter/material.dart';

import '../core/constants/app_text_styles.dart';
import '../core/theme/app_palette.dart';

/// Campo de texto do OnSupport.
///
/// Usa as bordas e o anel de foco do tema. Quando [label] é informado, o
/// rótulo fica acima do campo e é associado a ele para leitores de tela
/// (antes só o texto de exemplo era anunciado).
class AppTextField extends StatelessWidget {
  final String? placeholder;
  final TextEditingController? controller;
  final bool obscureText;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final ValueChanged<String>? onChanged;
  final FocusNode? focusNode;
  final bool readOnly;

  /// Rótulo visível acima do campo.
  final String? label;

  /// Ícone opcional antes do rótulo.
  final IconData? labelIcon;

  /// Dicas de preenchimento automático (e-mail, senha, código...).
  final Iterable<String>? autofillHints;

  const AppTextField({
    super.key,
    this.placeholder,
    this.controller,
    this.obscureText = false,
    this.prefixIcon,
    this.suffixIcon,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.onChanged,
    this.focusNode,
    this.readOnly = false,
    this.label,
    this.labelIcon,
    this.autofillHints,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.appPalette;
    final field = TextField(
      controller: controller,
      focusNode: focusNode,
      obscureText: obscureText,
      keyboardType: keyboardType,
      textCapitalization: textCapitalization,
      onChanged: onChanged,
      readOnly: readOnly,
      autofillHints: autofillHints,
      style: context.appTextStyles.inputText,
      decoration: InputDecoration(
        hintText: placeholder,
        prefixIcon: prefixIcon != null
            ? Padding(
                padding: const EdgeInsets.only(left: 12.0, right: 8.0),
                child: prefixIcon,
              )
            : null,
        prefixIconConstraints: const BoxConstraints(
          minWidth: 38,
          minHeight: 38,
        ),
        suffixIcon: suffixIcon != null
            ? Padding(
                padding: const EdgeInsets.only(right: 4.0),
                child: suffixIcon,
              )
            : null,
        suffixIconConstraints: const BoxConstraints(
          minWidth: 40,
          minHeight: 40,
        ),
      ),
    );

    if (label == null) return field;

    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              if (labelIcon != null) ...[
                ExcludeSemantics(
                  child: Icon(
                    labelIcon,
                    size: 16,
                    color: palette.textSecondary,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(label!, style: context.appTextStyles.fieldLabel),
              ),
            ],
          ),
          const SizedBox(height: 6),
          field,
        ],
      ),
    );
  }
}
