// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../domain/models.dart';
import '../../services/app_notifications.dart';
import '../../services/platform_support.dart';
import '../widgets.dart';

class CounterScreen extends StatelessWidget {
  const CounterScreen({
    required this.counters,
    required this.selectedCounterId,
    required this.projects,
    required this.timeLabel,
    required this.isRunning,
    required this.hasActiveSession,
    required this.maximumMinutes,
    required this.onSetMaximumMinutes,
    required this.onFinishTimer,
    required this.onResetTimer,
    required this.onSelectCounter,
    required this.onAddCounter,
    required this.onIncrementStitch,
    required this.onDecrementStitch,
    required this.onIncrementRow,
    required this.onDecrementRow,
    this.onUndoStitch,
    this.onUndoRow,
    this.onOpenProjectReference,
    this.projectReferenceLabel,
    this.onUpdateGoal,
    this.onResetMeasure,
    this.soundEnabled = true,
    this.onToggleSound,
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
  final int? maximumMinutes;
  final Future<void> Function(int?) onSetMaximumMinutes;
  final VoidCallback onFinishTimer;
  final VoidCallback onResetTimer;
  final ValueChanged<String> onSelectCounter;
  final VoidCallback onAddCounter;
  final Future<bool> Function() onIncrementStitch;
  final VoidCallback onDecrementStitch;
  final Future<bool> Function() onIncrementRow;
  final VoidCallback onDecrementRow;
  final VoidCallback? onUndoStitch;
  final VoidCallback? onUndoRow;
  final VoidCallback? onOpenProjectReference;
  final String? projectReferenceLabel;
  final Future<void> Function(String, bool, int?)? onUpdateGoal;
  final Future<void> Function(String, bool)? onResetMeasure;
  final bool soundEnabled;
  final VoidCallback? onToggleSound;
  final VoidCallback onToggleTimer;
  final VoidCallback onReset;

  Future<void> _editMaximum(BuildContext context) async {
    final formKey = GlobalKey<FormState>();
    var value = maximumMinutes?.toString() ?? '';
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Tempo máximo da sessão'),
        content: Form(
          key: formKey,
          child: TextFormField(
            initialValue: value,
            decoration: const InputDecoration(
              labelText: 'Minutos',
              helperText: 'O app avisa quando o tempo acabar.',
            ),
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            autofocus: true,
            onChanged: (text) => value = text,
            validator: (text) {
              final minutes = int.tryParse(text ?? '');
              if (minutes == null || minutes < 1 || minutes > 1440) {
                return 'Informe entre 1 e 1.440 minutos.';
              }
              return null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          if (maximumMinutes != null)
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, ''),
              child: const Text('Remover limite'),
            ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(dialogContext, value);
              }
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    if (result == null || !context.mounted) return;

    final minutes = int.tryParse(result);
    if (minutes != null && supportsAndroidServices) {
      await AppNotifications.requestPermission();
    }
    await onSetMaximumMinutes(minutes);
    if (!supportsAndroidServices ||
        minutes == null ||
        await AppNotifications.canSchedulePreciseAlerts()) {
      return;
    }
    if (!context.mounted) return;

    final openSettings = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Aviso no horário exato'),
        content: const Text(
          'Permita alarmes e lembretes para receber o aviso na hora certa, '
          'mesmo com a tela bloqueada. Sem essa permissão, o Android pode atrasar o aviso.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Depois'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Abrir configurações'),
          ),
        ],
      ),
    );
    if (openSettings == true) await AppNotifications.openPreciseAlertSettings();
  }

  Future<void> _confirmResetTimer(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Zerar cronômetro?'),
        content: const Text('O tempo da sessão atual será descartado.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Zerar'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) onResetTimer();
  }

