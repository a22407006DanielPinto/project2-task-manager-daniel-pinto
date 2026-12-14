import 'package:flutter/foundation.dart';

import '../models/task.dart';
import '../services/firestore_service.dart';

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

  // As operações apenas delegam no serviço; os erros (AppException)
  // passam para o ecrã, que os mostra ao utilizador.
  Future<void> addTask(Task task) => _requireService.addTask(task);

  Future<void> updateTask(Task task) => _requireService.updateTask(task);

  Future<void> toggleCompleted(Task task) =>
      _requireService.toggleCompleted(task);

  Future<void> deleteTask(String id) => _requireService.deleteTask(id);

  Future<void> toggleSubtask(Task task, int index) {
    final id = task.id;
    if (id == null) {
      throw const AppException('Não é possível atualizar uma tarefa sem ID.');
    }
    return _requireService.toggleSubtask(id, index);
  }

  /// Devolve quantas tarefas foram apagadas.
  Future<int> deleteCompletedTasks() => _requireService.deleteCompletedTasks();
}
