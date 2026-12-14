import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/task.dart';
import '../providers/task_provider.dart';
import '../services/firestore_service.dart';
import '../widgets/dialogs.dart';
import '../widgets/message_view.dart';
import '../widgets/task_card.dart';
import '../widgets/weather_card.dart';
import 'add_edit_task_screen.dart';
import 'profile/profile_screen.dart';
import 'task_detail_screen.dart';

/// Ecrã principal: tempo atual, filtros e tarefas em tempo real.
class TaskListScreen extends StatelessWidget {
  const TaskListScreen({super.key});

  void _openAddForm(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AddEditTaskScreen()),
    );
  }

  void _openDetail(BuildContext context, Task task) {
    final id = task.id;
    if (id == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => TaskDetailScreen(taskId: id)),
    );
  }

  void _openProfile(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ProfileScreen()),
    );
  }

  Future<void> _toggleCompleted(BuildContext context, Task task) async {
    final provider = context.read<TaskProvider>();
    await runTaskAction(context, () => provider.toggleCompleted(task));
  }

  /// Apaga todas as concluídas de uma vez (batch write no Firestore).
  Future<void> _deleteCompleted(BuildContext context) async {
    final provider = context.read<TaskProvider>();
    final messenger = ScaffoldMessenger.of(context);

    final confirmed = await showConfirmDialog(
      context,
      title: 'Apagar concluídas?',
      message:
          'Todas as tarefas concluídas vão ser apagadas. '
          'Esta ação não pode ser desfeita.',
      confirmLabel: 'Apagar',
      isDestructive: true,
    );
    if (!confirmed || !context.mounted) return;

    try {
      final count = await provider.deleteCompletedTasks();
      final message = switch (count) {
        0 => 'Não há tarefas concluídas para apagar.',
        1 => '1 tarefa apagada.',
        _ => '$count tarefas apagadas.',
      };
      messenger.showSnackBar(SnackBar(content: Text(message)));
    } on AppException catch (e) {
      if (e.isOffline) {
        messenger.showSnackBar(SnackBar(content: Text(e.message)));
        return;
      }
      if (context.mounted) showErrorDialog(context, e.message);
    }
  }

  /// Mensagem de lista vazia adaptada ao filtro escolhido.
  String _emptyMessage(TaskFilter filter) {
    return switch (filter) {
      TaskFilter.all =>
        'Ainda não tens tarefas.\nToca em + para criar a primeira.',
      TaskFilter.pending => 'Não tens tarefas pendentes.',
      TaskFilter.completed => 'Ainda não concluíste nenhuma tarefa.',
    };
  }

  /// Botões de filtro: Todas / Pendentes / Concluídas.
  Widget _buildFilterBar(BuildContext context, TaskFilter currentFilter) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: SizedBox(
        width: double.infinity,
        child: SegmentedButton<TaskFilter>(
          segments: TaskFilter.values
              .map(
                (filter) =>
                    ButtonSegment(value: filter, label: Text(filter.label)),
              )
              .toList(),
          selected: {currentFilter},
          showSelectedIcon: false,
          onSelectionChanged: (selection) =>
              context.read<TaskProvider>().setFilter(selection.first),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // watch: o ecrã é reconstruído quando o filtro muda
    final provider = context.watch<TaskProvider>();

    // Layout responsivo: na horizontal há pouca altura, por isso o tempo
    // e os filtros ficam lado a lado em vez de um por cima do outro.
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;

    final header = isLandscape
        ? Row(
            children: [
              const Expanded(child: WeatherCard()),
              Expanded(child: _buildFilterBar(context, provider.filter)),
            ],
          )
        : Column(
            children: [
              const WeatherCard(),
              _buildFilterBar(context, provider.filter),
            ],
          );

    return Scaffold(
      appBar: AppBar(
        title: const Text('As Minhas Tarefas'),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_sweep),
            tooltip: 'Apagar concluídas',
            onPressed: () => _deleteCompleted(context),
          ),
          IconButton(
            icon: const Icon(Icons.account_circle),
            tooltip: 'Perfil',
            onPressed: () => _openProfile(context),
          ),
        ],
      ),
      // SafeArea: evita que o conteúdo fique por baixo da "ilha" do iPhone
      body: SafeArea(
        child: Column(
          children: [
            header,

            // Lista de tarefas
            Expanded(
              child: StreamBuilder<List<Task>>(
                stream: provider.tasksStream,
                builder: (context, snapshot) {
                  // Erro (ex.: sem permissão ou índice em falta)
                  if (snapshot.hasError) {
                    return MessageView(
                      icon: Icons.error_outline,
                      color: Colors.red,
                      message: FirestoreService.friendlyMessage(
                        snapshot.error!,
                      ),
                    );
                  }

                  // A carregar
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final tasks = snapshot.data ?? [];

                  // Lista vazia
                  if (tasks.isEmpty) {
                    return MessageView(
                      icon: Icons.task_alt,
                      message: _emptyMessage(provider.filter),
                    );
                  }

                  return ListView.builder(
                    // Espaço em baixo para o botão + não tapar a última tarefa
                    padding: const EdgeInsets.only(bottom: 88),
                    itemCount: tasks.length,
                    itemBuilder: (context, index) {
                      final task = tasks[index];
                      return TaskCard(
                        task: task,
                        onTap: () => _openDetail(context, task),
                        onToggleCompleted: () =>
                            _toggleCompleted(context, task),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openAddForm(context),
        tooltip: 'Nova tarefa',
        child: const Icon(Icons.add),
      ),
    );
  }
}
