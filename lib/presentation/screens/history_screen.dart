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

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Tempo e histórico',
          style: TextStyle(
            fontFamily: 'Quicksand',
            fontSize: 23,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 5),
        const Text('Acompanhe o tempo dedicado a cada peça.'),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                label: 'Tempo registrado',
                value: widget.formatDuration(widget.totalSeconds),
                icon: Icons.timer_outlined,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MetricCard(
                label: 'Peças concluídas',
                value: '$completed',
                icon: Icons.check_circle_outline,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Sessão de trabalho',
                  style: TextStyle(
                    fontFamily: 'Quicksand',
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                if (active == null) ...[
                  DropdownButtonFormField<String?>(
                    initialValue:
                        widget.projects.any(
                          (project) => project.id == _projectId,
                        )
                        ? _projectId
                        : null,
                    decoration: const InputDecoration(labelText: 'Projeto'),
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
                    onChanged: (value) => setState(() => _projectId = value),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => widget.onStart(_projectId),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('Iniciar sessão'),
                    ),
                  ),
                ] else ...[
                  Text(
                    _projectName(active.projectId),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: Text(
                      widget.formatDuration(elapsed),
                      style: const TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: active.isRunning
                              ? widget.onPause
                              : widget.onResume,
                          icon: Icon(
                            active.isRunning
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                          ),
                          label: Text(active.isRunning ? 'Pausar' : 'Retomar'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: widget.onFinish,
                          icon: const Icon(Icons.stop_rounded),
                          label: const Text('Encerrar'),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        const Text(
          'Tempo por projeto',
          style: TextStyle(
            fontFamily: 'Quicksand',
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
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
                subtitle: Text('$projectSessions sessões • ${project.status}'),
                trailing: Text(
                  widget.formatDuration(seconds),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            );
          }),
        const SizedBox(height: 18),
        const Text(
          'Histórico de sessões',
          style: TextStyle(
            fontFamily: 'Quicksand',
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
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
                  backgroundColor: Theme.of(
                    context,
                  ).colorScheme.primaryContainer,
                  child: Icon(
                    session.isRunning ? Icons.timer : Icons.history,
                    color: Theme.of(context).colorScheme.onPrimaryContainer,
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
                      style: const TextStyle(fontWeight: FontWeight.w700),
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

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
  });
  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontFamily: 'Quicksand',
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(label, style: const TextStyle(fontSize: 12), maxLines: 2),
        ],
      ),
    ),
  );
}
