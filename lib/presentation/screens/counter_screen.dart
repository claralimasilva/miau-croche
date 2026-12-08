// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../widgets.dart';

class CounterScreen extends StatelessWidget {
  const CounterScreen({
    required this.stitches,
    required this.rows,
    required this.timeLabel,
    required this.isRunning,
    required this.onIncrementStitch,
    required this.onDecrementStitch,
    required this.onIncrementRow,
    required this.onDecrementRow,
    required this.onToggleTimer,
    required this.onReset,
    super.key,
  });

  final int stitches;
  final int rows;
  final String timeLabel;
  final bool isRunning;
  final VoidCallback onIncrementStitch;
  final VoidCallback onDecrementStitch;
  final VoidCallback onIncrementRow;
  final VoidCallback onDecrementRow;
  final VoidCallback onToggleTimer;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Contador de crochê',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Toque no botão grande a cada ponto ou carreira.',
            style: TextStyle(color: Colors.black54),
          ),
          const SizedBox(height: 20),
          CounterCard(
            title: 'Pontos',
            value: stitches,
            icon: Icons.grid_4x4_rounded,
            onIncrement: onIncrementStitch,
            onDecrement: onDecrementStitch,
          ),
          const SizedBox(height: 14),
          CounterCard(
            title: 'Carreiras',
            value: rows,
            icon: Icons.layers_outlined,
            onIncrement: onIncrementRow,
            onDecrement: onDecrementRow,
          ),
          const SizedBox(height: 18),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Cronômetro',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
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
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: onToggleTimer,
                      icon: Icon(
                        isRunning ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      ),
                      label: Text(isRunning ? 'Pausar' : 'Iniciar'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.pink,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onReset,
              icon: const Icon(Icons.restart_alt),
              label: const Text('Zerar pontos e carreiras'),
            ),
          ),
        ],
      );
}
