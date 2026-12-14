import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/app_settings.dart';
import '../models/task.dart';
import '../models/user_profile.dart';

/// Erro com uma mensagem já pronta para mostrar ao utilizador.
class AppException implements Exception {
  final String message;

  /// true quando falhou por falta de internet (a alteração fica guardada
  /// localmente e o Firestore sincroniza quando a ligação voltar).
  final bool isOffline;

  const AppException(this.message, {this.isOffline = false});

  @override
  String toString() => message;
}

/// Serviço responsável por todas as operações no Firestore.
/// Os dados de cada utilizador ficam isolados em users/{userId}/...
class FirestoreService {
  /// Tempo máximo de espera antes de assumir que não há rede.
  static const Duration _timeout = Duration(seconds: 10);

  final String userId;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  FirestoreService(this.userId);

  /// Documento do utilizador: users/{userId}
  DocumentReference<Map<String, dynamic>> get _userRef =>
      _db.collection('users').doc(userId);

  /// Tarefas do utilizador: users/{userId}/tasks
  CollectionReference<Map<String, dynamic>> get _tasksRef =>
      _userRef.collection('tasks');

  /// Preferências do utilizador: users/{userId}/settings/preferences
  DocumentReference<Map<String, dynamic>> get _settingsRef =>
      _userRef.collection('settings').doc('preferences');

  // ---------------------------------------------------------------------------
  // Tarefas
  // ---------------------------------------------------------------------------

  /// Stream em tempo real das tarefas, ordenadas pela data limite.
  /// [isCompleted]: null = todas, true = concluídas, false = pendentes.
  Stream<List<Task>> getTasks({bool? isCompleted}) {
    Query<Map<String, dynamic>> query = _tasksRef;

    if (isCompleted != null) {
      query = query.where('isCompleted', isEqualTo: isCompleted);
    }

    return query
        .orderBy('dueDate')
        .limit(100)
        .snapshots()
        .map((snapshot) => snapshot.docs.map(Task.fromFirestore).toList());
  }

  /// Stream em tempo real de uma única tarefa (null se tiver sido apagada).
  Stream<Task?> getTaskById(String id) {
    return _tasksRef
        .doc(id)
        .snapshots()
        .map((doc) => doc.exists ? Task.fromFirestore(doc) : null);
  }

  /// Gera um ID novo sem criar o documento. Serve para saber o ID antes
  /// de gravar (a imagem fica em users/{uid}/tasks/{id}/image.jpg).
  String newTaskId() => _tasksRef.doc().id;

  /// Cria uma tarefa nova (com o ID da tarefa, ou um gerado agora).
  Future<void> addTask(Task task) {
    final ref = task.id != null ? _tasksRef.doc(task.id) : _tasksRef.doc();
    return _run(
      () => ref.set({
        ...task.toFirestore(),
        'createdAt': FieldValue.serverTimestamp(),
      }),
    );
  }

  /// Atualiza todos os campos editáveis de uma tarefa existente.
  Future<void> updateTask(Task task) {
    final id = task.id;
    if (id == null) {
      throw const AppException('Não é possível atualizar uma tarefa sem ID.');
    }
    return _run(() => _tasksRef.doc(id).update(task.toFirestore()));
  }

  /// Alterna o estado concluída/pendente.
  Future<void> toggleCompleted(Task task) {
    final id = task.id;
    if (id == null) {
      throw const AppException('Não é possível atualizar uma tarefa sem ID.');
    }
    return _run(
      () => _tasksRef.doc(id).update({'isCompleted': !task.isCompleted}),
    );
  }

  /// Apaga uma tarefa.
  Future<void> deleteTask(String id) {
    return _run(() => _tasksRef.doc(id).delete());
  }

