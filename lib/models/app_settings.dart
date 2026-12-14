import 'package:flutter/material.dart';

/// Preferências do utilizador, guardadas em users/{uid}/settings/preferences.
class AppSettings {
  final ThemeMode themeMode;

  const AppSettings({this.themeMode = ThemeMode.system});

  AppSettings copyWith({ThemeMode? themeMode}) {
    return AppSettings(themeMode: themeMode ?? this.themeMode);
  }

  /// Se o documento ainda não existir (map null), usa os valores por defeito.
  factory AppSettings.fromMap(Map<String, dynamic>? map) {
    final data = map ?? {};
    return AppSettings(
      themeMode:
          ThemeMode.values.asNameMap()[data['themeMode']] ?? ThemeMode.system,
    );
  }

  Map<String, dynamic> toMap() => {'themeMode': themeMode.name};
}
