// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../domain/models.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    required this.projects,
    required this.sessions,
    required this.activeSession,
    required this.totalSeconds,
    required this.onStart,
    required this.onPause,
    required this.onResume,
    required this.onFinish,
    required this.onDelete,
    required this.formatDuration,
    super.key,
  });

  final List<CrochetProject> projects;
  final List<WorkSession> sessions;
  final WorkSession? activeSession;
  final int totalSeconds;
  final ValueChanged<String?> onStart;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onFinish;
  final ValueChanged<String> onDelete;
  final String Function(int) formatDuration;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  String? _projectId;
  int _section = 0;

  @override
  Widget build(BuildContext context) {
    final active = widget.activeSession;
    final now = DateTime.now();
    final elapsed = active?.elapsedSecondsAt(now) ?? 0;
    final completed = widget.projects
        .where((project) => project.status == 'Concluído')
        .length;
    final sessions = [...widget.sessions]
      ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
    final colors = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Tempo e histórico',
          style: TextStyle(
            fontFamily: 'Quicksand',
            fontSize: 22,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(
                    child: _CompactMetric(
                      label: 'Tempo registrado',
                      value: widget.formatDuration(widget.totalSeconds),
                      icon: Icons.timer_outlined,
                    ),
                  ),
                  const VerticalDivider(width: 20),
                  Expanded(
                    child: _CompactMetric(
                      label: 'Peças concluídas',
                      value: '$completed',
                      icon: Icons.check_circle_outline,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: active == null
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<String?>(
                        initialValue:
                            widget.projects.any(
                              (project) => project.id == _projectId,
                            )
                            ? _projectId
                            : null,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Projeto para nova sessão',
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('Sem projeto'),
                          ),
                          ...widget.projects.map(
                            (project) => DropdownMenuItem<String?>(
                              value: project.id,
                              child: Text(
                                project.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                        onChanged: (value) =>
                            setState(() => _projectId = value),
                      ),
                      const SizedBox(height: 10),
                      FilledButton.icon(
                        onPressed: () => widget.onStart(_projectId),
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: const Text('Iniciar sessão'),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            active.isRunning
                                ? Icons.timer_rounded
                                : Icons.pause_circle_outline_rounded,
                            color: colors.primary,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _projectName(active.projectId),
                              style: TextStyle(
                                color: colors.primary,
                                fontWeight: FontWeight.w700,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            widget.formatDuration(elapsed),
                            style: const TextStyle(
                              fontFamily: 'Quicksand',
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: active.isRunning
                                ? FilledButton.tonalIcon(
                                    onPressed: widget.onPause,
                                    icon: const Icon(Icons.pause_rounded),
                                    label: const Text('Pausar'),
                                  )
                                : FilledButton.icon(
                                    onPressed: widget.onResume,
                                    icon: const Icon(Icons.play_arrow_rounded),
                                    label: const Text('Retomar'),
                                  ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: widget.onFinish,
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
        const SizedBox(height: 14),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment<int>(
              value: 0,
              icon: Icon(Icons.history_rounded),
              label: Text('Sessões'),
            ),
            ButtonSegment<int>(
              value: 1,
              icon: Icon(Icons.work_outline_rounded),
              label: Text('Por projeto'),
            ),
          ],
          selected: {_section},
          onSelectionChanged: (selection) =>
              setState(() => _section = selection.first),
        ),
        const SizedBox(height: 12),
        if (_section == 1) ...[
          if (widget.projects.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Cadastre projetos para comparar o tempo dedicado a cada peça.',
                ),
              ),
            )
          else
            ...widget.projects.map((project) {
              final seconds = widget.sessions
                  .where((session) => session.projectId == project.id)
                  .fold(
                    0,
                    (total, session) => total + session.elapsedSecondsAt(now),
                  );
              final projectSessions = widget.sessions
                  .where((session) => session.projectId == project.id)
                  .length;
              return Card(
                child: ListTile(
                  title: Text(
                    project.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '$projectSessions sessões • ${project.status}',
                  ),
                  trailing: Text(
                    widget.formatDuration(seconds),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              );
            }),
        ] else ...[
          if (sessions.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(22),
                child: Center(
                  child: Text('As sessões concluídas aparecerão aqui.'),
                ),
              ),
            )
          else
            ...sessions.map((session) {
              final duration = session.elapsedSecondsAt(now);
              final date = session.startedAt;
              final dateLabel =
                  '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
              final timeLabel =
                  '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
              final status = session.endedAt != null
                  ? 'Encerrada'
                  : session.isRunning
                  ? 'Em andamento'
                  : 'Pausada';
              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: colors.primaryContainer,
                    child: Icon(
                      session.isRunning ? Icons.timer : Icons.history,
                      color: colors.onPrimaryContainer,
                    ),
                  ),
                  title: Text(
                    _projectName(session.projectId),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text('$dateLabel às $timeLabel • $status'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.formatDuration(duration),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Excluir sessão',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => widget.onDelete(session.id),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ],
    );
  }

  String _projectName(String? id) {
    if (id == null) return 'Sem projeto';
    for (final project in widget.projects) {
      if (project.id == id) return project.name;
    }
    return 'Projeto removido';
  }
}

class _CompactMetric extends StatelessWidget {
  const _CompactMetric({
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
    return Row(
      children: [
        Icon(icon, size: 20, color: colors.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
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
          ),
        ),
      ],
    );
  }
}