  Future<void> _editGoal(
    BuildContext context,
    CrochetCounter counter,
    bool isStitches,
  ) async {
    final update = onUpdateGoal;
    if (update == null) return;
    final formKey = GlobalKey<FormState>();
    final target = isStitches ? counter.targetStitches : counter.targetRows;
    final measure = isStitches ? 'pontos' : 'carreiras';
    var value = target?.toString() ?? '';
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Meta de $measure'),
        content: Form(
          key: formKey,
          child: TextFormField(
            initialValue: value,
            decoration: const InputDecoration(labelText: 'Quantidade'),
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            autofocus: true,
            onChanged: (text) => value = text,
            validator: (text) {
              final number = int.tryParse(text ?? '');
              if (number == null || number < 1 || number > 999999) {
                return 'Informe um valor entre 1 e 999.999.';
              }
              return null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          if (target != null)
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, ''),
              child: const Text('Remover meta'),
            ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(dialogContext, value);
              }
            },
            child: const Text('Salvar meta'),
          ),
        ],
      ),
    );
    if (result != null && context.mounted) {
      await update(counter.id, isStitches, int.tryParse(result));
    }
  }

  Future<void> _increment(
    BuildContext context,
    CrochetCounter counter,
    bool isStitches,
  ) async {
    final increment = isStitches ? onIncrementStitch : onIncrementRow;
    if (!await increment() || !context.mounted) return;
    final measure = isStitches ? 'pontos' : 'carreiras';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Você atingiu a meta de $measure!'),
        showCloseIcon: true,
        action: SnackBarAction(
          label: 'Opções',
          onPressed: () => _goalOptions(context, counter, isStitches),
        ),
      ),
    );
  }

  Future<void> _goalOptions(
    BuildContext context,
    CrochetCounter counter,
    bool isStitches,
  ) async {
    if (!context.mounted) return;
    final measure = isStitches ? 'pontos' : 'carreiras';
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (onResetMeasure != null)
                ListTile(
                  title: Text('Zerar só $measure'),
                  subtitle: const Text('Mantém a meta'),
                  onTap: () => Navigator.pop(sheetContext, 'reset'),
                ),
              if (onUpdateGoal != null)
                ListTile(
                  title: const Text('Editar meta'),
                  onTap: () => Navigator.pop(sheetContext, 'edit'),
                ),
              ListTile(
                title: const Text('Continuar contando'),
                onTap: () => Navigator.pop(sheetContext),
              ),
            ],
          ),
        ),
      ),
    );
    if (!context.mounted) return;
    if (choice == 'edit') {
      await _editGoal(context, counter, isStitches);
    } else if (choice == 'reset') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('Zerar $measure?'),
          content: const Text('A meta será mantida. Você pode desfazer.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Zerar'),
            ),
          ],
        ),
      );
      if (confirmed == true && context.mounted) {
        await onResetMeasure?.call(counter.id, isStitches);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = counters.firstWhere(
      (counter) => counter.id == selectedCounterId,
      orElse: () => counters.first,
    );
    final project = _projectFor(projects, selected.projectId);
    final stitchProgress =
        selected.targetStitches == null || selected.targetStitches == 0
        ? null
        : (selected.stitches / selected.targetStitches!)
              .clamp(0.0, 1.0)
              .toDouble();
    final rowProgress = selected.targetRows == null || selected.targetRows == 0
        ? null
        : (selected.rows / selected.targetRows!).clamp(0.0, 1.0).toDouble();

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Contadores de crochê',
                style: TextStyle(
                  fontFamily: 'Quicksand',
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (onToggleSound != null)
              IconButton(
                onPressed: onToggleSound,
                tooltip: soundEnabled
                    ? 'Silenciar contador'
                    : 'Ativar som do contador',
                icon: Icon(
                  soundEnabled
                      ? Icons.volume_up_outlined
                      : Icons.volume_off_outlined,
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                key: ValueKey(selected.id),
                initialValue: selected.id,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Contador'),
                items: counters.map((counter) {
                  final owner = _projectFor(projects, counter.projectId);
                  final label =
                      owner == null || owner.name.trim() == counter.name.trim()
                      ? counter.name
                      : '${counter.name} • ${owner.name}';
                  return DropdownMenuItem(
                    value: counter.id,
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList(),
                onChanged: (value) {
                  if (value != null) {
                    ScaffoldMessenger.maybeOf(context)?.clearSnackBars();
                    onSelectCounter(value);
                  }
                },
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              onPressed: onAddCounter,
              icon: const Icon(Icons.add),
              tooltip: 'Novo contador',
            ),
          ],
        ),
        if (project != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Projeto: ${project.name}',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (onOpenProjectReference != null &&
                    projectReferenceLabel != null)
                  TextButton.icon(
                    onPressed: onOpenProjectReference,
                    icon: const Icon(Icons.menu_book_outlined),
                    label: Text(projectReferenceLabel!),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            const gap = 8.0;
            final halfWidth = (constraints.maxWidth - gap) / 2;
            final sideBySide =
                halfWidth >=
                    CounterCard.compactWidth(
                      context,
                      'Pontos',
                      selected.stitches,
                      stitchProgress == null ? null : selected.targetStitches,
                    ) &&
                halfWidth >=
                    CounterCard.compactWidth(
                      context,
                      'Carreiras',
                      selected.rows,
                      rowProgress == null ? null : selected.targetRows,
                    );
            final stitches = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CounterCard(
                  key: ValueKey('${selected.id}:stitches'),
                  title: 'Pontos',
                  value: selected.stitches,
                  icon: Icons.grid_4x4_rounded,
                  compact: sideBySide,
                  goal: stitchProgress == null ? null : selected.targetStitches,
                  onIncrement: () => _increment(context, selected, true),
                  onEditGoal: onUpdateGoal == null
                      ? null
                      : () => _editGoal(context, selected, true),
                  onDecrement: onDecrementStitch,
                  onUndo: onUndoStitch,
                ),
                if (stitchProgress != null)
                  _GoalProgress(
                    label: 'Meta de pontos',
                    progress: stitchProgress,
                  ),
              ],
            );
            final rows = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CounterCard(
                  key: ValueKey('${selected.id}:rows'),
                  title: 'Carreiras',
                  value: selected.rows,
                  icon: Icons.layers_outlined,
                  compact: sideBySide,
                  goal: rowProgress == null ? null : selected.targetRows,
                  onIncrement: () => _increment(context, selected, false),
                  onEditGoal: onUpdateGoal == null
                      ? null
                      : () => _editGoal(context, selected, false),
                  onDecrement: onDecrementRow,
                  onUndo: onUndoRow,
                ),
                if (rowProgress != null)
                  _GoalProgress(
                    label: 'Meta de carreiras',
                    progress: rowProgress,
                  ),
              ],
            );
            // Preserve the digit states when a carry changes the layout.
            return Flex(
              direction: sideBySide ? Axis.horizontal : Axis.vertical,
              crossAxisAlignment: sideBySide
                  ? CrossAxisAlignment.start
                  : CrossAxisAlignment.stretch,
              children: [
                Flexible(
                  flex: sideBySide ? 1 : 0,
                  fit: FlexFit.tight,
                  child: stitches,
                ),
                SizedBox(
                  width: sideBySide ? gap : 0,
                  height: sideBySide ? 0 : 14,
                ),
                Flexible(
                  flex: sideBySide ? 1 : 0,
                  fit: FlexFit.tight,
                  child: rows,
                ),
              ],
            );
          },
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Cronômetro da sessão',
                  style: TextStyle(
                    fontFamily: 'Quicksand',
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                  ),
                ),
                const SizedBox(height: 10),
                Center(
                  child: Text(
                    timeLabel,
                    style: const TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Center(
                  child: TextButton.icon(
                    onPressed: () => _editMaximum(context),
                    icon: const Icon(Icons.notifications_none_rounded),
                    label: Text(
                      maximumMinutes == null
                          ? 'Definir tempo máximo'
                          : 'Tempo máximo · $maximumMinutes min',
                    ),
                  ),
                ),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: onToggleTimer,
                    icon: Icon(
                      isRunning
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                    ),
                    label: Text(
                      isRunning
                          ? 'Pausar'
                          : hasActiveSession
                          ? 'Retomar'
                          : 'Iniciar',
                    ),
                  ),
                ),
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
                  SizedBox(
                    width: double.infinity,
                    child: TextButton.icon(
                      onPressed: () => _confirmResetTimer(context),
                      icon: const Icon(Icons.restart_alt),
                      label: const Text('Zerar cronômetro'),
                    ),
                  ),
                ],
              ],
            ),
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
                  content: Text(
                    'Os pontos e as carreiras de "${selected.name}" serão zerados.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext, false),
                      child: const Text('Cancelar'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(dialogContext, true),
                      child: const Text('Zerar'),
                    ),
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
  const _GoalProgress({required this.label, required this.progress});
  final String label;
  final double progress;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 8, right: 8, bottom: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 9,
            backgroundColor: Theme.of(context).colorScheme.primaryContainer,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
      ],
    ),
  );
}

CrochetProject? _projectFor(List<CrochetProject> projects, String? id) {
  if (id == null) return null;
  for (final project in projects) {
    if (project.id == id) return project;
  }
  return null;
}
