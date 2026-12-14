import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_settings.dart';
import '../models/city.dart';
import '../services/biometric_service.dart';
import '../services/firestore_service.dart';

/// Preferências do utilizador:
/// - tema e cidade do tempo (guardados na conta, no Firestore);
/// - bloqueio com Face ID (guardado só neste telemóvel, porque a
///   biometria é do aparelho e não da conta).
/// É criado de novo sempre que o utilizador muda (ver main.dart).
class SettingsProvider extends ChangeNotifier {
  /// uid do utilizador (null quando não há sessão).
  final String? userId;

  late final FirestoreService? _service = userId == null
      ? null
      : FirestoreService(userId!);

  final BiometricService _biometric = BiometricService();

  AppSettings _settings = const AppSettings();
  bool _biometricLock = false;

  /// true depois de ler a preferência do Face ID (o ecrã de bloqueio
  /// espera por isto para não mostrar as tarefas antes do tempo).
  bool _isLoaded = false;

  /// Evita notificar depois de o provider ter sido descartado.
  bool _disposed = false;

  SettingsProvider(this.userId) {
    _loadSettings();
    _loadBiometricLock();
  }

  ThemeMode get themeMode => _settings.themeMode;
  City get city => _settings.city;
  bool get biometricLock => _biometricLock;
  bool get isLoaded => _isLoaded;

  /// Chave por utilizador: cada conta tem a sua escolha neste telemóvel.
  String get _biometricKey => 'biometric_lock_$userId';

  // ---------------------------------------------------------------------------
  // Tema e cidade (Firestore)
  // ---------------------------------------------------------------------------

  Future<void> _loadSettings() async {
    final service = _service;
    if (service == null) return;
    try {
      _settings = await service.getSettings();
      _notify();
    } catch (_) {
      // Sem internet: ficam os valores por defeito
    }
  }

  /// Aplica o tema logo e depois guarda-o na conta.
  Future<void> setThemeMode(ThemeMode mode) async {
    if (mode == _settings.themeMode) return;
    _settings = _settings.copyWith(themeMode: mode);
    _notify();
    await _saveSettings();
  }

  /// Muda a cidade do tempo e guarda-a na conta.
  Future<void> setCity(City city) async {
    if (city == _settings.city) return;
    _settings = _settings.copyWith(city: city);
    _notify();
    await _saveSettings();
  }

  Future<void> _saveSettings() async {
    final service = _service;
    if (service == null) return;
    try {
      await service.saveSettings(_settings);
    } catch (_) {
      // Já foi aplicado na app; sincroniza quando houver internet
    }
  }

  // ---------------------------------------------------------------------------
  // Face ID (local)
  // ---------------------------------------------------------------------------

  Future<void> _loadBiometricLock() async {
    try {
      if (userId != null) {
        final prefs = await SharedPreferences.getInstance();
        _biometricLock = prefs.getBool(_biometricKey) ?? false;
      }
    } catch (_) {
      _biometricLock = false;
    }
    _isLoaded = true;
    _notify();
  }

  /// Ativa o bloqueio. Pede o Face ID primeiro, para confirmar que
  /// funciona (e o utilizador não ficar trancado fora da app).
  /// Devolve false se o Face ID não reconhecer a pessoa.
  Future<bool> enableBiometricLock() async {
    if (!await _biometric.isAvailable()) {
      throw const AppException(
        'O Face ID não está disponível ou não está configurado '
        'neste dispositivo.',
      );
    }
    final ok = await _biometric.authenticate();
    if (!ok) return false;

    await _saveBiometricLock(true);
    return true;
  }

  Future<void> disableBiometricLock() => _saveBiometricLock(false);

  /// Pedido de Face ID usado no ecrã de bloqueio.
  Future<bool> unlockWithBiometrics() => _biometric.authenticate();

  Future<void> _saveBiometricLock(bool value) async {
    _biometricLock = value;
    _notify();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_biometricKey, value);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
