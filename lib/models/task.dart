import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'subtask.dart';

/// Categorias possíveis de uma tarefa (label para mostrar + ícone).
enum TaskCategory {
  school('Escola', Icons.school),
  personal('Pessoal', Icons.person),
  work('Trabalho', Icons.work);

  const TaskCategory(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// Níveis de prioridade (label para mostrar + cor usada na UI).
enum TaskPriority {
  low('Baixa', Colors.green),
  medium('Média', Colors.orange),
  high('Alta', Colors.red);

  const TaskPriority(this.label, this.color);

  final String label;
  final Color color;
}

/// Modelo de uma tarefa guardada em users/{uid}/tasks.
class Task {
  /// ID do documento no Firestore (null enquanto a tarefa não foi gravada).
  final String? id;
  final String title;
  final String description;
  final TaskCategory category;
  final TaskPriority priority;
  final DateTime dueDate;
  final bool isCompleted;
  final List<Subtask> subtasks;

  /// URL para mostrar a imagem (null se a tarefa não tiver imagem).
  final String? imageUrl;

  /// Caminho do ficheiro no Storage (usado para o apagar).
  final String? imagePath;

  /// Preenchido pelo servidor do Firestore ao criar (pode ser null).
  final DateTime? createdAt;

  const Task({
    this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.priority,
    required this.dueDate,
    this.isCompleted = false,
    this.subtasks = const [],
    this.imageUrl,
    this.imagePath,
    this.createdAt,
  });

  /// Uma tarefa está atrasada se não foi concluída e a data limite já passou.
  bool get isOverdue {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return !isCompleted && dueDate.isBefore(today);
  }

  /// Número de subtarefas já concluídas.
  int get completedSubtasks => subtasks.where((s) => s.isDone).length;

  /// Progresso das subtarefas, entre 0 e 1 (0 se não houver subtarefas).
  double get progress =>
      subtasks.isEmpty ? 0 : completedSubtasks / subtasks.length;

  /// Cria uma Task a partir de um documento do Firestore.
  /// Usa valores por defeito para nunca falhar com campos em falta (null safety).
  factory Task.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};

    return Task(
      id: doc.id,
      title: data['title'] as String? ?? '',
      description: data['description'] as String? ?? '',
      // Converte o texto guardado (ex.: 'school') de volta para o enum
      category:
          TaskCategory.values.asNameMap()[data['category']] ??
          TaskCategory.personal,
      priority:
          TaskPriority.values.asNameMap()[data['priority']] ??
          TaskPriority.medium,
      dueDate: _toDate(data['dueDate']) ?? DateTime.now(),
      isCompleted: data['isCompleted'] as bool? ?? false,
      subtasks: _toSubtasks(data['subtasks']),
      imageUrl: data['imageUrl'] as String?,
      imagePath: data['imagePath'] as String?,
      createdAt: _toDate(data['createdAt']),
    );
  }

  /// Converte a Task num Map para gravar no Firestore.
  /// O createdAt não vai aqui: é definido pelo servidor ao criar.
  Map<String, dynamic> toFirestore() {
    return {
      'title': title,
      'description': description,
      'category': category.name,
      'priority': priority.name,
      'dueDate': Timestamp.fromDate(dueDate),
      'isCompleted': isCompleted,
      'subtasks': subtasks.map((s) => s.toMap()).toList(),
      'imageUrl': imageUrl,
      'imagePath': imagePath,
    };
  }

  /// O Firestore guarda datas como Timestamp; converte para DateTime.
  static DateTime? _toDate(dynamic value) {
    return value is Timestamp ? value.toDate() : null;
  }

  /// Converte a lista guardada no Firestore numa lista de Subtask.
  /// Ignora valores inválidos em vez de falhar.
  static List<Subtask> _toSubtasks(dynamic value) {
    if (value is! List) return [];
    return value
        .whereType<Map>()
        .map((map) => Subtask.fromMap(Map<String, dynamic>.from(map)))
        .toList();
  }
}
