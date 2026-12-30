import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppSettings {
  const AppSettings({
    this.themeMode = ThemeMode.dark,
    this.maintenanceAlertsEnabled = true,
  });

  final ThemeMode themeMode;
  final bool maintenanceAlertsEnabled;

  static Future<AppSettings> load() async {
    final preferences = await SharedPreferences.getInstance();
    final themeName = preferences.getString('theme_mode');
    return AppSettings(
      themeMode: ThemeMode.values.firstWhere(
        (mode) => mode.name == themeName,
        orElse: () => ThemeMode.dark,
      ),
      maintenanceAlertsEnabled:
          preferences.getBool('maintenance_alerts_enabled') ?? true,
    );
  }
}

class AppSettingsController extends StateNotifier<AppSettings> {
  AppSettingsController(super.state);

  Future<void> setThemeMode(ThemeMode themeMode) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString('theme_mode', themeMode.name);
    if (!saved) throw StateError('Could not save the theme preference.');
    state = AppSettings(
      themeMode: themeMode,
      maintenanceAlertsEnabled: state.maintenanceAlertsEnabled,
    );
  }

  Future<void> setMaintenanceAlertsEnabled(bool enabled) async {
    final preferences = await SharedPreferences.getInstance();
    final saved =
        await preferences.setBool('maintenance_alerts_enabled', enabled);
    if (!saved) throw StateError('Could not save notification preferences.');
    state = AppSettings(
      themeMode: state.themeMode,
      maintenanceAlertsEnabled: enabled,
    );
  }
}

final appSettingsProvider =
    StateNotifierProvider<AppSettingsController, AppSettings>(
  (ref) => AppSettingsController(const AppSettings()),
);
