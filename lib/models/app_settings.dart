import 'package:flutter/material.dart';

import 'city.dart';

/// Preferências do utilizador, guardadas em users/{uid}/settings/preferences.
class AppSettings {
  final ThemeMode themeMode;

  /// Cidade usada no cartão do tempo e na previsão.
  final City city;

  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.city = City.lisbon,
  });

  AppSettings copyWith({ThemeMode? themeMode, City? city}) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      city: city ?? this.city,
    );
  }

  /// Se o documento ainda não existir (map null), usa os valores por defeito.
  factory AppSettings.fromMap(Map<String, dynamic>? map) {
    final data = map ?? {};
    final cityMap = data['city'];
    return AppSettings(
      themeMode:
          ThemeMode.values.asNameMap()[data['themeMode']] ?? ThemeMode.system,
      city: City.fromMap(
        cityMap is Map ? Map<String, dynamic>.from(cityMap) : null,
      ),
    );
  }

  Map<String, dynamic> toMap() => {
    'themeMode': themeMode.name,
    'city': city.toMap(),
  };
}
