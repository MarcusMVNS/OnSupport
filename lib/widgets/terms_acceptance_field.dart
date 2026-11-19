import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../core/constants/app_text_styles.dart';
import '../core/theme/app_palette.dart';
import '../screens/legal/terms_of_use_screen.dart';

/// Caixa de aceite dos Termos de Uso. O link abre o texto completo e o botão
/// "Li e concordo" da tela de termos marca o aceite automaticamente.
class TermsAcceptanceField extends StatefulWidget {
  const TermsAcceptanceField({
    super.key,
    required this.value,
    required this.onChanged,
    this.trailingText = '.',
    this.enabled = true,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final String trailingText;
  final bool enabled;

  @override
  State<TermsAcceptanceField> createState() => _TermsAcceptanceFieldState();
}

class _TermsAcceptanceFieldState extends State<TermsAcceptanceField> {
  late final TapGestureRecognizer _openTerms = TapGestureRecognizer()
    ..onTap = _showTerms;

  Future<void> _showTerms() async {
    if (!widget.enabled) return;
    final accepted = await showTermsOfUse(context);
    if (accepted && mounted) widget.onChanged(true);
  }

  @override
  void dispose() {
    _openTerms.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.appPalette;
    final textStyles = context.appTextStyles;
    return Semantics(
      checked: widget.value,
      label: 'Aceitar os Termos de Uso',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 24,
            height: 24,
            child: Checkbox(
              value: widget.value,
              activeColor: palette.primary,
              checkColor: Colors.white,
              side: BorderSide(color: palette.inputBorder, width: 1.5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4.0),
              ),
              onChanged: widget.enabled
                  ? (value) => widget.onChanged(value ?? false)
                  : null,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: GestureDetector(
              onTap: widget.enabled
                  ? () => widget.onChanged(!widget.value)
                  : null,
              child: Text.rich(
                TextSpan(
                  text: 'Li e concordo com os ',
                  style: textStyles.footerLabel.copyWith(
                    fontSize: 12.0,
                    height: 1.3,
                  ),
                  children: [
                    TextSpan(
                      text: 'Termos de Uso',
                      recognizer: _openTerms,
                      style: TextStyle(
                        color: palette.brandTitle,
                        decoration: TextDecoration.underline,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    TextSpan(text: widget.trailingText),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
