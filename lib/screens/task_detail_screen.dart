import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/task.dart';
import '../providers/task_provider.dart';
import '../services/firestore_service.dart';
import '../utils/formatters.dart';
import '../widgets/dialogs.dart';
import '../widgets/due_date_badge.dart';
import '../widgets/message_view.dart';
import 'add_edit_task_screen.dart';

/// Ecrã com toda a informação de uma tarefa.
class TaskDetailScreen extends StatefulWidget {
  final String taskId;

  const TaskDetailScreen({super.key, required this.taskId});

  @override
  State<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends State<TaskDetailScreen> {
  // Criada uma vez no initState para não voltar a ligar ao Firestore
  // sempre que o ecrã se redesenha.
  late final Stream<Task?> _taskStream;

  @override
  void initState() {
    super.initState();
    _taskStream = context.read<TaskProvider>().taskStream(widget.taskId);
  }

  void _openEdit(Task task) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AddEditTaskScreen(task: task)),
    );
  }

  Future<void> _toggleCompleted(Task task) async {
    final provider = context.read<TaskProvider>();
    await runTaskAction(
      context,
      () => provider.toggleCompleted(task),
      successMessage: task.isCompleted
          ? 'Tarefa marcada como pendente.'
          : 'Tarefa concluída.',
    );
  }

  Future<void> _toggleSubtask(Task task, int index) async {
    final provider = context.read<TaskProvider>();
    await runTaskAction(context, () => provider.toggleSubtask(task, index));
  }

  Future<void> _delete(Task task) async {
    final provider = context.read<TaskProvider>();
    final navigator = Navigator.of(context);

    // Confirmação antes de apagar
    final confirmed = await showConfirmDialog(
      context,
      title: 'Apagar tarefa?',
      message:
          '"${task.title}" vai ser apagada. '
          'Esta ação não pode ser desfeita.',
      confirmLabel: 'Apagar',
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;

    // Volta logo à lista, sem esperar pela resposta do servidor:
    // o Firestore remove a tarefa da cache local de imediato.
    navigator.pop();

    // O resultado (sucesso, erro ou "sem internet") aparece na lista.
    // A imagem da tarefa (se existir) também é apagada do Storage.
    await runTaskAction(
      context,
      () => provider.deleteTask(task),
      successMessage: 'Tarefa apagada.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Task?>(
      stream: _taskStream,
      builder: (context, snapshot) {
        // Erro
        if (snapshot.hasError) {
          return _buildMessage(
            MessageView(
              icon: Icons.error_outline,
              color: Colors.red,
              message: FirestoreService.friendlyMessage(snapshot.error!),
            ),
          );
        }

        // A carregar
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildMessage(
            const Center(child: CircularProgressIndicator()),
          );
        }

        // A tarefa foi apagada (ex.: noutro dispositivo)
        final task = snapshot.data;
        if (task == null) {
          return _buildMessage(
            const MessageView(
              icon: Icons.search_off,
              message: 'Esta tarefa já não existe.',
            ),
          );
        }

        return _buildDetail(task);
      },
    );
  }

  /// Scaffold simples para os estados de carregamento, erro e vazio.
  Widget _buildMessage(Widget body) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detalhe')),
      body: SafeArea(child: body),
    );
  }

  /// Imagem da tarefa (vinda do Storage), com loading e erro.
  Widget _buildImage(String imageUrl) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.network(
        imageUrl,
        height: 220,
        width: double.infinity,
        fit: BoxFit.cover,
        loadingBuilder: (context, child, progress) => progress == null
            ? child
            : const SizedBox(
                height: 220,
                child: Center(child: CircularProgressIndicator()),
              ),
        errorBuilder: (context, error, stackTrace) => const SizedBox(
          height: 120,
          child: Center(child: Icon(Icons.broken_image, size: 48)),
        ),
      ),
    );
  }

  /// Cartão com as subtarefas e a barra de progresso.
  Widget _buildSubtasks(Task task) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('Subtarefas', style: textTheme.titleSmall),
                const Spacer(),
                Text(
                  '${task.completedSubtasks} de ${task.subtasks.length}',
                  style: textTheme.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: task.progress,
              minHeight: 6,
              borderRadius: BorderRadius.circular(3),
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < task.subtasks.length; i++)
              CheckboxListTile(
                value: task.subtasks[i].isDone,
                onChanged: (_) => _toggleSubtask(task, i),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(
                  task.subtasks[i].title,
                  style: TextStyle(
                    decoration: task.subtasks[i].isDone
                        ? TextDecoration.lineThrough
                        : null,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetail(Task task) {
    final textTheme = Theme.of(context).textTheme;
    final imageUrl = task.imageUrl;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detalhe'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            tooltip: 'Editar',
            onPressed: () => _openEdit(task),
          ),
          IconButton(
            icon: const Icon(Icons.delete),
            tooltip: 'Apagar',
            onPressed: () => _delete(task),
          ),
        ],
      ),
      // SafeArea: evita que o conteúdo fique por baixo da "ilha" do iPhone
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Título
            Text(
              task.title,
              style: textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                decoration: task.isCompleted
                    ? TextDecoration.lineThrough
                    : null,
              ),
            ),
            const SizedBox(height: 12),

            // Categoria, prioridade e estado da data
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Chip(
                  avatar: Icon(task.category.icon, size: 18),
                  label: Text(task.category.label),
                ),
                Chip(
                  avatar: Icon(
                    Icons.flag,
                    size: 18,
                    color: task.priority.color,
                  ),
                  label: Text('Prioridade ${task.priority.label}'),
                ),
                DueDateBadge(task: task),
              ],
            ),
            const SizedBox(height: 16),

            // Imagem (só aparece se a tarefa tiver uma)
            if (imageUrl != null) ...[
              _buildImage(imageUrl),
              const SizedBox(height: 16),
            ],

            // Descrição
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Descrição', style: textTheme.titleSmall),
                    const SizedBox(height: 8),
                    Text(task.description, style: textTheme.bodyLarge),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),

            // Subtarefas (só aparece se a tarefa tiver alguma)
            if (task.subtasks.isNotEmpty) ...[
              _buildSubtasks(task),
              const SizedBox(height: 8),
            ],

            // Datas e estado
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.event),
                    title: const Text('Data limite'),
                    subtitle: Text(formatDate(task.dueDate)),
                  ),
                  ListTile(
                    leading: Icon(
                      task.isCompleted
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      color: task.isCompleted ? Colors.green : null,
                    ),
                    title: const Text('Estado'),
                    subtitle: Text(task.isCompleted ? 'Concluída' : 'Pendente'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.history),
                    title: const Text('Criada em'),
                    // createdAt pode ser null logo após criar (null safety)
                    subtitle: Text(
                      task.createdAt != null
                          ? formatDate(task.createdAt!)
                          : '—',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Concluir / reabrir
            FilledButton.tonalIcon(
              onPressed: () => _toggleCompleted(task),
              icon: Icon(task.isCompleted ? Icons.undo : Icons.check),
              label: Text(
                task.isCompleted
                    ? 'Marcar como pendente'
                    : 'Marcar como concluída',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
