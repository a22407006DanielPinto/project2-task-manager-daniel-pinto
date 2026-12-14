// "hide": o firebase_auth também tem uma classe chamada AuthProvider
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../task_list_screen.dart';
import 'lock_gate.dart';
import 'login_screen.dart';

/// Decide o primeiro ecrã: login (sem sessão) ou tarefas (com sessão).
/// As tarefas ficam protegidas pelo LockGate (Face ID, se ativo).
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: context.read<AuthProvider>().authStateChanges,
      builder: (context, snapshot) {
        // A verificar se já existe sessão guardada
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.data == null) return const LoginScreen();

        return const LockGate(child: TaskListScreen());
      },
    );
  }
}
