// ignore_for_file: deprecated_member_use

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../core/theme/app_theme.dart';
import '../data/crochet_repository.dart';
import '../domain/models.dart';
import 'app_state.dart';
import 'screens/counter_screen.dart';
import 'screens/home_screen.dart';
import 'screens/history_screen.dart';
import 'screens/projects_screen.dart';
import 'screens/recipes_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({required this.repository, super.key});
  final CrochetRepository repository;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late final CrochetAppState _state;
  int _tab = 0;
  String? _selectedCounterId;

  @override
  void initState() {
    super.initState();
    _state = CrochetAppState(widget.repository)..addListener(_refresh);
    _state.load();
  }

  void _refresh() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _state
      ..removeListener(_refresh)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const titles = ['Início', 'Contador', 'Projetos', 'Histórico', 'Receitas'];
    final selectedCounterId = _state.counters.isEmpty
        ? ''
        : (_selectedCounterId != null && _state.counters.any((item) => item.id == _selectedCounterId)
            ? _selectedCounterId!
            : _state.counters.first.id);
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.palePink,
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Icon(Icons.pets_rounded, color: AppColors.pink),
            ),
            const SizedBox(width: 10),
            Text(titles[_tab], style: const TextStyle(fontWeight: FontWeight.w800)),
          ],
        ),
      ),
      body: !_state.isLoaded
          ? const Center(child: CircularProgressIndicator())
          : IndexedStack(
              index: _tab,
              children: [
                HomeScreen(
                  stitches: _state.stitches,
                  rows: _state.rows,
                  timeLabel: _state.formatDuration(_state.totalTrackedSeconds),
                  projectCount: _state.projects.length,
                  recipeCount: _state.recipes.length,
                  onOpenCounter: () => setState(() => _tab = 1),
                  onOpenProjects: () => setState(() => _tab = 2),
                  onOpenRecipes: () => setState(() => _tab = 4),
                ),
                CounterScreen(
                  counters: _state.counters,
                  selectedCounterId: selectedCounterId,
                  projects: _state.projects,
                  timeLabel: _state.timeLabel,
                  isRunning: _state.isRunning,
                  hasActiveSession: _state.activeSession != null,
                  onFinishTimer: _state.finishSession,
                  onSelectCounter: (id) => setState(() => _selectedCounterId = id),
                  onAddCounter: _createCounter,
                  onIncrementStitch: () => _state.adjustCounter(selectedCounterId, stitchesDelta: 1),
                  onDecrementStitch: () => _state.adjustCounter(selectedCounterId, stitchesDelta: -1),
                  onIncrementRow: () => _state.adjustCounter(selectedCounterId, rowsDelta: 1),
                  onDecrementRow: () => _state.adjustCounter(selectedCounterId, rowsDelta: -1),
                  onUndo: () => _state.undoCounter(selectedCounterId),
                  onToggleTimer: () => _state.toggleTimer(
                    projectId: _state.counters.firstWhere((item) => item.id == selectedCounterId).projectId,
                  ),
                  onReset: () => _state.resetCounter(selectedCounterId),
                ),
                ProjectsScreen(
                  projects: _state.projects,
                  recipes: _state.recipes,
                  onAdd: () => _editProject(),
                  onEdit: _editProject,
                  onDelete: (id) => _confirmDelete(
                    title: 'Excluir projeto?',
                    message: 'O projeto será removido permanentemente.',
                    onConfirm: () => _state.removeProject(id),
                  ),
                ),
                HistoryScreen(
                  projects: _state.projects,
                  sessions: _state.sessions,
                  activeSession: _state.activeSession,
                  totalSeconds: _state.totalTrackedSeconds,
                  formatDuration: _state.formatDuration,
                  onStart: (projectId) => _state.startSession(projectId: projectId),
                  onPause: _state.pauseSession,
                  onResume: _state.resumeSession,
                  onFinish: _state.finishSession,
                ),
                RecipesScreen(
                  recipes: _state.recipes,
                  onAdd: () => _editRecipe(),
                  onEdit: _editRecipe,
                  onDelete: (id) => _confirmDelete(
                    title: 'Excluir receita?',
                    message: 'Projetos vinculados perderão essa associação.',
                    onConfirm: () => _state.removeRecipe(id),
                  ),
                  onFavorite: _state.toggleRecipeFavorite,
                ),
              ],
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (value) => setState(() => _tab = value),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Início'),
          NavigationDestination(icon: Icon(Icons.plus_one_rounded), label: 'Contador'),
          NavigationDestination(icon: Icon(Icons.work_outline_rounded), label: 'Projetos'),
          NavigationDestination(icon: Icon(Icons.history_rounded), label: 'Histórico'),
          NavigationDestination(icon: Icon(Icons.menu_book_outlined), label: 'Receitas'),
        ],
      ),
    );
  }

  Future<void> _createCounter() async {
    final name = TextEditingController();
    final targetStitches = TextEditingController();
    final targetRows = TextEditingController();
    String? projectId;
    final formKey = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Novo contador'),
          content: SizedBox(
            width: 420,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  TextFormField(
                    controller: name,
                    autofocus: true,
                    decoration: const InputDecoration(labelText: 'Nome da etapa ou peça *'),
                    validator: (value) => value == null || value.trim().isEmpty ? 'Informe um nome.' : null,
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String?>(
                    value: projectId,
                    decoration: const InputDecoration(labelText: 'Projeto'),
                    items: [
                      const DropdownMenuItem<String?>(value: null, child: Text('Sem projeto')),
                      ..._state.projects.map((project) => DropdownMenuItem<String?>(value: project.id, child: Text(project.name))),
                    ],
                    onChanged: (value) => setDialogState(() => projectId = value),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(controller: targetStitches, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Meta de pontos (opcional)')),
                  const SizedBox(height: 10),
                  TextFormField(controller: targetRows, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Meta de carreiras (opcional)')),
                ]),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () { if (formKey.currentState!.validate()) {
                  Navigator.pop(dialogContext, true);
                } }, child: const Text('Criar contador')),
          ],
        ),
      ),
    );
    if (saved == true && mounted) {
      final counter = CrochetCounter(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        name: name.text.trim(),
        projectId: projectId,
        targetStitches: int.tryParse(targetStitches.text),
        targetRows: int.tryParse(targetRows.text),
      );
      await _state.addCounter(counter);
      setState(() => _selectedCounterId = counter.id);
    }
    name.dispose();
    targetStitches.dispose();
    targetRows.dispose();
  }

  Future<void> _confirmDelete({
    required String title,
    required String message,
    required Future<void> Function() onConfirm,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Excluir')),
        ],
      ),
    );
    if (confirmed == true) {
      await onConfirm();
    }
  }


  Future<void> _pickPhoto(
    TextEditingController controller,
    StateSetter updateDialog,
  ) async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (picked == null) {
        return;
      }
      final appDirectory = await getApplicationDocumentsDirectory();
      final photoDirectory = Directory(
        p.join(appDirectory.path, 'miau_croche', 'images'),
      );
      await photoDirectory.create(recursive: true);
      final extension = p.extension(picked.path).isEmpty
          ? '.jpg'
          : p.extension(picked.path);
      final destination = File(
        p.join(
          photoDirectory.path,
          '${DateTime.now().microsecondsSinceEpoch}$extension',
        ),
      );
      await File(picked.path).copy(destination.path);
      final references = _lines(controller.text)..add(destination.path);
      controller.text = references.join('\n');
      updateDialog(() {});
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível adicionar a foto: $error')),
        );
      }
    }
  }

  Future<void> _editProject([CrochetProject? existing]) async {
    final name = TextEditingController(text: existing?.name ?? '');
    final description = TextEditingController(text: existing?.description ?? '');
    final images = TextEditingController(text: existing?.imagePaths.join('\n') ?? '');
    var status = existing?.status ?? 'Em andamento';
    var recipeId = existing?.recipeId;
    var startedAt = existing?.startedAt;
    var targetDate = existing?.targetDate;
    final formKey = GlobalKey<FormState>();

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Novo projeto' : 'Editar projeto'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: name,
                      autofocus: true,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(labelText: 'Nome do projeto *'),
                      validator: (value) => value == null || value.trim().isEmpty ? 'Informe um nome.' : null,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: description,
                      minLines: 2,
                      maxLines: 4,
                      decoration: const InputDecoration(labelText: 'Descrição'),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      value: status,
                      decoration: const InputDecoration(labelText: 'Status'),
                      items: const ['Não iniciado', 'Em andamento', 'Pausado', 'Concluído']
                          .map((value) => DropdownMenuItem(value: value, child: Text(value))).toList(),
                      onChanged: (value) => setDialogState(() => status = value ?? status),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String?>(
                      value: recipeId,
                      decoration: const InputDecoration(labelText: 'Receita vinculada'),
                      items: [
                        const DropdownMenuItem<String?>(value: null, child: Text('Sem receita')),
                        ..._state.recipes.map((recipe) => DropdownMenuItem<String?>(
                              value: recipe.id,
                              child: Text(recipe.title, overflow: TextOverflow.ellipsis),
                            )),
                      ],
                      onChanged: (value) => setDialogState(() => recipeId = value),
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            icon: const Icon(Icons.calendar_today_outlined),
                            label: Text(startedAt == null ? 'Data de início' : 'Início: ${_dateLabel(startedAt!)}'),
                            onPressed: () async {
                              final date = await showDatePicker(
                                context: context,
                                initialDate: startedAt ?? DateTime.now(),
                                firstDate: DateTime(2000),
                                lastDate: DateTime(2100),
                              );
                              if (date != null) {
                                setDialogState(() => startedAt = date);
                              }
                            },
                          ),
                          OutlinedButton.icon(
                            icon: const Icon(Icons.event_outlined),
                            label: Text(targetDate == null ? 'Prazo' : 'Prazo: ${_dateLabel(targetDate!)}'),
                            onPressed: () async {
                              final date = await showDatePicker(
                                context: context,
                                initialDate: targetDate ?? DateTime.now(),
                                firstDate: DateTime(2000),
                                lastDate: DateTime(2100),
                              );
                              if (date != null) {
                                setDialogState(() => targetDate = date);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: () => _pickPhoto(images, setDialogState),
                        icon: const Icon(Icons.add_photo_alternate_outlined),
                        label: const Text('Adicionar foto da galeria'),
                      ),
                    ),
                    TextFormField(
                      controller: images,
                      minLines: 2,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Fotos adicionadas (ou URLs)',
                        helperText: 'Uma referência por linha. Fotos da galeria ficam salvas no app.',
                        prefixIcon: Icon(Icons.photo_library_outlined),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(dialogContext, true);
                }
              },
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );

    if (result == true && mounted) {
      final now = DateTime.now();
      await _state.saveProject(CrochetProject(
        id: existing?.id ?? now.microsecondsSinceEpoch.toString(),
        name: name.text.trim(),
        createdAt: existing?.createdAt ?? now,
        description: description.text.trim(),
        recipeId: recipeId,
        status: status,
        startedAt: startedAt,
        targetDate: targetDate,
        completedAt: status == 'Concluído' ? (existing?.completedAt ?? now) : null,
        imagePaths: _lines(images.text),
      ));
    }
    name.dispose();
    description.dispose();
    images.dispose();
  }

  Future<void> _editRecipe([CrochetRecipe? existing]) async {
    final title = TextEditingController(text: existing?.title ?? '');
    final description = TextEditingController(text: existing?.description ?? '');
    final materials = TextEditingController(text: existing?.materials.join('\n') ?? '');
    final yarn = TextEditingController(text: existing?.yarn ?? '');
    final yarnQuantity = TextEditingController(text: existing?.yarnQuantity ?? '');
    final hook = TextEditingController(text: existing?.hook ?? '');
    final gauge = TextEditingController(text: existing?.gauge ?? '');
    final instructions = TextEditingController(text: existing?.instructions.join('\n') ?? '');
    final images = TextEditingController(text: existing?.imagePaths.join('\n') ?? '');
    var favorite = existing?.isFavorite ?? false;
    final formKey = GlobalKey<FormState>();

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Nova receita' : 'Editar receita'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: title,
                      autofocus: true,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(labelText: 'Título da receita *'),
                      validator: (value) => value == null || value.trim().isEmpty ? 'Informe um título.' : null,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(controller: description, minLines: 2, maxLines: 3, decoration: const InputDecoration(labelText: 'Descrição')),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: materials,
                      minLines: 2,
                      maxLines: 5,
                      decoration: const InputDecoration(labelText: 'Materiais', helperText: 'Um material por linha.'),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(controller: yarn, decoration: const InputDecoration(labelText: 'Tipo / nome do fio')),
                    const SizedBox(height: 10),
                    TextFormField(controller: yarnQuantity, decoration: const InputDecoration(labelText: 'Quantidade de fio (ex.: 2 novelos de 100 g)')),
                    const SizedBox(height: 10),
                    TextFormField(controller: hook, decoration: const InputDecoration(labelText: 'Agulha (ex.: 4 mm)')),
                    const SizedBox(height: 10),
                    TextFormField(controller: gauge, decoration: const InputDecoration(labelText: 'Amostra / tensão (ex.: 10 x 10 cm = 18 pb x 20 carr.)')),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: instructions,
                      minLines: 4,
                      maxLines: 10,
                      decoration: const InputDecoration(labelText: 'Instruções por etapas', helperText: 'Uma etapa por linha.'),
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: () => _pickPhoto(images, setDialogState),
                        icon: const Icon(Icons.add_photo_alternate_outlined),
                        label: const Text('Adicionar imagem da galeria'),
                      ),
                    ),
                    TextFormField(
                      controller: images,
                      minLines: 2,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Imagens adicionadas (ou URLs)',
                        helperText: 'Uma referência por linha. Imagens da galeria ficam salvas no app.',
                      ),
                    ),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: favorite,
                      activeColor: AppColors.pink,
                      title: const Text('Adicionar aos favoritos'),
                      onChanged: (value) => setDialogState(() => favorite = value ?? false),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(dialogContext, true);
                }
              },
              child: const Text('Salvar receita'),
            ),
          ],
        ),
      ),
    );

    if (result == true && mounted) {
      await _state.saveRecipe(CrochetRecipe(
        id: existing?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
        title: title.text.trim(),
        description: description.text.trim(),
        materials: _lines(materials.text),
        yarn: yarn.text.trim(),
        yarnQuantity: yarnQuantity.text.trim(),
        hook: hook.text.trim(),
        gauge: gauge.text.trim(),
        instructions: _lines(instructions.text),
        imagePaths: _lines(images.text),
        isFavorite: favorite,
      ));
    }
    for (final controller in [title, description, materials, yarn, yarnQuantity, hook, gauge, instructions, images]) {
      controller.dispose();
    }
  }
}

List<String> _lines(String value) => value
    .split('\n')
    .map((line) => line.trim())
    .where((line) => line.isNotEmpty)
    .toList();

String _dateLabel(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
