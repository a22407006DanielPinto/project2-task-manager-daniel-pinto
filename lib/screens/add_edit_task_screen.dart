import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/subtask.dart';
import '../models/task.dart';
import '../providers/settings_provider.dart';
import '../providers/task_provider.dart';
import '../services/firestore_service.dart';
import '../services/image_service.dart';
import '../utils/formatters.dart';
import '../widgets/dialogs.dart';
import '../widgets/forecast_sheet.dart';
import '../widgets/image_source_sheet.dart';

/// Formulário reutilizado para criar e para editar tarefas.
class AddEditTaskScreen extends StatefulWidget {
  /// Tarefa a editar. Se for null, o ecrã funciona em modo "criar".
  final Task? task;

  const AddEditTaskScreen({super.key, this.task});

  @override
  State<AddEditTaskScreen> createState() => _AddEditTaskScreenState();
}

class _AddEditTaskScreenState extends State<AddEditTaskScreen> {
  static const int _titleMaxLength = 50;
  static const int _descriptionMaxLength = 300;
  static const int _maxSubtasks = 10;

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  final _subtaskController = TextEditingController();
  final _imageService = ImageService();

  // Estado local do formulário: só interessa a este ecrã, por isso usa
  // setState em vez de Provider.
  late TaskCategory _category;
  late TaskPriority _priority;
  late DateTime _dueDate;
  late List<Subtask> _subtasks;
  bool _isSaving = false;

  /// Imagem nova escolhida (ainda não enviada).
  File? _newImage;

  /// true se o utilizador removeu a imagem que a tarefa já tinha.
  bool _removeImage = false;

  /// Progresso do envio da imagem (0 a 1); null quando não está a enviar.
  double? _uploadProgress;

  bool get _isEditing => widget.task != null;

  /// URL da imagem atual da tarefa (se não tiver sido removida).
  String? get _existingImageUrl => _removeImage ? null : widget.task?.imageUrl;

  @override
  void initState() {
    super.initState();
    // Em modo editar, o formulário começa preenchido com os dados atuais
    final task = widget.task;
    _titleController = TextEditingController(text: task?.title ?? '');
    _descriptionController = TextEditingController(
      text: task?.description ?? '',
    );
    _category = task?.category ?? TaskCategory.personal;
    _priority = task?.priority ?? TaskPriority.medium;
    _dueDate = task?.dueDate ?? DateUtils.dateOnly(DateTime.now());
    // Cópia da lista, para só alterar a tarefa quando o utilizador guardar
    _subtasks = [...?task?.subtasks];
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _subtaskController.dispose();
    super.dispose();
  }

  String? _validateTitle(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Escreve um título.';
    if (text.length < 3) return 'O título deve ter pelo menos 3 caracteres.';
    return null;
  }

  String? _validateDescription(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Escreve uma descrição.';
    return null;
  }

