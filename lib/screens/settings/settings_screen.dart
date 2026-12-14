import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/settings_provider.dart';
import '../../services/firestore_service.dart';
import '../../widgets/dialogs.dart';
import 'city_search_screen.dart';

/// Definições: tema, cidade do tempo e bloqueio com Face ID.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  /// true enquanto o Face ID está a ser pedido (desativa o interruptor).
  bool _isChanging = false;

  void _openCitySearch() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CitySearchScreen()),
    );
  }

  Future<void> _toggleBiometricLock(bool enable) async {
    final settings = context.read<SettingsProvider>();
    final messenger = ScaffoldMessenger.of(context);

    setState(() => _isChanging = true);
    try {
      if (enable) {
        final ok = await settings.enableBiometricLock();
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              ok
                  ? 'Bloqueio com Face ID ativado.'
                  : 'Face ID não confirmado. O bloqueio não foi ativado.',
            ),
          ),
        );
      } else {
        await settings.disableBiometricLock();
        messenger.showSnackBar(
          const SnackBar(content: Text('Bloqueio com Face ID desativado.')),
        );
      }
    } on AppException catch (e) {
      if (mounted) showErrorDialog(context, e.message);
    } catch (_) {
      if (mounted) {
        showErrorDialog(context, 'Não foi possível guardar a preferência.');
      }
    } finally {
      if (mounted) setState(() => _isChanging = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Definições')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Tema
            Text('Tema', style: textTheme.titleSmall),
            const SizedBox(height: 8),
            SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(value: ThemeMode.system, label: Text('Sistema')),
                ButtonSegment(value: ThemeMode.light, label: Text('Claro')),
                ButtonSegment(value: ThemeMode.dark, label: Text('Escuro')),
              ],
              selected: {settings.themeMode},
              onSelectionChanged: (selection) =>
                  settings.setThemeMode(selection.first),
            ),
            const SizedBox(height: 8),
            Text(
              'A preferência fica guardada na tua conta.',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: 24),

            // Tempo
            Text('Tempo', style: textTheme.titleSmall),
            const SizedBox(height: 8),
            Card(
              child: ListTile(
                leading: const Icon(Icons.location_city),
                title: Text(settings.city.label),
                subtitle: const Text(
                  'Cidade usada no cartão do tempo e na previsão.',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: _openCitySearch,
              ),
            ),
            const SizedBox(height: 24),

            // Segurança
            Text('Segurança', style: textTheme.titleSmall),
            const SizedBox(height: 8),
            Card(
              child: SwitchListTile(
                secondary: const Icon(Icons.face),
                title: const Text('Bloquear com Face ID'),
                subtitle: const Text(
                  'Pede o Face ID sempre que abres a app. '
                  'Fica guardado só neste telemóvel.',
                ),
                value: settings.biometricLock,
                onChanged: _isChanging ? null : _toggleBiometricLock,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
