import 'package:flutter/material.dart';

import '../../core/constants/app_text_styles.dart';
import '../../core/legal/terms_of_use.dart';
import '../../core/theme/app_palette.dart';
import '../../widgets/app_button.dart';

/// Abre os Termos de Uso. Retorna `true` quando o usuário toca em
/// "Li e concordo", para que o cadastro marque o aceite.
Future<bool> showTermsOfUse(BuildContext context) async {
  final accepted = await Navigator.push<bool>(
    context,
    MaterialPageRoute<bool>(builder: (_) => const TermsOfUseScreen()),
  );
  return accepted ?? false;
}

class TermsOfUseScreen extends StatelessWidget {
  const TermsOfUseScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.appPalette;
    final textStyles = context.appTextStyles;
    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        foregroundColor: palette.textPrimary,
        elevation: 0,
        title: Text('Termos de Uso', style: textStyles.screenTitle),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    children: [
                      Text(
                        'Versão de ${TermsOfUse.updatedAt}',
                        style: textStyles.footerLabel,
                      ),
                      const SizedBox(height: 16),
                      for (final section in TermsOfUse.sections) ...[
                        Text(
                          section.title,
                          style: textStyles.fieldLabel.copyWith(
                            color: palette.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          section.body,
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 14,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 18),
                      ],
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: palette.cardBorder)),
                  ),
                  child: AppPrimaryButton(
                    label: 'LI E CONCORDO',
                    icon: Icons.check_rounded,
                    onPressed: () => Navigator.pop(context, true),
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