  void _addSubtask() {
    final text = _subtaskController.text.trim();
    if (text.isEmpty) return;

    if (_subtasks.length >= _maxSubtasks) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Máximo de $_maxSubtasks subtarefas.')),
      );
      return;
    }

    setState(() => _subtasks.add(Subtask(title: text)));
    _subtaskController.clear();
  }

  /// Escolhe uma imagem da câmara ou da galeria.
  Future<void> _pickImage() async {
    final action = await showImageSourceSheet(context);
    final source = action?.source;
    if (source == null || !mounted) return;

    try {
      final file = await _imageService.pickImage(source);
      if (file == null) return; // o utilizador cancelou
      setState(() {
        _newImage = file;
        _removeImage = false;
      });
    } on AppException catch (e) {
      if (mounted) showErrorDialog(context, e.message);
    }
  }

  void _clearImage() {
    setState(() {
      _newImage = null;
      _removeImage = true;
    });
  }

  Future<void> _pickDueDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    // Não deixa escolher datas passadas, exceto a data original
    // de uma tarefa atrasada que esteja a ser editada.
    final firstDate = _dueDate.isBefore(today) ? _dueDate : today;

    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate,
      firstDate: firstDate,
      lastDate: DateTime(today.year + 5),
    );

    if (picked != null) {
      setState(() => _dueDate = picked);
    }
  }

  /// Mostra a previsão de 7 dias (API do tempo) e usa o dia escolhido
  /// como data limite da tarefa.
  Future<void> _suggestBestDay() async {
    final city = context.read<SettingsProvider>().city;
    final picked = await showForecastSheet(context, city);
    if (picked == null || !mounted) return;

    setState(() => _dueDate = DateUtils.dateOnly(picked));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Data limite alterada para ${formatDate(_dueDate)}.'),
      ),
    );
  }

  Future<void> _save() async {
    // 1. Validação dos campos
    if (!_formKey.currentState!.validate()) return;

    // Se ficou uma subtarefa escrita mas não adicionada, adiciona-a
    final pending = _subtaskController.text.trim();
    if (pending.isNotEmpty && _subtasks.length < _maxSubtasks) {
      _subtasks.add(Subtask(title: pending));
      _subtaskController.clear();
    }

    // 2. Ao editar, pede confirmação antes de guardar
    if (_isEditing) {
      final confirmed = await showConfirmDialog(
        context,
        title: 'Guardar alterações?',
        message: 'As alterações a esta tarefa vão ser guardadas.',
        confirmLabel: 'Guardar',
      );
      if (!confirmed || !mounted) return;
    }

    // Guarda as referências antes do await, porque depois o ecrã fecha
    final provider = context.read<TaskProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    setState(() => _isSaving = true);

    try {
      // ID da tarefa: o existente, ou um novo (é preciso para a pasta
      // da imagem no Storage: users/{uid}/tasks/{id}/image.jpg)
      final taskId = widget.task?.id ?? provider.newTaskId();

      // 3. Se há imagem nova, envia-a primeiro (com barra de progresso)
      var imageUrl = _removeImage ? null : widget.task?.imageUrl;
      var imagePath = _removeImage ? null : widget.task?.imagePath;

      final newImage = _newImage;
      if (newImage != null) {
        setState(() => _uploadProgress = 0);
        final upload = await provider.uploadTaskImage(
          taskId,
          newImage,
          onProgress: (progress) {
            if (mounted) setState(() => _uploadProgress = progress);
          },
        );
        imageUrl = upload.url;
        imagePath = upload.path;
      }

      // 4. Constrói a tarefa (mantém o estado e a data de criação)
      final task = Task(
        id: taskId,
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        category: _category,
        priority: _priority,
        dueDate: _dueDate,
        isCompleted: widget.task?.isCompleted ?? false,
        subtasks: _subtasks,
        imageUrl: imageUrl,
        imagePath: imagePath,
        createdAt: widget.task?.createdAt,
      );

      if (_isEditing) {
        await provider.updateTask(task, oldImagePath: widget.task?.imagePath);
      } else {
        await provider.addTask(task);
      }

      // 5. Sucesso: confirma ao utilizador e fecha o formulário
      messenger.showSnackBar(
        SnackBar(
          content: Text(_isEditing ? 'Tarefa atualizada.' : 'Tarefa criada.'),
        ),
      );
      // Só fecha se o utilizador ainda estiver neste ecrã
      if (mounted) navigator.pop();
    } on AppException catch (e) {
      // Sem internet: a alteração fica em fila e sincroniza depois
      if (e.isOffline) {
        messenger.showSnackBar(SnackBar(content: Text(e.message)));
        if (mounted) navigator.pop();
        return;
      }

      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _uploadProgress = null;
      });
      showErrorDialog(context, e.message);
    }
  }

  /// Secção da imagem: pré-visualização, trocar/remover e progresso.
  Widget _buildImageSection() {
    final newImage = _newImage;
    final existingUrl = _existingImageUrl;
    final hasImage = newImage != null || existingUrl != null;
    final progress = _uploadProgress;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionLabel('Imagem'),
        if (hasImage)
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: newImage != null
                    ? Image.file(
                        newImage,
                        height: 180,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      )
                    : Image.network(
                        existingUrl!,
                        height: 180,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) =>
                            const SizedBox(
                              height: 180,
                              child: Center(
                                child: Icon(Icons.broken_image, size: 48),
                              ),
                            ),
                      ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: IconButton.filledTonal(
                  icon: const Icon(Icons.close),
                  tooltip: 'Remover imagem',
                  onPressed: _isSaving ? null : _clearImage,
                ),
              ),
            ],
          ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _isSaving ? null : _pickImage,
          icon: Icon(hasImage ? Icons.swap_horiz : Icons.add_a_photo),
          label: Text(hasImage ? 'Trocar imagem' : 'Adicionar imagem'),
        ),

        // Barra de progresso durante o envio para o Storage
        if (progress != null) ...[
          const SizedBox(height: 8),
          LinearProgressIndicator(value: progress),
          const SizedBox(height: 4),
          Text(
            'A enviar imagem... ${(progress * 100).round()}%',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? 'Editar Tarefa' : 'Nova Tarefa')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Título
              TextFormField(
                controller: _titleController,
                maxLength: _titleMaxLength,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Título',
                  prefixIcon: Icon(Icons.title),
                  border: OutlineInputBorder(),
                ),
                validator: _validateTitle,
              ),
              const SizedBox(height: 8),

              // Descrição
              TextFormField(
                controller: _descriptionController,
                maxLength: _descriptionMaxLength,
                minLines: 3,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Descrição',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(),
                ),
                validator: _validateDescription,
              ),
              const SizedBox(height: 8),

              // Categoria
              const _SectionLabel('Categoria'),
              SegmentedButton<TaskCategory>(
                segments: TaskCategory.values
                    .map(
                      (category) => ButtonSegment(
                        value: category,
                        label: Text(category.label),
                      ),
                    )
                    .toList(),
                selected: {_category},
                onSelectionChanged: (selection) =>
                    setState(() => _category = selection.first),
              ),
              const SizedBox(height: 16),

              // Prioridade
              const _SectionLabel('Prioridade'),
              SegmentedButton<TaskPriority>(
                segments: TaskPriority.values
                    .map(
                      (priority) => ButtonSegment(
                        value: priority,
                        label: Text(priority.label),
                      ),
                    )
                    .toList(),
                selected: {_priority},
                onSelectionChanged: (selection) =>
                    setState(() => _priority = selection.first),
              ),
              const SizedBox(height: 16),

              // Data limite (calendário ou sugestão pela previsão do tempo)
              const _SectionLabel('Data limite'),
              OutlinedButton.icon(
                onPressed: _isSaving ? null : _pickDueDate,
                icon: const Icon(Icons.calendar_today),
                label: Text(formatDate(_dueDate)),
              ),
              const SizedBox(height: 4),
              TextButton.icon(
                onPressed: _isSaving ? null : _suggestBestDay,
                icon: const Icon(Icons.wb_sunny_outlined),
                label: const Text('Sugerir melhor dia (previsão do tempo)'),
              ),
              const SizedBox(height: 16),

              // Imagem (câmara / galeria)
              _buildImageSection(),
              const SizedBox(height: 16),

              // Subtarefas
              _SectionLabel('Subtarefas (${_subtasks.length}/$_maxSubtasks)'),
              for (var i = 0; i < _subtasks.length; i++)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: Icon(
                    _subtasks[i].isDone
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    size: 20,
                  ),
                  title: Text(_subtasks[i].title),
                  trailing: IconButton(
                    icon: const Icon(Icons.close),
                    tooltip: 'Remover subtarefa',
                    onPressed: _isSaving
                        ? null
                        : () => setState(() => _subtasks.removeAt(i)),
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _subtaskController,
                      maxLength: 50,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        hintText: 'Nova subtarefa',
                        border: OutlineInputBorder(),
                        isDense: true,
                        counterText: '',
                      ),
                      onSubmitted: (_) => _addSubtask(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    icon: const Icon(Icons.add),
                    tooltip: 'Adicionar subtarefa',
                    onPressed: _isSaving ? null : _addSubtask,
                  ),
                ],
              ),
              const SizedBox(height: 32),

              // Ações: Cancelar / Guardar
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isSaving
                          ? null
                          : () => Navigator.pop(context),
                      child: const Text('Cancelar'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: _isSaving ? null : _save,
                      child: _isSaving
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(_isEditing ? 'Guardar' : 'Criar'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pequeno título por cima de cada grupo de opções do formulário.
class _SectionLabel extends StatelessWidget {
  final String text;

  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text, style: Theme.of(context).textTheme.titleSmall),
    );
  }
}
