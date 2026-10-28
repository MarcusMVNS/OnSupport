import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onsupport/core/backend/company_registration.dart';
import 'package:onsupport/core/session/app_session_controller.dart';
import 'package:onsupport/core/session/session_gate.dart';
import 'package:onsupport/core/theme/app_theme_controller.dart';
import 'package:onsupport/screens/company/company_settings_screen.dart';
import 'package:onsupport/screens/dashboard/dashboard_screen.dart';
import 'package:onsupport/screens/profile/profile_validation.dart';
import 'package:onsupport/widgets/app_bottom_nav_bar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('AppThemePreference', () {
    test('converte os três valores persistidos', () {
      expect(
        AppThemePreference.fromDatabase('claro'),
        AppThemePreference.light,
      );
      expect(
        AppThemePreference.fromDatabase('escuro'),
        AppThemePreference.dark,
      );
      expect(
        AppThemePreference.fromDatabase('sistema'),
        AppThemePreference.system,
      );
    });

    test('expõe o ThemeMode correspondente', () {
      expect(AppThemePreference.light.themeMode, ThemeMode.light);
      expect(AppThemePreference.dark.themeMode, ThemeMode.dark);
      expect(AppThemePreference.system.themeMode, ThemeMode.system);
    });
  });

  group('AppSessionController', () {
    late AppThemeController themeController;
    late AppSessionController sessionController;

    setUp(() {
      themeController = AppThemeController();
      sessionController = AppSessionController(
        client: SupabaseClient(
          'https://example.supabase.co',
          'public-anon-key-for-tests',
        ),
        themeController: themeController,
      );
    });

    tearDown(() {
      sessionController.dispose();
      themeController.dispose();
    });

    test('mantém usuário pendente na espera antes do onboarding', () {
      sessionController.acceptProfile({
        'id': 'user-1',
        'estado': 'pendente',
        'papel': 'tecnico',
        'perfil_completo_em': null,
        'tema_preferido': 'claro',
      });

      expect(
        sessionController.phase,
        AppSessionPhase.pendingApproval,
      );
      expect(themeController.preference, AppThemePreference.light);
    });

    test('bloqueia usuário ativo com perfil incompleto', () {
      sessionController.acceptProfile({
        'id': 'user-1',
        'estado': 'ativo',
        'papel': 'requerente',
        'perfil_completo_em': null,
        'tema_preferido': 'sistema',
      });

      expect(sessionController.phase, AppSessionPhase.profileRequired);
    });

    test('libera usuário ativo somente após a conclusão', () {
      sessionController.acceptProfile({
        'id': 'user-1',
        'estado': 'ativo',
        'papel': 'super_admin',
        'nome_completo': 'Pessoa de Teste',
        'perfil_completo_em': '2026-09-28T12:00:00Z',
        'tema_preferido': 'escuro',
        'empresas': {
          'nome': 'Empresa de Teste',
          'empresa_completa_em': '2026-09-28T12:30:00Z',
          'logo_caminho': null,
        },
      });

      expect(sessionController.phase, AppSessionPhase.ready);
      expect(sessionController.isAdmin, isTrue);
      expect(themeController.preference, AppThemePreference.dark);
    });

    test('bloqueia super-admin enquanto a empresa está incompleta', () {
      sessionController.acceptProfile({
        'id': 'user-1',
        'estado': 'ativo',
        'papel': 'super_admin',
        'perfil_completo_em': '2026-09-28T12:00:00Z',
        'empresas': {
          'nome': 'Empresa incompleta',
          'empresa_completa_em': null,
          'logo_caminho': null,
        },
      });

      expect(sessionController.phase, AppSessionPhase.companyRequired);
    });

    test('cadastro incompleto do perfil precede o cadastro da empresa', () {
      sessionController.acceptProfile({
        'id': 'user-1',
        'estado': 'ativo',
        'papel': 'super_admin',
        'perfil_completo_em': null,
        'empresas': {
          'nome': 'Empresa incompleta',
          'empresa_completa_em': null,
          'logo_caminho': null,
        },
      });

      expect(sessionController.phase, AppSessionPhase.profileRequired);
    });

    test('empresa incompleta não bloqueia técnico ou requerente', () {
      for (final role in ['tecnico', 'requerente']) {
        sessionController.acceptProfile({
          'id': 'user-1',
          'estado': 'ativo',
          'papel': role,
          'perfil_completo_em': '2026-09-28T12:00:00Z',
          'empresas': {
            'nome': 'Empresa incompleta',
            'empresa_completa_em': null,
            'logo_caminho': null,
          },
        });

        expect(sessionController.phase, AppSessionPhase.ready);
      }
    });

    testWidgets('isola o onboarding da empresa e troca a árvore ao concluir', (
      tester,
    ) async {
      sessionController.acceptProfile({
        'id': 'user-1',
        'estado': 'ativo',
        'papel': 'super_admin',
        'nome_completo': 'Admin de Teste',
        'perfil_completo_em': '2026-09-28T12:00:00Z',
        'empresas': {
          'nome': 'Empresa incompleta',
          'empresa_completa_em': null,
          'logo_caminho': null,
        },
      });

      await tester.pumpWidget(
        MaterialApp(home: SessionGate(controller: sessionController)),
      );
      await tester.pump();

      expect(find.byType(CompanySettingsScreen), findsOneWidget);
      expect(find.byType(DashboardScreen), findsNothing);
      expect(find.byType(AppBottomNavBar), findsNothing);
      final onboardingNavigator = Navigator.of(
        tester.element(find.byType(CompanySettingsScreen)),
      );
      expect(await onboardingNavigator.maybePop(), isTrue);
      await tester.pump();
      expect(find.byType(CompanySettingsScreen), findsOneWidget);

      sessionController.acceptProfile({
        'id': 'user-1',
        'estado': 'ativo',
        'papel': 'super_admin',
        'nome_completo': 'Admin de Teste',
        'perfil_completo_em': '2026-09-28T12:00:00Z',
        'empresas': {
          'nome': 'Empresa completa',
          'empresa_completa_em': '2026-09-28T12:30:00Z',
          'logo_caminho': null,
        },
      });
      await tester.pump();

      expect(find.byType(CompanySettingsScreen), findsNothing);
      expect(find.byType(DashboardScreen), findsOneWidget);
    });

    test('não libera perfil bloqueado mesmo que esteja completo', () {
      sessionController.acceptProfile({
        'id': 'user-1',
        'estado': 'bloqueado',
        'papel': 'requerente',
        'perfil_completo_em': '2026-09-28T12:00:00Z',
      });

      expect(sessionController.phase, AppSessionPhase.accessDenied);
    });
  });

  group('ProfileValidation', () {
    test('identifica todos os campos obrigatórios ausentes', () {
      expect(ProfileValidation.fullName(''), isNotNull);
      expect(ProfileValidation.department(null), isNotNull);
      expect(ProfileValidation.phone(''), isNotNull);
    });

    test('aceita dados profissionais e telefone formatado válidos', () {
      expect(ProfileValidation.fullName('Marina Costa'), isNull);
      expect(ProfileValidation.department('Tecnologia da Informação'), isNull);
      expect(ProfileValidation.phone('+55 (11) 98765-4321'), isNull);
      expect(ProfileValidation.extension('204'), isNull);
    });

    test('recusa telefone, ramal e texto fora dos limites', () {
      expect(ProfileValidation.phone('123'), contains('10 a 15'));
      expect(ProfileValidation.phone('11 9999A-9999'), contains('apenas'));
      expect(ProfileValidation.extension('20A'), contains('1 a 10'));
      expect(ProfileValidation.department('A'), contains('pelo menos'));
    });

    test('valida assinatura e tamanho do avatar', () {
      final png = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk'
        '+A8AAQUBAScY42YAAAAASUVORK5CYII=',
      );
      expect(ProfileValidation.validateAvatar(png), isNull);
      expect(
        ProfileValidation.detectAvatarContentType(png),
        'image/png',
      );
      expect(
        ProfileValidation.validateAvatar(Uint8List.fromList([1, 2, 3])),
        contains('JPEG, PNG ou WebP'),
      );
      expect(
        ProfileValidation.validateAvatar(
          Uint8List(ProfileValidation.maxAvatarBytes + 1),
        ),
        contains('2 MB'),
      );
    });
  });

  group('Código de empresa', () {
    test('gera um código válido antes do cadastro', () {
      final code = generateCompanyCode(random: Random(42));

      expect(isValidCompanyCode(code), isTrue);
      expect(code, hasLength(16));
    });
  });
}
