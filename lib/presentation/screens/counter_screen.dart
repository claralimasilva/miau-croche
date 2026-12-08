// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/models.dart';
import '../widgets.dart';

class CounterScreen extends StatelessWidget {
  const CounterScreen({
    required this.counters,
    required this.selectedCounterId,
    required this.projects,
    required this.timeLabel,
    required this.isRunning,
    required this.hasActiveSession,
    required this.onFinishTimer,
    required this.onSelectCounter,
    required this.onAddCounter,
    required this.onIncrementStitch,
    required this.onDecrementStitch,
    required this.onIncrementRow,
    required this.onDecrementRow,
    required this.onUndo,
    required this.onToggleTimer,
    required this.onReset,
    super.key,
  });

  final List<CrochetCounter> counters;
  final String selectedCounterId;
  final List<CrochetProject> projects;
  final String timeLabel;
  final bool isRunning;
  final bool hasActiveSession;
  final VoidCallback onFinishTimer;
  final ValueChanged<String> onSelectCounter;
  final VoidCallback onAddCounter;
  final VoidCallback onIncrementStitch;
  final VoidCallback onDecrementStitch;
  final VoidCallback onIncrementRow;
  final VoidCallback onDecrementRow;
  final VoidCallback onUndo;
  final VoidCallback onToggleTimer;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final selected = counters.firstWhere(
      (counter) => counter.id == selectedCounterId,
      orElse: () => counters.first,
    );
    final project = _projectFor(projects, selected.projectId);
    final stitchProgress = selected.targetStitches == null || selected.targetStitches == 0
        ? null
        : (selected.stitches / selected.targetStitches!).clamp(0.0, 1.0).toDouble();
    final rowProgress = selected.targetRows == null || selected.targetRows == 0
        ? null
        : (selected.rows / selected.targetRows!).clamp(0.0, 1.0).toDouble();

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text('Contadores de crochê', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.ink)),
        const SizedBox(height: 6),
        const Text('Crie contadores independentes para cada peça ou etapa.'),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            child: DropdownButtonFormField<String>(
              value: selected.id,
              decoration: const InputDecoration(labelText: 'Contador'),
              items: counters.map((counter) {
                final owner = _projectFor(projects, counter.projectId);
                return DropdownMenuItem(value: counter.id, child: Text(owner == null ? counter.name : '${counter.name} • ${owner.name}', overflow: TextOverflow.ellipsis));
              }).toList(),
              onChanged: (value) { if (value != null) onSelectCounter(value); },
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filledTonal(onPressed: onAddCounter, icon: const Icon(Icons.add), tooltip: 'Novo contador'),
        ]),
        if (project != null) Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text('Projeto: ${project.name}', style: const TextStyle(color: AppColors.pink, fontWeight: FontWeight.w700)),
        ),
        const SizedBox(height: 16),
        CounterCard(
          title: 'Pontos',
          value: selected.stitches,
          icon: Icons.grid_4x4_rounded,
          onIncrement: onIncrementStitch,
          onDecrement: onDecrementStitch,
        ),
        if (stitchProgress != null) _GoalProgress(label: 'Meta de pontos', value: selected.stitches, target: selected.targetStitches!, progress: stitchProgress),
        const SizedBox(height: 14),
        CounterCard(
          title: 'Carreiras',
          value: selected.rows,
          icon: Icons.layers_outlined,
          onIncrement: onIncrementRow,
          onDecrement: onDecrementRow,
        ),
        if (rowProgress != null) _GoalProgress(label: 'Meta de carreiras', value: selected.rows, target: selected.targetRows!, progress: rowProgress),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(onPressed: onUndo, icon: const Icon(Icons.undo_rounded), label: const Text('Desfazer última ação')),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Cronômetro da sessão', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
              const SizedBox(height: 10),
              Center(child: Text(timeLabel, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800))),
              const SizedBox(height: 12),
              SizedBox(width: double.infinity, child: FilledButton.icon(
                onPressed: onToggleTimer,
                icon: Icon(isRunning ? Icons.pause_rounded : Icons.play_arrow_rounded),
                label: Text(isRunning ? 'Pausar' : hasActiveSession ? 'Retomar' : 'Iniciar'),
                style: FilledButton.styleFrom(backgroundColor: AppColors.pink, foregroundColor: Colors.white),
              )),
              if (hasActiveSession) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: TextButton.icon(
                    onPressed: onFinishTimer,
                    icon: const Icon(Icons.stop_rounded),
                    label: const Text('Encerrar sessão'),
                  ),
                ),
              ],
            ]),
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: () async {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (dialogContext) => AlertDialog(
                  title: const Text('Zerar contador?'),
                  content: Text('Os pontos e as carreiras de "${selected.name}" serão zerados.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancelar')),
                    FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Zerar')),
                  ],
                ),
              );
              if (confirmed == true) onReset();
            },
            icon: const Icon(Icons.restart_alt),
            label: const Text('Zerar pontos e carreiras'),
          ),
        ),
      ],
    );
  }
}

class _GoalProgress extends StatelessWidget {
  const _GoalProgress({required this.label, required this.value, required this.target, required this.progress});
  final String label;
  final int value;
  final int target;
  final double progress;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 8, right: 8, bottom: 8),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        Text('$value / $target'),
      ]),
      const SizedBox(height: 6),
      ClipRRect(borderRadius: BorderRadius.circular(20), child: LinearProgressIndicator(
        value: progress,
        minHeight: 9,
        backgroundColor: AppColors.palePink,
        color: AppColors.pink,
      )),
    ]),
  );
}

CrochetProject? _projectFor(List<CrochetProject> projects, String? id) {
  if (id == null) return null;
  for (final project in projects) {
    if (project.id == id) return project;
  }
  return null;
}
