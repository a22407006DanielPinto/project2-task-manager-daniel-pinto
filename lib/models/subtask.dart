/// Uma subtarefa (passo mais pequeno de uma tarefa).
/// É guardada dentro do documento da tarefa, na lista "subtasks".
class Subtask {
  final String title;
  final bool isDone;

  const Subtask({required this.title, this.isDone = false});

  Subtask copyWith({String? title, bool? isDone}) {
    return Subtask(title: title ?? this.title, isDone: isDone ?? this.isDone);
  }

  /// Valores por defeito para nunca falhar com campos em falta.
  factory Subtask.fromMap(Map<String, dynamic> map) {
    return Subtask(
      title: map['title'] as String? ?? '',
      isDone: map['isDone'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toMap() => {'title': title, 'isDone': isDone};
}
