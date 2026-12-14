import 'dart:async';

// "hide": o firebase_auth também tem uma classe chamada AuthProvider
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:flutter/foundation.dart';

import '../models/user_profile.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';

/// Estado da autenticação, partilhado por toda a app.
/// Os ecrãs usam este provider e nunca falam diretamente com o Firebase.
class AuthProvider extends ChangeNotifier {
  final AuthService _service = AuthService();
  late final StreamSubscription<User?> _subscription;

  User? _user;
  bool _isLoading = false;

  /// Último perfil gravado no Firestore (para não gravar o mesmo outra vez).
  String? _lastSavedProfile;

  /// Guardada uma vez para o StreamBuilder do AuthGate não se voltar a ligar.
  late final Stream<User?> authStateChanges = _service.authStateChanges;

  AuthProvider() {
    _user = _service.currentUser;
    // Atualiza o utilizador quando entra, sai ou muda o perfil
    _subscription = _service.userChanges.listen((user) {
      _user = user;
      notifyListeners();
      if (user != null) _saveProfile(user);
    });
  }

  User? get user => _user;

  /// true enquanto um login/registo está a decorrer (para mostrar o loading).
  bool get isLoading => _isLoading;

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

  Future<void> signOut() => _service.signOut();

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
    super.dispose();
  }
}
