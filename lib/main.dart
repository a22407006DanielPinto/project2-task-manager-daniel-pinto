import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'firebase_options.dart';
import 'providers/auth_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/task_provider.dart';
import 'screens/auth/auth_gate.dart';

void main() async {
  // Obrigatório antes de inicializar o Firebase
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Os providers ficam acima da app para estarem disponíveis em todos os ecrãs
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),

        // As tarefas e as preferências dependem do utilizador: quando muda
        // de conta é criado um provider novo com o novo uid, para nunca
        // mostrar dados de outra pessoa.
        ChangeNotifierProxyProvider<AuthProvider, TaskProvider>(
          create: (_) => TaskProvider(null),
          update: (_, auth, previous) {
            final uid = auth.user?.uid;
            if (previous != null && previous.userId == uid) return previous;
            return TaskProvider(uid);
          },
        ),
        ChangeNotifierProxyProvider<AuthProvider, SettingsProvider>(
          create: (_) => SettingsProvider(null),
          update: (_, auth, previous) {
            final uid = auth.user?.uid;
            if (previous != null && previous.userId == uid) return previous;
            return SettingsProvider(uid);
          },
        ),
      ],
      child: const TaskManagerApp(),
    ),
  );
}

class TaskManagerApp extends StatelessWidget {
  const TaskManagerApp({super.key});

  /// Tema único para toda a app (cores e estilos consistentes),
  /// em versão clara e escura.
  ThemeData _buildTheme(Brightness brightness) {
    return ThemeData(
      colorSchemeSeed: Colors.indigo,
      brightness: brightness,
      useMaterial3: true,
      appBarTheme: const AppBarTheme(centerTitle: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    // O tema escolhido pelo utilizador vem do SettingsProvider
    final themeMode = context.watch<SettingsProvider>().themeMode;

    return MaterialApp(
      title: 'Task Manager',
      debugShowCheckedModeBanner: false,
      theme: _buildTheme(Brightness.light),
      darkTheme: _buildTheme(Brightness.dark),
      themeMode: themeMode,
      // O AuthGate decide entre o login e a lista de tarefas
      home: const AuthGate(),
    );
  }
}
