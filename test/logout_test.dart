import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onsupport/core/backend/backend_config.dart';
import 'package:onsupport/core/backend/onsupport_repository.dart';
import 'package:onsupport/core/session/app_session_controller.dart';
import 'package:onsupport/core/session/session_gate.dart';
import 'package:onsupport/core/theme/app_theme.dart';
import 'package:onsupport/core/theme/app_theme_controller.dart';
import 'package:onsupport/screens/login/login_screen.dart';
import 'package:onsupport/screens/profile/profile_screen.dart';
import 'package:onsupport/widgets/app_bottom_nav_bar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Repositório que encerra a sessão sem rede, como o Supabase faz localmente.
class _OfflineRepository extends OnSupportRepository {
  _OfflineRepository(super.client);

  @override
  Future<void> signOut() async {}
}

class _MemoryAsyncStorage extends GotrueAsyncStorage {
  _MemoryAsyncStorage();
  final _items = <String, String>{};

  @override
  Future<String?> getItem({required String key}) async => _items[key];

  @override
  Future<void> removeItem({required String key}) async => _items.remove(key);

  @override
  Future<void> setItem({required String key, required String value}) async =>
      _items[key] = value;
}

void main() {
  setUpAll(() async {
    BackendConfig.url = 'https://example.supabase.co';
    BackendConfig.publishableKey = 'public-anon-key-for-tests';
    await Supabase.initialize(
      url: BackendConfig.url,
      publishableKey: BackendConfig.publishableKey,
      authOptions: FlutterAuthClientOptions(
        autoRefreshToken: false,
        localStorage: EmptyLocalStorage(),
        pkceAsyncStorage: _MemoryAsyncStorage(),
      ),
    );
  });

  for (final width in [390.0, 1280.0]) {
    for (final preference in ['claro', 'escuro']) {
      for (final systemDark in [false, true]) {
        testWidgets(
          'Sair pelo Perfil sem erro (${width.toInt()}px, $preference, '
          'sistema ${systemDark ? 'escuro' : 'claro'})',
          (tester) => _logoutFromProfile(tester, width, preference, systemDark),
        );
      }
    }
  }
}

Future<void> _logoutFromProfile(
  WidgetTester tester,
  double width,
  String preference,
  bool systemDark,
) async {
  tester.platformDispatcher.platformBrightnessTestValue = systemDark
      ? Brightness.dark
      : Brightness.light;
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final themeController = AppThemeController();
  final session = AppSessionController(
    client: Supabase.instance.client,
    themeController: themeController,
    repository: _OfflineRepository(Supabase.instance.client),
  );
  addTearDown(session.dispose);
  addTearDown(themeController.dispose);

  session.acceptProfile({
    'id': 'user-1',
    'estado': 'ativo',
    'papel': 'super_admin',
    'nome_completo': 'Admin de Teste',
    'email': 'admin@example.com',
    'departamento': 'TI',
    'telefone': '(11) 99999-9999',
    'perfil_completo_em': '2026-09-28T12:00:00Z',
    'tema_preferido': preference,
    'empresas': {
      'nome': 'Empresa',
      'empresa_completa_em': '2026-09-28T12:30:00Z',
      'logo_caminho': null,
    },
  });

  // Mesma raiz do app: o tema acompanha o controlador da sessão.
  await tester.pumpWidget(
    AnimatedBuilder(
      animation: themeController,
      builder: (context, _) => MaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: themeController.themeMode,
        home: SessionGate(controller: session),
      ),
    ),
  );
  await tester.pump();

  AppBottomNavBar.openTab(
    tester.element(find.byType(Scaffold).first),
    const ProfileScreen(isAdmin: true, canAccessQueue: true),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  expect(tester.takeException(), isNull);

  final logout = find.text('Sair da conta');
  await tester.ensureVisible(logout);
  await tester.pump();
  await tester.tap(logout);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(find.widgetWithText(FilledButton, 'Sair'));

  final errors = <Object>[];
  for (var i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 16));
    final error = tester.takeException();
    if (error != null) errors.add(error);
  }
  expect(errors, isEmpty);
  expect(find.byType(LoginScreen), findsOneWidget);
}
