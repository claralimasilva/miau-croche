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
        Row(
          children: [
            const Expanded(
              child: Text(
                'Biblioteca de receitas',
                style: TextStyle(
                  fontFamily: 'Quicksand',
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: widget.onAdd,
              icon: const Icon(Icons.add),
              label: const Text('Nova receita'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Pesquisar receitas e materiais',
                ),
                onChanged: (value) => setState(() => query = value),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              isSelected: favoritesOnly,
              tooltip: favoritesOnly
                  ? 'Mostrar todas as receitas'
                  : 'Mostrar apenas favoritas',
              style: IconButton.styleFrom(
                backgroundColor: favoritesOnly
                    ? Theme.of(context).colorScheme.primaryContainer
                    : Theme.of(context).colorScheme.surfaceContainerHighest,
                foregroundColor: favoritesOnly
                    ? Theme.of(context).colorScheme.onPrimaryContainer
                    : Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              icon: Icon(
                favoritesOnly ? Icons.favorite : Icons.favorite_border,
              ),
              onPressed: () => setState(() => favoritesOnly = !favoritesOnly),
            ),
          ],
        ),
        const SizedBox(height: 12),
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
          ...filtered.map((recipe) {
            final colors = Theme.of(context).colorScheme;
            final steps = recipe.instructions.length;
            return Card(
              child: InkWell(
                borderRadius: BorderRadius.circular(22),
                onTap: () => widget.onOpen(recipe),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      CircleAvatar(
                        backgroundColor: colors.primaryContainer,
                        child: Icon(
                          Icons.menu_book_outlined,
                          color: colors.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              recipe.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (recipe.yarn.isNotEmpty ||
                                recipe.hook.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 10,
                                runSpacing: 2,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  if (recipe.yarn.isNotEmpty)
                                    Text(
                                      recipe.yarn,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: colors.onSurface,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  if (recipe.hook.isNotEmpty)
                                    Text(
                                      'Agulha ${recipe.hook}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: colors.onSurfaceVariant,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 3),
                            Text(
                              '$steps ${steps == 1 ? 'etapa' : 'etapas'}',
                              style: TextStyle(
                                fontSize: 12,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: recipe.isFavorite
                            ? 'Remover dos favoritos'
                            : 'Favoritar',
                        icon: Icon(
                          recipe.isFavorite
                              ? Icons.favorite
                              : Icons.favorite_border,
                          color: colors.primary,
                        ),
                        onPressed: () => widget.onFavorite(recipe),
                      ),
                      PopupMenuButton<String>(
                        tooltip: 'Mais opções',
                        onSelected: (value) {
                          if (value == 'edit') widget.onEdit(recipe);
                          if (value == 'delete') widget.onDelete(recipe.id);
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'edit', child: Text('Editar')),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text('Excluir'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }
}
