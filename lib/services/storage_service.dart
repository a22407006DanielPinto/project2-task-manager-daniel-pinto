import 'dart:async';
import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';

import 'firestore_service.dart'; // reutiliza a AppException

/// Serviço responsável pelos ficheiros no Firebase Storage.
/// Organização: users/{uid}/profile/avatar.jpg
///              users/{uid}/tasks/{taskId}/image.jpg
class StorageService {
  final FirebaseStorage _storage = FirebaseStorage.instance;

  StorageService() {
    // Sem internet, desiste ao fim de 20 s (por defeito seriam 10 minutos)
    _storage.setMaxUploadRetryTime(const Duration(seconds: 20));
    _storage.setMaxOperationRetryTime(const Duration(seconds: 20));
  }

  /// Caminho da foto de perfil de um utilizador.
  static String avatarPath(String uid) => 'users/$uid/profile/avatar.jpg';

  /// Caminho da imagem de uma tarefa.
  static String taskImagePath(String uid, String taskId) =>
      'users/$uid/tasks/$taskId/image.jpg';

  /// Envia uma imagem e devolve o URL para a mostrar.
  /// [onProgress] recebe o progresso entre 0 e 1 (para a barra de progresso).
  Future<String> uploadImage({
    required String path,
    required File file,
    void Function(double progress)? onProgress,
  }) async {
    final ref = _storage.ref(path);
    final uploadTask = ref.putFile(
      file,
      SettableMetadata(contentType: 'image/jpeg'),
    );

    // Acompanha o envio para atualizar a barra de progresso
    final subscription = uploadTask.snapshotEvents.listen(
      (snapshot) {
        final total = snapshot.totalBytes;
        if (total > 0) onProgress?.call(snapshot.bytesTransferred / total);
      },
      onError: (_) {}, // o erro é tratado no await em baixo
    );

    try {
      await uploadTask;
      return await ref.getDownloadURL();
    } on FirebaseException catch (e) {
      throw AppException(_friendlyMessage(e));
    } catch (_) {
      throw const AppException('Não foi possível enviar a imagem.');
    } finally {
      await subscription.cancel();
    }
  }

  /// Apaga um ficheiro. Se já não existir, não é erro.
  Future<void> deleteImage(String path) async {
    try {
      await _storage.ref(path).delete();
    } on FirebaseException catch (e) {
      if (e.code == 'object-not-found') return;
      throw AppException(_friendlyMessage(e));
    }
  }

  /// Traduz os erros do Storage para mensagens simples.
  static String _friendlyMessage(FirebaseException error) {
    return switch (error.code) {
      'unauthorized' => 'Sem permissão para guardar esta imagem.',
      'retry-limit-exceeded' =>
        'Sem ligação à internet. Não foi possível enviar a imagem.',
      'canceled' => 'O envio da imagem foi cancelado.',
      'quota-exceeded' => 'O espaço de armazenamento está esgotado.',
      _ => 'Não foi possível enviar a imagem.',
    };
  }
}
