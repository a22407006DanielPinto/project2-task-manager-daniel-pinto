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

/// Estado partilhado entre ecrãs: filtro atual + operações no Firestore.
/// Usa Provider porque estes dados são usados em vários ecrãs.
class TaskProvider extends ChangeNotifier {
  final FirestoreService _service = FirestoreService();

  TaskFilter _filter = TaskFilter.all;

  // A stream é guardada (e não criada em cada build) para o StreamBuilder
  // não voltar a ligar-se ao Firestore sempre que o ecrã se redesenha.
  late Stream<List<Task>> _tasksStream = _buildStream();

  TaskFilter get filter => _filter;
  Stream<List<Task>> get tasksStream => _tasksStream;

  /// Stream de uma tarefa específica (para o ecrã de detalhe).
  Stream<Task?> taskStream(String id) => _service.getTaskById(id);

  /// Muda o filtro e cria uma nova query no Firestore.
  void setFilter(TaskFilter newFilter) {
    if (newFilter == _filter) return;
    _filter = newFilter;
    _tasksStream = _buildStream();
    notifyListeners();
  }

  Stream<List<Task>> _buildStream() {
    final isCompleted = switch (_filter) {
      TaskFilter.all => null,
      TaskFilter.pending => false,
      TaskFilter.completed => true,
    };
    return _service.getTasks(isCompleted: isCompleted);
  }

  // As operações apenas delegam no serviço; os erros (AppException)
  // passam para o ecrã, que os mostra ao utilizador.
  Future<void> addTask(Task task) => _service.addTask(task);

  Future<void> updateTask(Task task) => _service.updateTask(task);

  Future<void> toggleCompleted(Task task) => _service.toggleCompleted(task);

  Future<void> deleteTask(String id) => _service.deleteTask(id);
}
