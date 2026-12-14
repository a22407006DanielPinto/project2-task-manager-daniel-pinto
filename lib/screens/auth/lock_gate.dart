import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/settings_provider.dart';
import '../../services/firestore_service.dart';

/// Mostra o ecrã de bloqueio (Face ID) antes do conteúdo da app,
/// se o utilizador tiver ativado o bloqueio nas Definições.
/// Volta a bloquear sempre que a app vai para segundo plano.
class LockGate extends StatefulWidget {
  final Widget child;

  const LockGate({super.key, required this.child});

  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> with WidgetsBindingObserver {
  /// null enquanto as preferências carregam; depois true/false.
  bool? _locked;

  /// Para pedir o Face ID automaticamente só uma vez por bloqueio.
  bool _askedOnce = false;

  bool _isAuthenticating = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// "paused" = a app foi para segundo plano (ecrã principal, outra app).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.paused) return;
    if (!context.read<SettingsProvider>().biometricLock) return;

    // Fecha ecrãs abertos (detalhe, perfil...) para não ficarem visíveis
    Navigator.of(context).popUntil((route) => route.isFirst);
    setState(() {
      _locked = true;
      _askedOnce = false;
      _error = null;
    });
  }

  Future<void> _unlock() async {
    if (_isAuthenticating) return;
    final settings = context.read<SettingsProvider>();

    setState(() {
      _isAuthenticating = true;
      _error = null;
    });

    try {
      final ok = await settings.unlockWithBiometrics();
      if (!mounted) return;
      setState(() {
        if (ok) {
          _locked = false;
        } else {
          _error = 'Não foi possível confirmar a tua identidade.';
        }
      });
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _isAuthenticating = false);
    }
  }

  /// Saída de emergência (ex.: o Face ID deixou de funcionar).
  /// Depois de entrar outra vez com a password, a app abre sem bloqueio.
  Future<void> _signOut() async {
    final settings = context.read<SettingsProvider>();
    final auth = context.read<AuthProvider>();
    await auth.signOut();
    await settings.disableBiometricLock();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();

    // Ainda a ler a preferência: não mostra nada (nem as tarefas)
    if (!settings.isLoaded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    // Decide no arranque se começa bloqueada
    _locked ??= settings.biometricLock;

    if (!_locked! || !settings.biometricLock) return widget.child;

    // Pede o Face ID automaticamente quando o ecrã aparece
    if (!_askedOnce) {
      _askedOnce = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
    }

    return _buildLockScreen();
  }

  Widget _buildLockScreen() {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final error = _error;

    return Scaffold(
      body: SafeArea(
        child: Center(
          // Scroll: em modo horizontal o conteúdo pode não caber
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock, size: 72, color: colorScheme.primary),
                const SizedBox(height: 16),
                Text(
                  'Task Manager bloqueado',
                  textAlign: TextAlign.center,
                  style: textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Usa o Face ID para veres as tuas tarefas.',
                  textAlign: TextAlign.center,
                ),
                if (error != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    error,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.red),
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _isAuthenticating ? null : _unlock,
                  icon: const Icon(Icons.face),
                  label: const Text('Desbloquear com Face ID'),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _isAuthenticating ? null : _signOut,
                  child: const Text('Terminar sessão'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
