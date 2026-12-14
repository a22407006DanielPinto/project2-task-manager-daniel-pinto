import 'package:flutter/material.dart';

import '../models/app_settings.dart';
import '../services/firestore_service.dart';

/// Preferências do utilizador (por agora, o tema claro/escuro).
/// Ficam guardadas no Firestore em users/{uid}/settings/preferences,
/// por isso acompanham a conta em qualquer dispositivo.
class SettingsProvider extends ChangeNotifier {
  /// uid do utilizador (null quando não há sessão).
  final String? userId;

  late final FirestoreService? _service = userId == null
      ? null
      : FirestoreService(userId!);

  AppSettings _settings = const AppSettings();
  bool _disposed = false;

  SettingsProvider(this.userId) {
    _load();
  }

  ThemeMode get themeMode => _settings.themeMode;

  Future<void> _load() async {
    final service = _service;
    if (service == null) return;

    try {
      final loaded = await service.getSettings();
      // O provider pode ter sido substituído entretanto (mudança de conta)
      if (_disposed) return;
      _settings = loaded;
      notifyListeners();
    } catch (_) {
      // Sem internet e sem cache: fica com os valores por defeito
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (mode == _settings.themeMode) return;

    // Aplica logo na app e depois grava na conta
    _settings = _settings.copyWith(themeMode: mode);
    notifyListeners();

    try {
      await _service?.saveSettings(_settings);
    } catch (_) {
      // Sem internet: já está aplicado e o Firestore sincroniza depois
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