  /// Marca/desmarca uma subtarefa com uma TRANSAÇÃO: lê a tarefa e escreve
  /// a lista atualizada de forma atómica. Assim, duas alterações feitas ao
  /// mesmo tempo (ex.: em dois telemóveis) não se apagam uma à outra.
  Future<void> toggleSubtask(String taskId, int index) {
    return _run(
      () => _db.runTransaction((transaction) async {
        final ref = _tasksRef.doc(taskId);
        final snapshot = await transaction.get(ref);
        if (!snapshot.exists) {
          throw const AppException('Esta tarefa já não existe.');
        }

        final subtasks = Task.fromFirestore(snapshot).subtasks;
        if (index < 0 || index >= subtasks.length) return;

        final updated = [...subtasks];
        updated[index] = updated[index].copyWith(
          isDone: !updated[index].isDone,
        );
        transaction.update(ref, {
          'subtasks': updated.map((s) => s.toMap()).toList(),
        });
      }),
      // As transações precisam do servidor: não ficam em fila sem internet
      canQueueOffline: false,
    );
  }

  /// Apaga todas as tarefas concluídas com uma BATCH WRITE: as operações
  /// são enviadas juntas e aplicadas todas ou nenhuma.
  /// Devolve as tarefas apagadas (para se apagarem também as imagens).
  Future<List<Task>> deleteCompletedTasks() {
    return _run(() async {
      final snapshot = await _tasksRef
          .where('isCompleted', isEqualTo: true)
          .get();
      if (snapshot.docs.isEmpty) return <Task>[];

      final batch = _db.batch();
      for (final doc in snapshot.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
      return snapshot.docs.map(Task.fromFirestore).toList();
    });
  }

  // ---------------------------------------------------------------------------
  // Perfil e preferências
  // ---------------------------------------------------------------------------

  /// Guarda o perfil em users/{userId} (merge: não apaga outros campos).
  Future<void> saveUserProfile(UserProfile profile) {
    return _run(
      () => _userRef.set(profile.toFirestore(), SetOptions(merge: true)),
    );
  }

  /// Stream do URL da foto de perfil escolhida na app (null se não houver).
  Stream<String?> avatarUrlStream() {
    return _userRef.snapshots().map(
      (doc) => doc.data()?['avatarUrl'] as String?,
    );
  }

  /// Guarda o URL da foto de perfil (null apaga o campo).
  Future<void> saveAvatarUrl(String? url) {
    return _run(
      () => _userRef.set({
        'avatarUrl': url ?? FieldValue.delete(),
      }, SetOptions(merge: true)),
    );
  }

  /// Lê as preferências (valores por defeito se ainda não existirem).
  Future<AppSettings> getSettings() async {
    final doc = await _settingsRef.get().timeout(_timeout);
    return AppSettings.fromMap(doc.data());
  }

  /// Guarda as preferências do utilizador.
  Future<void> saveSettings(AppSettings settings) {
    return _run(
      () => _settingsRef.set(settings.toMap(), SetOptions(merge: true)),
    );
  }

  // ---------------------------------------------------------------------------
  // Tratamento de erros
  // ---------------------------------------------------------------------------

  /// Executa uma operação com timeout e converte qualquer erro numa
  /// AppException com mensagem amigável (evita repetir try-catch).
  /// [canQueueOffline]: false para operações que precisam mesmo do servidor.
  Future<T> _run<T>(
    Future<T> Function() operation, {
    bool canQueueOffline = true,
  }) async {
    try {
      return await operation().timeout(_timeout);
    } on TimeoutException {
      if (canQueueOffline) {
        throw const AppException(
          'Sem ligação à internet. A alteração será sincronizada '
          'quando voltares a estar online.',
          isOffline: true,
        );
      }
      throw const AppException(
        'Sem ligação à internet. Esta ação precisa de internet.',
      );
    } on FirebaseException catch (e) {
      throw AppException(friendlyMessage(e));
    } on AppException {
      rethrow;
    } catch (_) {
      throw const AppException('Ocorreu um erro inesperado.');
    }
  }

  /// Traduz erros do Firebase em mensagens simples para o utilizador.
  static String friendlyMessage(Object error) {
    if (error is FirebaseException) {
      switch (error.code) {
        case 'permission-denied':
          return 'Sem permissão para aceder aos dados.';
        case 'unavailable':
          return 'Serviço indisponível. Verifica a tua ligação à internet.';
        case 'not-found':
          return 'Esta tarefa já não existe.';
        case 'failed-precondition':
          return 'Falta configurar um índice no Firestore.';
        default:
          return 'Erro ao comunicar com o servidor.';
      }
    }
    if (error is AppException) return error.message;
    return 'Ocorreu um erro inesperado.';
  }
}
