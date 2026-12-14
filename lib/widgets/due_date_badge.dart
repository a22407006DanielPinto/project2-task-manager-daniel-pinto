import 'package:flutter/material.dart';

import '../models/task.dart';
import '../utils/formatters.dart';

/// Etiqueta colorida com o estado da data limite de uma tarefa.
/// Usada no cartão da lista e no ecrã de detalhe.
class DueDateBadge extends StatelessWidget {
  final Task task;

  const DueDateBadge({super.key, required this.task});

  @override
  Widget build(BuildContext context) {
    final Color color;
    final String text;

    if (task.isCompleted) {
      color = Colors.grey;
      text = formatRelativeDate(task.dueDate);
    } else if (task.isOverdue) {
      color = Colors.red;
      text = 'Atrasada';
    } else if (DateUtils.isSameDay(task.dueDate, DateTime.now())) {
      color = Colors.orange;
      text = 'Hoje';
    } else {
      color = Theme.of(context).colorScheme.primary;
      text = formatRelativeDate(task.dueDate);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
