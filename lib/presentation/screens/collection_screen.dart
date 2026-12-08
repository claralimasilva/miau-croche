// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

class CollectionItem {
  const CollectionItem({required this.id, required this.label});
  final String id;
  final String label;
}

class CollectionScreen extends StatelessWidget {
  const CollectionScreen({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.items,
    required this.onAdd,
    required this.onDelete,
    super.key,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final List<CollectionItem> items;
  final VoidCallback onAdd;
  final ValueChanged<String> onDelete;

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(subtitle, style: const TextStyle(color: Colors.black54)),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add),
            label: const Text('Adicionar'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.pink,
              foregroundColor: Colors.white,
            ),
          ),
          const SizedBox(height: 12),
          if (items.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 35,
                  horizontal: 20,
                ),
                child: Column(
                  children: [
                    Icon(icon, size: 38, color: AppColors.pink),
                    const SizedBox(height: 10),
                    const Text(
                      'Ainda não há itens por aqui.',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Use o botão acima para adicionar o primeiro.',
                      style: TextStyle(color: Colors.black54),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          else
            ...items.map(
              (item) => Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppColors.palePink,
                    child: Icon(icon, color: AppColors.pink),
                  ),
                  title: Text(
                    item.label,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  trailing: IconButton(
                    tooltip: 'Excluir',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => onDelete(item.id),
                  ),
                ),
              ),
            ),
        ],
      );
}
