import 'package:flutter/material.dart';

enum AppThemePreference {
  light('claro', ThemeMode.light),
  dark('escuro', ThemeMode.dark),
  system('sistema', ThemeMode.system);

  const AppThemePreference(this.databaseValue, this.themeMode);

  final String databaseValue;
  final ThemeMode themeMode;

  static AppThemePreference fromDatabase(String? value) {
    return switch (value?.trim().toLowerCase()) {
      'claro' => AppThemePreference.light,
      'escuro' => AppThemePreference.dark,
      _ => AppThemePreference.system,
    };
  }
}

/// Owns the application-wide theme preference without requiring a state
/// management dependency.
class AppThemeController extends ChangeNotifier {
  AppThemeController({
    AppThemePreference initialPreference = AppThemePreference.system,
  }) : _preference = initialPreference;

  AppThemePreference _preference;

  AppThemePreference get preference => _preference;

  ThemeMode get themeMode => _preference.themeMode;

  void setPreference(AppThemePreference preference) {
    if (_preference == preference) return;
    _preference = preference;
    notifyListeners();
  }

  void setFromDatabase(String? value) {
    setPreference(AppThemePreference.fromDatabase(value));
  }

  void reset() => setPreference(AppThemePreference.system);
}
