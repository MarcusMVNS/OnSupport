import 'dart:convert';

import 'package:flutter/services.dart';

class BackendConfig {
  static String url = const String.fromEnvironment('SUPABASE_URL');
  static String publishableKey = const String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  static bool get isConfigured => url.isNotEmpty && publishableKey.isNotEmpty;

  static Future<void> load() async {
    if (isConfigured) return;
    try {
      final contents = await rootBundle.loadString('config/supabase.json');
      final config = jsonDecode(contents) as Map<String, dynamic>;
      url = config['SUPABASE_URL'] as String? ?? '';
      publishableKey = config['SUPABASE_PUBLISHABLE_KEY'] as String? ?? '';
    } on Object {
      url = '';
      publishableKey = '';
    }
  }
}
