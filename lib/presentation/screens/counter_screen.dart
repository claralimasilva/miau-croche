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

  Future<void> _confirmResetCounter(
    BuildContext context,
    CrochetCounter selected,
  ) async {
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
    final hasGoalActions = onUpdateGoal != null || onResetMeasure != null;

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
        const SizedBox(height: 12),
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
            padding: const EdgeInsets.only(top: 6),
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
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            const gap = 8.0;
            final halfWidth = (constraints.maxWidth - gap) / 2;
            // Decide layout strictly from available width and text scale,
            // never from current counter values or goals.
            final sideBySide =
                halfWidth >= CounterCard.compactWidth(context, 'Pontos') &&
                halfWidth >= CounterCard.compactWidth(context, 'Carreiras');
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
                    onOptions: hasGoalActions
                        ? () => _goalOptions(context, selected, true)
                        : null,
                    optionsTooltip: 'Opções da meta de pontos',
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
                    onOptions: hasGoalActions
                        ? () => _goalOptions(context, selected, false)
                        : null,
                    optionsTooltip: 'Opções da meta de carreiras',
                  ),
              ],
            );
            // Preserve the digit states when layout changes on resize.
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
                  height: sideBySide ? 0 : 12,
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
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.timer_outlined,
                      size: 20,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            maximumMinutes == null
                                ? 'Cronômetro'
                                : 'Cronômetro · máx. $maximumMinutes min',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            timeLabel,
                            style: const TextStyle(
                              fontFamily: 'Quicksand',
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => _editMaximum(context),
                      tooltip: maximumMinutes == null
                          ? 'Definir tempo máximo'
                          : 'Tempo máximo · $maximumMinutes min',
                      icon: Icon(
                        maximumMinutes == null
                            ? Icons.notifications_none_rounded
                            : Icons.notifications_active_outlined,
                      ),
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'Mais opções',
                      onSelected: (value) {
                        if (value == 'max_time') _editMaximum(context);
                        if (value == 'reset_timer') {
                          _confirmResetTimer(context);
                        }
                        if (value == 'reset_counter') {
                          _confirmResetCounter(context, selected);
                        }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: 'max_time',
                          child: Text(
                            maximumMinutes == null
                                ? 'Definir tempo máximo'
                                : 'Tempo máximo · $maximumMinutes min',
                          ),
                        ),
                        if (hasActiveSession)
                          const PopupMenuItem(
                            value: 'reset_timer',
                            child: Text('Zerar cronômetro'),
                          ),
                        const PopupMenuItem(
                          value: 'reset_counter',
                          child: Text('Zerar pontos e carreiras'),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (!hasActiveSession)
                  FilledButton.icon(
                    onPressed: onToggleTimer,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Iniciar'),
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: isRunning
                            ? FilledButton.tonalIcon(
                                onPressed: onToggleTimer,
                                icon: const Icon(Icons.pause_rounded),
                                label: const Text('Pausar'),
                              )
                            : FilledButton.icon(
                                onPressed: onToggleTimer,
                                icon: const Icon(Icons.play_arrow_rounded),
                                label: const Text('Retomar'),
                              ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: onFinishTimer,
                          icon: const Icon(Icons.stop_rounded),
                          label: const Text('Encerrar'),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _GoalProgress extends StatelessWidget {
  const _GoalProgress({
    required this.label,
    required this.progress,
    this.onOptions,
    this.optionsTooltip,
  });

  final String label;
  final double progress;
  final VoidCallback? onOptions;
  final String? optionsTooltip;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 8, right: 4, bottom: 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (onOptions != null)
              IconButton(
                onPressed: onOptions,
                tooltip: optionsTooltip ?? 'Opções da meta',
                icon: const Icon(Icons.more_horiz_rounded, size: 18),
                visualDensity: VisualDensity.compact,
              ),
          ],
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 8,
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
