import 'package:flutter/material.dart';

import '../services/firestore_service.dart';

/// Pede confirmação ao utilizador. Devolve true se ele confirmar.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool isDestructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          // Ações perigosas (ex.: apagar) aparecem a vermelho
          style: isDestructive
              ? FilledButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                )
              : null,
          child: Text(confirmLabel),
        ),
      ],
    ),
  );

  // Fechar o diálogo tocando fora devolve null: conta como "não"
  return result ?? false;
}

/// Mostra uma mensagem de erro amigável num diálogo.
Future<void> showErrorDialog(BuildContext context, String message) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      icon: const Icon(Icons.error_outline, color: Colors.red),
      title: const Text('Erro'),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}

/// Executa uma operação no Firestore e mostra o resultado ao utilizador.
/// Devolve true se correu bem (ou se ficou em fila por falta de internet).
Future<bool> runTaskAction(
  BuildContext context,
  Future<void> Function() action, {
  String? successMessage,
}) async {
  // Guardado antes do await, porque o ecrã pode fechar entretanto
  final messenger = ScaffoldMessenger.of(context);

  try {
    await action();
    if (successMessage != null) {
      messenger.showSnackBar(SnackBar(content: Text(successMessage)));
    }
    return true;
  } on AppException catch (e) {
    // Sem internet: a alteração sincroniza quando a ligação voltar
    if (e.isOffline) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
      return true;
    }

    // Se o ecrã ainda existe mostra um diálogo; se já fechou,
    // mostra o erro numa SnackBar no ecrã onde o utilizador está.
    if (context.mounted) {
      await showErrorDialog(context, e.message);
    } else {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
    return false;
  }
}
