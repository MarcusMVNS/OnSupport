import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/backend/backend_config.dart';
import 'core/constants/app_text_styles.dart';
import 'core/session/app_session_controller.dart';
import 'core/session/session_gate.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/app_theme_controller.dart';
import 'screens/login/login_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Future.wait([BackendConfig.load(), AppFonts.preload()]);
  if (BackendConfig.isConfigured) {
    await Supabase.initialize(
      url: BackendConfig.url,
      publishableKey: BackendConfig.publishableKey,
    );
  }
  runApp(const OnSupportApp());
}

class OnSupportApp extends StatefulWidget {
  const OnSupportApp({super.key});

  @override
  State<OnSupportApp> createState() => _OnSupportAppState();
}

class _OnSupportAppState extends State<OnSupportApp> {
  late final AppThemeController _themeController;
  AppSessionController? _sessionController;

  @override
  void initState() {
    super.initState();
    _themeController = AppThemeController();
    if (BackendConfig.isConfigured) {
      _sessionController = AppSessionController(
        client: Supabase.instance.client,
        themeController: _themeController,
      );
      unawaited(_sessionController!.initialize());
    }
  }

  @override
  void dispose() {
    _sessionController?.dispose();
    _themeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _themeController,
      builder: (context, _) => MaterialApp(
        title: 'OnSupport',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: _themeController.themeMode,
        home: _sessionController == null
            ? const LoginScreen()
            : SessionGate(controller: _sessionController!),
      ),
    );
  }
}
