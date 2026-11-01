import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeController extends ValueNotifier<ThemeMode> {
  ThemeController._() : super(ThemeMode.dark);

  static final ThemeController instance = ThemeController._();

  static const _storageKey = 'remind_theme_mode';
  static const _darkDefaultMigrationKey = 'remind_dark_default_v2';

  Future<void> load() async {
    final preferences = await SharedPreferences.getInstance();

    final migrated = preferences.getBool(_darkDefaultMigrationKey) ?? false;
    if (!migrated) {
      await preferences.setString(_storageKey, 'dark');
      await preferences.setBool(_darkDefaultMigrationKey, true);
      value = ThemeMode.dark;
      return;
    }

    switch (preferences.getString(_storageKey)) {
      case 'light':
        value = ThemeMode.light;
        break;
      case 'system':
        value = ThemeMode.system;
        break;
      case 'dark':
      default:
        value = ThemeMode.dark;
        break;
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    value = mode;
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_storageKey, _valueForMode(mode));
  }

  String _valueForMode(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.system:
        return 'system';
      case ThemeMode.dark:
        return 'dark';
    }
  }

  String labelFor(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'Chiaro';
      case ThemeMode.system:
        return 'Sistema';
      case ThemeMode.dark:
        return 'Scuro';
    }
  }
}
