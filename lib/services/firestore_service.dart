import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/task.dart';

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

/// Serviço responsável por todas as operações na coleção 'tasks'.
class FirestoreService {
  static const String _collection = 'tasks';

  /// Tempo máximo de espera por uma escrita antes de assumir que não há rede.
  static const Duration _timeout = Duration(seconds: 10);

  final CollectionReference<Map<String, dynamic>> _tasksRef = FirebaseFirestore
      .instance
      .collection(_collection);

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
  /// Usada no ecrã de detalhe para se atualizar sozinho depois de editar.
  Stream<Task?> getTaskById(String id) {
    return _tasksRef
        .doc(id)
        .snapshots()
        .map((doc) => doc.exists ? Task.fromFirestore(doc) : null);
  }

  /// Cria uma tarefa nova (o ID é gerado automaticamente pelo Firestore).
  Future<void> addTask(Task task) {
    return _run(
      () => _tasksRef.add({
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

  /// Executa uma operação com timeout e converte qualquer erro
  /// numa AppException com mensagem amigável (evita repetir try-catch).
  Future<void> _run(Future<void> Function() operation) async {
    try {
      await operation().timeout(_timeout);
    } on TimeoutException {
      throw const AppException(
        'Sem ligação à internet. A alteração será sincronizada '
        'quando voltares a estar online.',
        isOffline: true,
      );
    } on FirebaseException catch (e) {
      throw AppException(friendlyMessage(e));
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
