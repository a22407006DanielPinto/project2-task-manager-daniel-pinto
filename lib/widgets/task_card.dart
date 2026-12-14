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
                    // Categoria, prioridade, subtarefas e imagem.
                    // Wrap: passa para a linha de baixo se não couber.
                    Wrap(
                      spacing: 12,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _Info(
                          icon: task.category.icon,
                          text: task.category.label,
                        ),
                        _Info(
                          icon: Icons.flag,
                          iconColor: task.priority.color,
                          text: task.priority.label,
                        ),
                        if (task.subtasks.isNotEmpty)
                          _Info(
                            icon: Icons.checklist,
                            text:
                                '${task.completedSubtasks}/'
                                '${task.subtasks.length}',
                          ),
                        if (task.imageUrl != null)
                          const Icon(
                            Icons.image_outlined,
                            size: 16,
                            color: Colors.grey,
                          ),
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

/// Ícone pequeno + texto (ex.: 🚩 Alta).
class _Info extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color? iconColor;

  const _Info({required this.icon, required this.text, this.iconColor});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: iconColor ?? Colors.grey),
        const SizedBox(width: 4),
        Text(text, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
