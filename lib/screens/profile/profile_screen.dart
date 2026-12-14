import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../utils/formatters.dart';
import '../../widgets/dialogs.dart';
import '../settings/settings_screen.dart';

/// Perfil do utilizador: dados da conta, método de login e terminar sessão.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  @override
  void initState() {
    super.initState();
    // Atualiza os dados (ex.: se entretanto o email foi verificado)
    context.read<AuthProvider>().reloadUser();
  }

  /// Nome legível do método de login guardado pelo Firebase.
  String _providerLabel(String providerId) {
    return switch (providerId) {
      'password' => 'Email e password',
      'google.com' => 'Google',
      _ => providerId,
    };
  }

  String _formatOptionalDate(DateTime? date) {
    return date != null ? formatDate(date) : '—';
  }

  void _openSettings() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
    );
  }

  Future<void> _resendVerification() async {
    final auth = context.read<AuthProvider>();
    await runTaskAction(
      context,
      auth.sendEmailVerification,
      successMessage: 'Email de verificação enviado.',
    );
  }

  Future<void> _signOut() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Terminar sessão?',
      message: 'Vais ter de entrar outra vez para veres as tuas tarefas.',
      confirmLabel: 'Sair',
    );
    if (!confirmed || !mounted) return;

    final auth = context.read<AuthProvider>();
    // Volta ao primeiro ecrã: o AuthGate passa a mostrar o login
    Navigator.of(context).popUntil((route) => route.isFirst);
    await auth.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final textTheme = Theme.of(context).textTheme;

    // Pode ser null por instantes enquanto a sessão termina
    if (user == null) {
      return const Scaffold(body: SizedBox.shrink());
    }

    final name = user.displayName?.trim() ?? '';
    final email = user.email ?? '';
    final photoUrl = user.photoURL;
    final initial = (name.isNotEmpty ? name : email).isNotEmpty
        ? (name.isNotEmpty ? name : email)[0].toUpperCase()
        : '?';

    final providers = user.providerData
        .map((info) => _providerLabel(info.providerId))
        .join(', ');
    final usesPassword = user.providerData.any(
      (info) => info.providerId == 'password',
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Perfil')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Foto (Google) ou inicial do nome
            Center(
              child: CircleAvatar(
                radius: 48,
                backgroundImage: photoUrl != null
                    ? NetworkImage(photoUrl)
                    : null,
                child: photoUrl == null
                    ? Text(initial, style: textTheme.headlineMedium)
                    : null,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              name.isNotEmpty ? name : 'Sem nome',
              textAlign: TextAlign.center,
              style: textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              email.isNotEmpty ? email : '—',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: 24),

            // Dados da conta
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.login),
                    title: const Text('Método de login'),
                    subtitle: Text(providers.isNotEmpty ? providers : '—'),
                  ),
                  ListTile(
                    leading: Icon(
                      user.emailVerified ? Icons.verified : Icons.error_outline,
                      color: user.emailVerified ? Colors.green : Colors.orange,
                    ),
                    title: const Text('Email verificado'),
                    subtitle: Text(user.emailVerified ? 'Sim' : 'Não'),
                    // Só faz sentido reenviar em contas com email/password
                    trailing: !user.emailVerified && usesPassword
                        ? TextButton(
                            onPressed: _resendVerification,
                            child: const Text('Reenviar'),
                          )
                        : null,
                  ),
                  ListTile(
                    leading: const Icon(Icons.calendar_today),
                    title: const Text('Conta criada em'),
                    subtitle: Text(
                      _formatOptionalDate(user.metadata.creationTime),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.history),
                    title: const Text('Último login'),
                    subtitle: Text(
                      _formatOptionalDate(user.metadata.lastSignInTime),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // Definições
            Card(
              child: ListTile(
                leading: const Icon(Icons.settings),
                title: const Text('Definições'),
                trailing: const Icon(Icons.chevron_right),
                onTap: _openSettings,
              ),
            ),
            const SizedBox(height: 24),

            FilledButton.tonalIcon(
              onPressed: _signOut,
              icon: const Icon(Icons.logout),
              label: const Text('Terminar sessão'),
            ),
          ],
        ),
      ),
    );
  }
}
