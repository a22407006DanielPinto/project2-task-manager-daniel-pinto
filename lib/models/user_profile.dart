import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Dados do utilizador guardados no documento users/{uid}.
class UserProfile {
  final String uid;
  final String name;
  final String email;
  final String? photoUrl;

  /// Métodos de login usados (ex.: 'password', 'google.com').
  final List<String> providers;

  const UserProfile({
    required this.uid,
    required this.name,
    required this.email,
    this.photoUrl,
    this.providers = const [],
  });

  /// Cria o perfil a partir do utilizador do Firebase Authentication.
  factory UserProfile.fromFirebaseUser(User user) {
    return UserProfile(
      uid: user.uid,
      name: user.displayName ?? '',
      email: user.email ?? '',
      photoUrl: user.photoURL,
      providers: user.providerData.map((info) => info.providerId).toList(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'email': email,
      'photoUrl': photoUrl,
      'providers': providers,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}
