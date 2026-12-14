import 'dart:async';
import 'dart:io';

// "hide": o firebase_auth também tem uma classe chamada AuthProvider
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:flutter/foundation.dart';

import '../models/user_profile.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../services/storage_service.dart';

/// Estado da autenticação, partilhado por toda a app.
/// Os ecrãs usam este provider e nunca falam diretamente com o Firebase.
class AuthProvider extends ChangeNotifier {
  final AuthService _service = AuthService();
  final StorageService _storage = StorageService();
  late final StreamSubscription<User?> _subscription;

  /// Escuta o campo avatarUrl em users/{uid} (foto escolhida na app).
  StreamSubscription<String?>? _avatarSubscription;

  User? _user;
  String? _avatarUrl;
  bool _isLoading = false;

  /// Último perfil gravado no Firestore (para não gravar o mesmo outra vez).
  String? _lastSavedProfile;

  /// Guardada uma vez para o StreamBuilder do AuthGate não se voltar a ligar.
  late final Stream<User?> authStateChanges = _service.authStateChanges;

  AuthProvider() {
    _user = _service.currentUser;
    _listenAvatar(_user?.uid);

    // Atualiza o utilizador quando entra, sai ou muda o perfil
    _subscription = _service.userChanges.listen((user) {
      // Mudou de conta: passa a escutar a foto da nova conta
      if (user?.uid != _user?.uid) _listenAvatar(user?.uid);
      _user = user;
      notifyListeners();
      if (user != null) _saveProfile(user);
    });
  }

  User? get user => _user;

  /// Foto a mostrar: a escolhida na app; senão a do Google; senão null.
  String? get photoUrl => _avatarUrl ?? _googlePhotoUrl;

  /// true se o utilizador escolheu uma foto na app (pode ser removida).
  bool get hasCustomAvatar => _avatarUrl != null;

  /// true enquanto um login/registo está a decorrer (para mostrar o loading).
  bool get isLoading => _isLoading;

  /// Foto da conta Google (null em contas de email/password).
  String? get _googlePhotoUrl {
    final user = _user;
    if (user == null) return null;
    for (final info in user.providerData) {
      if (info.providerId == 'google.com') return info.photoURL;
    }
    return null;
  }

  Future<void> signIn(String email, String password) {
    return _withLoading(
      () => _service.signInWithEmail(email: email, password: password),
    );
  }

  Future<void> signUp(String name, String email, String password) {
    return _withLoading(
      () => _service.signUpWithEmail(
        name: name,
        email: email,
        password: password,
      ),
    );
  }

  Future<bool> signInWithGoogle() => _withLoading(_service.signInWithGoogle);

  Future<void> sendPasswordReset(String email) =>
      _service.sendPasswordReset(email);

  Future<void> sendEmailVerification() => _service.sendEmailVerification();

  /// Atualiza os dados do utilizador. Sem internet mantém os que já tem.
  Future<void> reloadUser() async {
    try {
      await _service.reloadUser();
      _user = _service.currentUser;
      notifyListeners();
    } catch (_) {
      // Não é grave: o perfil mostra os últimos dados conhecidos
    }
  }

  /// Envia uma nova foto de perfil para o Storage e guarda o URL
  /// no Firestore (users/{uid}.avatarUrl).
  Future<void> changeAvatar(
    File file, {
    void Function(double progress)? onProgress,
  }) async {
    final user = _user;
    if (user == null) throw const AppException('Inicia sessão para continuar.');

    final url = await _storage.uploadImage(
      path: StorageService.avatarPath(user.uid),
      file: file,
      onProgress: onProgress,
    );
    await FirestoreService(user.uid).saveAvatarUrl(url);
  }

  /// Remove a foto de perfil: apaga o URL no Firestore e o ficheiro
  /// no Storage (para não ficar órfão).
  Future<void> removeAvatar() async {
    final user = _user;
    if (user == null) throw const AppException('Inicia sessão para continuar.');

    await FirestoreService(user.uid).saveAvatarUrl(null);
    try {
      await _storage.deleteImage(StorageService.avatarPath(user.uid));
    } catch (_) {
      // O URL já foi removido; se o ficheiro falhar, não vale a pena
      // mostrar erro ao utilizador
    }
  }

  Future<void> signOut() => _service.signOut();

  /// Começa a escutar a foto de perfil de uma conta (ou pára, se null).
  void _listenAvatar(String? uid) {
    _avatarSubscription?.cancel();
    _avatarSubscription = null;
    _avatarUrl = null;
    if (uid == null) return;

    _avatarSubscription = FirestoreService(uid).avatarUrlStream().listen(
      (url) {
        _avatarUrl = url;
        notifyListeners();
      },
      onError: (_) {}, // ex.: ao terminar sessão perde a permissão
    );
  }

  /// Guarda o perfil em users/{uid}. Só grava quando algum dado mudou.
  Future<void> _saveProfile(User user) async {
    final key =
        '${user.uid}|${user.displayName}|${user.email}|${user.photoURL}';
    if (key == _lastSavedProfile) return;
    _lastSavedProfile = key;

    try {
      await FirestoreService(user.uid)
          .saveUserProfile(UserProfile.fromFirebaseUser(user));
    } catch (_) {
      // Tenta outra vez na próxima mudança do utilizador
      _lastSavedProfile = null;
    }
  }

  /// Ativa o isLoading durante a operação e desativa-o no fim (mesmo com erro).
  Future<T> _withLoading<T>(Future<T> Function() action) async {
    _isLoading = true;
    notifyListeners();
    try {
      return await action();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _subscription.cancel();
    _avatarSubscription?.cancel();
    super.dispose();
  }
}
