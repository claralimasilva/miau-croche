// ignore_for_file: deprecated_member_use, prefer_const_constructors, unnecessary_const

import 'package:flutter/material.dart';

import '../../domain/models.dart';

class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({
    required this.projects,
    required this.recipes,
    required this.onAdd,
    required this.onOpen,
    required this.onEdit,
    required this.onWidget,
    required this.onCounter,
    required this.onReference,
    required this.onDelete,
    super.key,
  });

  final List<CrochetProject> projects;
  final List<CrochetRecipe> recipes;
  final VoidCallback onAdd;
  final ValueChanged<CrochetProject> onOpen;
  final ValueChanged<CrochetProject> onEdit;
  final ValueChanged<CrochetProject>? onWidget;
  final ValueChanged<CrochetProject> onCounter;
  final ValueChanged<String> onReference;
  final ValueChanged<String> onDelete;

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  String query = '';
  String status = 'Todos';

  @override
  Widget build(BuildContext context) {
    final filtered = widget.projects.where((project) {
      final matchesText =
          project.name.toLowerCase().contains(query.toLowerCase()) ||
          project.description.toLowerCase().contains(query.toLowerCase());
      final matchesStatus = status == 'Todos' || project.status == status;
      return matchesText && matchesStatus;
    }).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Seus projetos',
          style: TextStyle(
            fontFamily: 'Quicksand',
            fontSize: 23,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 5),
        const Text('Organize suas peças e acompanhe cada etapa.'),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: widget.onAdd,
          icon: const Icon(Icons.add),
          label: const Text('Novo projeto'),
        ),
        const SizedBox(height: 12),
        TextField(
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'Pesquisar projetos',
          ),
          onChanged: (value) => setState(() => query = value),
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          initialValue: status,
          decoration: const InputDecoration(labelText: 'Filtrar por status'),
          items:
              const [
                    'Todos',
                    'Não iniciado',
                    'Em andamento',
                    'Concluído',
                    'Pausado',
                  ]
                  .map(
                    (value) =>
                        DropdownMenuItem(value: value, child: Text(value)),
                  )
                  .toList(),
          onChanged: (value) => setState(() => status = value ?? 'Todos'),
        ),
        const SizedBox(height: 12),
        if (filtered.isEmpty)
          _EmptyState(onAdd: widget.onAdd)
        else
          ...filtered.map((project) {
            CrochetRecipe? recipe;
            for (final item in widget.recipes) {
              if (item.id == project.recipeId) {
                recipe = item;
                break;
              }
            }
            return Card(
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                leading: CircleAvatar(
                  backgroundColor: Theme.of(
                    context,
                  ).colorScheme.primaryContainer,
                  child: Icon(
                    Icons.shopping_bag_outlined,
                    color: Theme.of(context).colorScheme.onPrimaryContainer,
                  ),
                ),
                title: Text(
                  project.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  [
                    project.status,
                    if (recipe != null) 'Receita: ${recipe.title}',
                    if (project.targetDate != null)
                      'Prazo: ${_dateLabel(project.targetDate!)}',
                  ].join(' • '),
                ),
                isThreeLine: project.description.isNotEmpty,
                trailing: PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'edit') widget.onEdit(project);
                    if (value == 'widget') widget.onWidget?.call(project);
                    if (value == 'counter') widget.onCounter(project);
                    if (value == 'video') widget.onReference(project.videoUrl!);
                    if (value == 'pdf') widget.onReference(project.pdfPath!);
                    if (value == 'delete') widget.onDelete(project.id);
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'counter',
                      child: Text('Abrir contador'),
                    ),
                    if (widget.onWidget != null)
                      const PopupMenuItem(
                        value: 'widget',
                        child: Text('Usar no widget'),
                      ),
                    if (project.videoUrl != null)
                      const PopupMenuItem(
                        value: 'video',
                        child: Text('Abrir vídeo'),
                      ),
                    if (project.pdfPath != null)
                      const PopupMenuItem(
                        value: 'pdf',
                        child: Text('Abrir PDF'),
                      ),
                    const PopupMenuItem(value: 'edit', child: Text('Editar')),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Text('Excluir'),
                    ),
                  ],
                ),
                onTap: () => widget.onOpen(project),
              ),
            );
          }),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onAdd});
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        children: [
          Icon(
            Icons.yard_outlined,
            color: Theme.of(context).colorScheme.primary,
            size: 42,
          ),
          const SizedBox(height: 10),
          const Text(
            'Nenhum projeto encontrado',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 5),
          const Text(
            'Adicione um projeto ou ajuste a pesquisa.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          TextButton(onPressed: onAdd, child: const Text('Criar projeto')),
        ],
      ),
    ),
  );
}

String _dateLabel(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
