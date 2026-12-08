// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../widgets.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    required this.stitches,
    required this.rows,
    required this.timeLabel,
    required this.projectCount,
    required this.recipeCount,
    required this.onOpenCounter,
    required this.onOpenProjects,
    required this.onOpenRecipes,
    super.key,
  });

  final int stitches;
  final int rows;
  final String timeLabel;
  final int projectCount;
  final int recipeCount;
  final VoidCallback onOpenCounter;
  final VoidCallback onOpenProjects;
  final VoidCallback onOpenRecipes;

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFFE6EF), Color(0xFFFFF3F7)],
              ),
              borderRadius: BorderRadius.circular(26),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Um ponto de cada vez.',
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Seu cantinho para organizar e acompanhar o crochê.',
                  style: TextStyle(color: AppColors.ink),
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: onOpenCounter,
                  icon: const Icon(Icons.add),
                  label: const Text('Abrir contador'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.pink,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: StatCard(
                  title: 'Pontos',
                  value: '$stitches',
                  icon: Icons.grid_4x4_rounded,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StatCard(
                  title: 'Carreiras',
                  value: '$rows',
                  icon: Icons.layers_outlined,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          StatCard(
            title: 'Tempo total de crochê',
            value: timeLabel,
            icon: Icons.timer_outlined,
          ),
          const SizedBox(height: 20),
          const Text(
            'Seu espaço de criação',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 10),
          _QuickLink(
            icon: Icons.work_outline_rounded,
            title: 'Projetos',
            subtitle: '$projectCount cadastrados',
            onTap: onOpenProjects,
          ),
          _QuickLink(
            icon: Icons.menu_book_outlined,
            title: 'Receitas',
            subtitle: '$recipeCount salvas',
            onTap: onOpenRecipes,
          ),
        ],
      );
}

class _QuickLink extends StatelessWidget {
  const _QuickLink({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          leading: Icon(icon, color: AppColors.pink),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(subtitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap,
        ),
      );
}
