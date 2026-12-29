// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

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
    this.activeProjectName,
    this.hasActiveSession = false,
    this.isRunning = false,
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
  final String? activeProjectName;
  final bool hasActiveSession;
  final bool isRunning;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final resumeLabel = hasActiveSession
        ? (isRunning ? 'Sessão em andamento' : 'Sessão pausada')
        : (activeProjectName != null ? 'Retomar projeto' : 'Continuar crochê');
    final resumeButton = activeProjectName != null || hasActiveSession
        ? 'Retomar contador'
        : 'Abrir contador';

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Um ponto de cada vez.',
          style: TextStyle(
            fontFamily: 'Quicksand',
            fontSize: 21,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 12),
        Card(
          color: colors.primaryContainer,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      hasActiveSession
                          ? (isRunning
                                ? Icons.timer_rounded
                                : Icons.pause_circle_outline_rounded)
                          : Icons.play_circle_outline_rounded,
                      color: colors.onPrimaryContainer,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            resumeLabel,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: colors.onPrimaryContainer,
                            ),
                          ),
                          if (activeProjectName != null)
                            Text(
                              activeProjectName!,
                              style: TextStyle(
                                fontFamily: 'Quicksand',
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: colors.onPrimaryContainer,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: onOpenCounter,
                  icon: const Icon(Icons.arrow_forward_rounded),
                  label: Text(resumeButton),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final textScale = MediaQuery.textScalerOf(context).scale(1);
                final stacked = constraints.maxWidth < 290 || textScale > 1.45;
                final items = [
                  _CompactStat(
                    label: 'Pontos',
                    value: '$stitches',
                    icon: Icons.grid_4x4_rounded,
                  ),
                  _CompactStat(
                    label: 'Carreiras',
                    value: '$rows',
                    icon: Icons.layers_outlined,
                  ),
                  _CompactStat(
                    label: 'Tempo',
                    value: timeLabel,
                    icon: Icons.timer_outlined,
                  ),
                ];
                if (stacked) {
                  return Column(
                    children: [
                      for (var i = 0; i < items.length; i++) ...[
                        if (i > 0) const Divider(height: 16),
                        items[i],
                      ],
                    ],
                  );
                }
                return IntrinsicHeight(
                  child: Row(
                    children: [
                      Expanded(child: items[0]),
                      const VerticalDivider(width: 16),
                      Expanded(child: items[1]),
                      const VerticalDivider(width: 16),
                      Expanded(child: items[2]),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              _QuickLinkTile(
                icon: Icons.work_outline_rounded,
                title: 'Projetos',
                subtitle: '$projectCount cadastrados',
                onTap: onOpenProjects,
              ),
              const Divider(height: 1, indent: 56),
              _QuickLinkTile(
                icon: Icons.menu_book_outlined,
                title: 'Receitas',
                subtitle: '$recipeCount salvas',
                onTap: onOpenRecipes,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CompactStat extends StatelessWidget {
  const _CompactStat({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: colors.primary),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: const TextStyle(
              fontFamily: 'Quicksand',
              fontSize: 18,
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
            maxLines: 1,
          ),
        ),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}

class _QuickLinkTile extends StatelessWidget {
  const _QuickLinkTile({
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
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
    subtitle: Text(subtitle),
    trailing: const Icon(Icons.chevron_right),
    onTap: onTap,
  );
}
