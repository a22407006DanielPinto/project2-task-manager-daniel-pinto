import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/task.dart';
import '../services/firestore_service.dart';
import '../services/storage_service.dart';

/// Filtros disponíveis na lista de tarefas.
enum TaskFilter {
  all('Todas'),
  pending('Pendentes'),
  completed('Concluídas');

  const TaskFilter(this.label);

  final String label;
}

/// Estado das tarefas do utilizador com sessão iniciada.
/// É criado de novo sempre que o utilizador muda (ver main.dart),
/// por isso nunca mostra tarefas de outra conta.
class TaskProvider extends ChangeNotifier {
  /// uid do utilizador (null quando não há sessão).
  final String? userId;

  /// Serviço ligado aos dados deste utilizador (null sem sessão).
  late final FirestoreService? _service = userId == null
      ? null
      : FirestoreService(userId!);

  final StorageService _storage = StorageService();

  TaskProvider(this.userId);

  TaskFilter _filter = TaskFilter.all;

  // A stream é guardada (e não criada em cada build) para o StreamBuilder
  // não voltar a ligar-se ao Firestore sempre que o ecrã se redesenha.
  late Stream<List<Task>> _tasksStream = _buildStream();

  TaskFilter get filter => _filter;
  Stream<List<Task>> get tasksStream => _tasksStream;

  /// Stream de uma tarefa específica (para o ecrã de detalhe).
  Stream<Task?> taskStream(String id) =>
      _service?.getTaskById(id) ?? Stream.value(null);

  /// Muda o filtro e cria uma nova query no Firestore.
  void setFilter(TaskFilter newFilter) {
    if (newFilter == _filter) return;
    _filter = newFilter;
    _tasksStream = _buildStream();
    notifyListeners();
  }

  Stream<List<Task>> _buildStream() {
    final service = _service;
    if (service == null) return Stream.value(const []);

    final isCompleted = switch (_filter) {
      TaskFilter.all => null,
      TaskFilter.pending => false,
      TaskFilter.completed => true,
    };
    return service.getTasks(isCompleted: isCompleted);
  }

  /// Garante que há sessão antes de escrever no Firestore.
  FirestoreService get _requireService {
    final service = _service;
    if (service == null) {
      throw const AppException('Inicia sessão para continuar.');
    }
    return service;
  }

  /// ID para uma tarefa nova (necessário antes de enviar a imagem).
  String newTaskId() => _requireService.newTaskId();

  /// Envia a imagem de uma tarefa e devolve o URL e o caminho no Storage.
  Future<({String url, String path})> uploadTaskImage(
    String taskId,
    File file, {
    void Function(double progress)? onProgress,
  }) async {
    final uid = userId;
    if (uid == null) throw const AppException('Inicia sessão para continuar.');

    final path = StorageService.taskImagePath(uid, taskId);
    final url = await _storage.uploadImage(
      path: path,
      file: file,
      onProgress: onProgress,
    );
    return (url: url, path: path);
  }

  // As operações delegam nos serviços; os erros (AppException)
  // passam para o ecrã, que os mostra ao utilizador.
  Future<void> addTask(Task task) => _requireService.addTask(task);

  /// Atualiza a tarefa. Se a imagem antiga foi removida ou trocada de
  /// sítio, apaga o ficheiro antigo para não ficar órfão no Storage.
  Future<void> updateTask(Task task, {String? oldImagePath}) async {
    await _requireService.updateTask(task);
    if (oldImagePath != null && oldImagePath != task.imagePath) {
      await _deleteImageQuietly(oldImagePath);
    }
  }

  Future<void> toggleCompleted(Task task) =>
      _requireService.toggleCompleted(task);

  /// Apaga a tarefa e a imagem associada (se tiver).
  Future<void> deleteTask(Task task) async {
    final id = task.id;
    if (id == null) {
      throw const AppException('Não é possível apagar uma tarefa sem ID.');
    }
    await _requireService.deleteTask(id);
    await _deleteImageQuietly(task.imagePath);
  }

  Future<void> toggleSubtask(Task task, int index) {
    final id = task.id;
    if (id == null) {
      throw const AppException('Não é possível atualizar uma tarefa sem ID.');
    }
    return _requireService.toggleSubtask(id, index);
  }

  /// Apaga as concluídas (batch) e as imagens delas.
  /// Devolve quantas tarefas foram apagadas.
  Future<int> deleteCompletedTasks() async {
    final deleted = await _requireService.deleteCompletedTasks();
    for (final task in deleted) {
      await _deleteImageQuietly(task.imagePath);
    }
    return deleted.length;
  }

  /// Apaga um ficheiro do Storage sem mostrar erro (a tarefa já foi
  /// apagada; se a imagem falhar, não vale a pena assustar o utilizador).
  Future<void> _deleteImageQuietly(String? path) async {
    if (path == null) return;
    try {
      await _storage.deleteImage(path);
    } catch (_) {
      // Ignorado de propósito
    }
  }
}
