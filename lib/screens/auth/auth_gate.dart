// "hide": o firebase_auth também tem uma classe chamada AuthProvider
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../task_list_screen.dart';
import 'login_screen.dart';

/// Decide o primeiro ecrã: login (sem sessão) ou tarefas (com sessão).
/// O StreamBuilder reage sozinho quando o utilizador entra ou sai,
/// por isso nenhum ecrã precisa de navegar depois do login/logout.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: context.read<AuthProvider>().authStateChanges,
      builder: (context, snapshot) {
        // A verificar se já existe uma sessão guardada
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        // Com sessão (o Firebase guarda-a entre reinícios da app)
        if (snapshot.data != null) {
          return const TaskListScreen();
        }

        // Sem sessão (ou erro ao ler o estado): pede login
        return const LoginScreen();
      },
    );
  }
}
