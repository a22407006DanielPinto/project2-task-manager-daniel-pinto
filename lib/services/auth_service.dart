import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../firebase_options.dart';
import 'firestore_service.dart'; // reutiliza a AppException

/// Serviço responsável pela autenticação (Firebase Authentication).
/// Só fala com o Firebase: não tem código de interface nem estado.
class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;

  /// O GoogleSignIn tem de ser inicializado uma única vez antes de ser usado.
  Future<void>? _googleInit;

  /// Emite quando o utilizador entra ou sai (usado pelo AuthGate).
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Como o anterior, mas também emite quando o perfil muda (ex.: o nome).
  Stream<User?> get userChanges => _auth.userChanges();

  User? get currentUser => _auth.currentUser;

  /// Cria uma conta com email e password e guarda o nome do utilizador.
  Future<void> signUpWithEmail({
    required String name,
    required String email,
    required String password,
  }) {
    return _run(() async {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      final user = credential.user;
      if (user == null) return;

      await user.updateDisplayName(name);
      // Verificação de email (opcional no enunciado, mas recomendada)
      await user.sendEmailVerification();
    });
  }

  /// Login com email e password.
  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) {
    return _run(
      () => _auth.signInWithEmailAndPassword(email: email, password: password),
    );
  }

  /// Login com Google. Devolve false se o utilizador cancelar.
  Future<bool> signInWithGoogle() async {
    try {
      await _initGoogle();
      final account = await _googleSignIn.authenticate();

      // O idToken prova ao Firebase quem é o utilizador Google
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        throw const AppException('Não foi possível entrar com o Google.');
      }

      final credential = GoogleAuthProvider.credential(idToken: idToken);
      await _auth.signInWithCredential(credential);
      return true;
    } on GoogleSignInException catch (e) {
      // Fechar a janela do Google não é um erro
      if (e.code == GoogleSignInExceptionCode.canceled) return false;
      throw const AppException('Não foi possível entrar com o Google.');
    } on FirebaseAuthException catch (e) {
      throw AppException(friendlyMessage(e));
    } on AppException {
      rethrow;
    } catch (_) {
      throw const AppException('Não foi possível entrar com o Google.');
    }
  }

  /// Envia um email para o utilizador definir uma nova password.
  Future<void> sendPasswordReset(String email) {
    return _run(() => _auth.sendPasswordResetEmail(email: email));
  }

  /// Volta a enviar o email de verificação.
  Future<void> sendEmailVerification() {
    return _run(() async {
      await _auth.currentUser?.sendEmailVerification();
    });
  }

  /// Atualiza os dados do utilizador (ex.: se já verificou o email).
  Future<void> reloadUser() {
    return _run(() async {
      await _auth.currentUser?.reload();
    });
  }

  /// Termina a sessão no Firebase (e no Google, se tiver entrado assim).
  Future<void> signOut() async {
    try {
      await _initGoogle();
      await _googleSignIn.signOut();
    } catch (_) {
      // Se o utilizador não entrou com Google, não há nada a terminar
    }
    await _auth.signOut();
  }

  Future<void> _initGoogle() {
    // No iOS indica o client ID gerado pelo flutterfire configure
    final clientId = defaultTargetPlatform == TargetPlatform.iOS
        ? DefaultFirebaseOptions.ios.iosClientId
        : null;
    return _googleInit ??= _googleSignIn.initialize(clientId: clientId);
  }

  /// Executa uma operação e converte os erros do Firebase numa
  /// AppException com mensagem amigável (evita repetir try-catch).
  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } on FirebaseAuthException catch (e) {
      throw AppException(friendlyMessage(e));
    } catch (_) {
      throw const AppException('Ocorreu um erro inesperado.');
    }
  }

  /// Traduz os códigos de erro do Firebase Auth para português.
  static String friendlyMessage(FirebaseAuthException error) {
    switch (error.code) {
      case 'invalid-email':
        return 'O email não é válido.';
      case 'user-disabled':
        return 'Esta conta foi desativada.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email ou password incorretos.';
      case 'email-already-in-use':
        return 'Já existe uma conta com este email.';
      case 'weak-password':
        return 'A password é demasiado fraca (mínimo 6 caracteres).';
      case 'too-many-requests':
        return 'Demasiadas tentativas. Tenta novamente mais tarde.';
      case 'network-request-failed':
        return 'Sem ligação à internet.';
      case 'account-exists-with-different-credential':
        return 'Este email já está registado com outro método de login.';
      case 'operation-not-allowed':
        return 'Este método de login não está ativo.';
      default:
        return 'Não foi possível concluir a autenticação.';
    }
  }
}
