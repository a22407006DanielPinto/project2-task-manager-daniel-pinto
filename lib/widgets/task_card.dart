import 'package:flutter/material.dart';

import '../models/task.dart';
import 'due_date_badge.dart';

/// Cartão de uma tarefa na lista.
class TaskCard extends StatelessWidget {
  final Task task;
  final VoidCallback onTap;
  final VoidCallback onToggleCompleted;

  const TaskCard({
    super.key,
    required this.task,
    required this.onTap,
    required this.onToggleCompleted,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 12, 8),
          child: Row(
            children: [
              // Marcar como concluída / pendente
              Checkbox(
                value: task.isCompleted,
                onChanged: (_) => onToggleCompleted(),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Título (riscado quando a tarefa está concluída)
                    Text(
                      task.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleMedium?.copyWith(
                        decoration: task.isCompleted
                            ? TextDecoration.lineThrough
                            : null,
                        color: task.isCompleted ? Colors.grey : null,
                      ),
                    ),
                    const SizedBox(height: 4),
                    // Categoria, prioridade e progresso das subtarefas
                    Row(
                      children: [
                        Icon(task.category.icon, size: 16, color: Colors.grey),
                        const SizedBox(width: 4),
                        Text(task.category.label, style: textTheme.bodySmall),
                        const SizedBox(width: 12),
                        Icon(Icons.flag, size: 16, color: task.priority.color),
                        const SizedBox(width: 4),
                        Text(task.priority.label, style: textTheme.bodySmall),
                        if (task.subtasks.isNotEmpty) ...[
                          const SizedBox(width: 12),
                          const Icon(
                            Icons.checklist,
                            size: 16,
                            color: Colors.grey,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${task.completedSubtasks}/${task.subtasks.length}',
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              DueDateBadge(task: task),
            ],
          ),
        ),
      ),
    );
  }
}
