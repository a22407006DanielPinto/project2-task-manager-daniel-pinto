import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../services/firestore_service.dart';
import '../../services/image_service.dart';
import '../../utils/formatters.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/image_source_sheet.dart';
import '../settings/settings_screen.dart';

/// Perfil do utilizador: foto, dados da conta, definições e terminar sessão.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _imageService = ImageService();

  /// Progresso do envio da foto (0 a 1); null quando não está a enviar.
  double? _avatarProgress;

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

  /// Muda ou remove a foto de perfil (câmara / galeria / remover).
  Future<void> _changeAvatar() async {
    final auth = context.read<AuthProvider>();
    final messenger = ScaffoldMessenger.of(context);

    final action = await showImageSourceSheet(
      context,
      canRemove: auth.hasCustomAvatar,
    );
    if (action == null || !mounted) return;

    try {
      if (action == ImageAction.remove) {
        await auth.removeAvatar();
        messenger.showSnackBar(
          const SnackBar(content: Text('Foto de perfil removida.')),
        );
        return;
      }

      final file = await _imageService.pickImage(action.source!);
      if (file == null || !mounted) return; // o utilizador cancelou

      setState(() => _avatarProgress = 0);
      await auth.changeAvatar(
        file,
        onProgress: (progress) {
          if (mounted) setState(() => _avatarProgress = progress);
        },
      );
      messenger.showSnackBar(
        const SnackBar(content: Text('Foto de perfil atualizada.')),
      );
    } on AppException catch (e) {
      if (mounted) showErrorDialog(context, e.message);
    } finally {
      if (mounted) setState(() => _avatarProgress = null);
    }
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

  /// Foto (ou inicial) com o botão da câmara e o progresso do envio.
  Widget _buildAvatar(String? photoUrl, String initial) {
    final colorScheme = Theme.of(context).colorScheme;
    final progress = _avatarProgress;
    final isUploading = progress != null;

    return Center(
      child: SizedBox(
        width: 104,
        height: 104,
        child: Stack(
          alignment: Alignment.center,
          children: [
            GestureDetector(
              onTap: isUploading ? null : _changeAvatar,
              child: CircleAvatar(
                radius: 48,
                backgroundImage: photoUrl != null
                    ? NetworkImage(photoUrl)
                    : null,
                child: photoUrl == null
                    ? Text(
                        initial,
                        style: Theme.of(context).textTheme.headlineMedium,
                      )
                    : null,
              ),
            ),

            // Círculo de progresso à volta da foto durante o envio
            if (isUploading)
              SizedBox(
                width: 104,
                height: 104,
                child: CircularProgressIndicator(
                  value: progress,
                  strokeWidth: 4,
                ),
              ),

            // Botão da câmara no canto
            Positioned(
              right: 0,
              bottom: 0,
              child: GestureDetector(
                onTap: isUploading ? null : _changeAvatar,
                child: CircleAvatar(
                  radius: 16,
                  backgroundColor: colorScheme.primary,
                  child: Icon(
                    Icons.photo_camera,
                    size: 18,
                    color: colorScheme.onPrimary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    final textTheme = Theme.of(context).textTheme;

    // Pode ser null por instantes enquanto a sessão termina
    if (user == null) {
      return const Scaffold(body: SizedBox.shrink());
    }

    final name = user.displayName?.trim() ?? '';
    final email = user.email ?? '';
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
            _buildAvatar(auth.photoUrl, initial),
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
