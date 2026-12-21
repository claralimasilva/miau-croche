// ignore_for_file: deprecated_member_use, prefer_const_constructors

import 'package:flutter/material.dart';

import '../../domain/models.dart';

class RecipesScreen extends StatefulWidget {
  const RecipesScreen({
    required this.recipes,
    required this.onAdd,
    required this.onOpen,
    required this.onEdit,
    required this.onDelete,
    required this.onFavorite,
    super.key,
  });

  final List<CrochetRecipe> recipes;
  final VoidCallback onAdd;
  final ValueChanged<CrochetRecipe> onOpen;
  final ValueChanged<CrochetRecipe> onEdit;
  final ValueChanged<String> onDelete;
  final ValueChanged<CrochetRecipe> onFavorite;

  @override
  State<RecipesScreen> createState() => _RecipesScreenState();
}

class _RecipesScreenState extends State<RecipesScreen> {
  String query = '';
  bool favoritesOnly = false;

  @override
  Widget build(BuildContext context) {
    final filtered =
        widget.recipes.where((recipe) {
          final matchesText =
              recipe.title.toLowerCase().contains(query.toLowerCase()) ||
              recipe.description.toLowerCase().contains(query.toLowerCase()) ||
              recipe.materials.any(
                (item) => item.toLowerCase().contains(query.toLowerCase()),
              );
          return matchesText && (!favoritesOnly || recipe.isFavorite);
        }).toList()..sort((a, b) {
          if (a.isFavorite != b.isFavorite) return a.isFavorite ? -1 : 1;
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
        });

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Biblioteca de receitas',
          style: TextStyle(
            fontFamily: 'Quicksand',
            fontSize: 23,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 5),
        const Text('Guarde materiais, medidas e instruções das suas peças.'),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: widget.onAdd,
          icon: const Icon(Icons.add),
          label: const Text('Nova receita'),
        ),
        const SizedBox(height: 12),
        TextField(
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'Pesquisar receitas e materiais',
          ),
          onChanged: (value) => setState(() => query = value),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Mostrar apenas favoritas'),
          value: favoritesOnly,
          onChanged: (value) => setState(() => favoritesOnly = value),
        ),
        if (filtered.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                children: [
                  Icon(
                    Icons.menu_book_outlined,
                    color: Theme.of(context).colorScheme.primary,
                    size: 42,
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Nenhuma receita encontrada',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Adicione uma receita ou ajuste a pesquisa.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          )
        else
          ...filtered.map(
            (recipe) => Card(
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
                    Icons.menu_book_outlined,
                    color: Theme.of(context).colorScheme.onPrimaryContainer,
                  ),
                ),
                title: Text(
                  recipe.title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  [
                    if (recipe.yarn.isNotEmpty) recipe.yarn,
                    if (recipe.hook.isNotEmpty) 'Agulha ${recipe.hook}',
                    '${recipe.instructions.length} etapas',
                  ].join(' • '),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: recipe.isFavorite
                          ? 'Remover dos favoritos'
                          : 'Favoritar',
                      icon: Icon(
                        recipe.isFavorite
                            ? Icons.favorite
                            : Icons.favorite_border,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      onPressed: () => widget.onFavorite(recipe),
                    ),
                    PopupMenuButton<String>(
                      onSelected: (value) {
                        if (value == 'edit') widget.onEdit(recipe);
                        if (value == 'delete') widget.onDelete(recipe.id);
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: Text('Editar')),
                        PopupMenuItem(value: 'delete', child: Text('Excluir')),
                      ],
                    ),
                  ],
                ),
                onTap: () => widget.onOpen(recipe),
              ),
            ),
          ),
      ],
    );
  }
}
