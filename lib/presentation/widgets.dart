// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'rolling_counter_digits.dart';

class StatCard extends StatelessWidget {
  const StatCard({
    required this.title,
    required this.value,
    required this.icon,
    super.key,
  });

  final String title;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(17),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(
              icon,
              color: Theme.of(context).colorScheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class CounterCard extends StatelessWidget {
  const CounterCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.onIncrement,
    required this.onDecrement,
    this.onUndo,
    this.compact = false,
    this.onEditGoal,
    this.goal,
    super.key,
  });

  final String title;
  final int value;
  final IconData icon;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;
  final VoidCallback? onUndo;
  final bool compact;
  final VoidCallback? onEditGoal;
  final int? goal;

  static const titleStyle = TextStyle(
    fontFamily: 'Quicksand',
    fontWeight: FontWeight.w700,
    fontSize: 17,
  );
  static const valueStyle = TextStyle(
    fontSize: 52,
    fontWeight: FontWeight.w800,
  );
  static const compactPadding = EdgeInsets.symmetric(
    horizontal: 6,
    vertical: 12,
  );
  static const compactButtonGap = 2.0;

  static const _goalStyle = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w700,
  );

  static double _measure(BuildContext context, String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  static double _countWidth(BuildContext context, int value, int? goal) =>
      RollingCounterDigits.measureWidth(context, value, valueStyle) +
      (goal == null ? 0 : _measure(context, '/$goal', _goalStyle));

  static double compactWidth(
    BuildContext context,
    String title,
    int value,
    int? goal,
  ) {
    final titleWidth = _measure(context, title, titleStyle) + 32;
    final valueWidth = _countWidth(context, value, goal);
    // Leave room for all three 48 dp controls and the spacing between them.
    const buttonsWidth = 3 * kMinInteractiveDimension + 2 * compactButtonGap;
    final contentWidth = [
      titleWidth,
      valueWidth,
      buttonsWidth,
    ].reduce((a, b) => a > b ? a : b);
    final margin = CardTheme.of(context).margin ?? const EdgeInsets.all(4);
    return (contentWidth + compactPadding.horizontal + margin.horizontal)
        .ceilToDouble();
  }

  Widget _count(BuildContext context) {
    final target = goal;
    return LayoutBuilder(
      builder: (context, constraints) {
        final fits =
            target == null ||
            _countWidth(context, value, target) <= constraints.maxWidth;
        // Keep one Flex/number element when the goal moves onto a new line.
        // Scale down only if even a single number cannot fit this viewport.
        return FittedBox(
          fit: BoxFit.scaleDown,
          child: Flex(
            direction: fits ? Axis.horizontal : Axis.vertical,
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: fits
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.center,
            children: [
              RollingCounterDigits(value: value, style: valueStyle),
              if (target != null) Text('/$target', style: _goalStyle),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: compact ? compactPadding : const EdgeInsets.all(18),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 8),
              Flexible(child: Text(title, style: titleStyle)),
            ],
          ),
          SizedBox(height: compact ? 8 : 12),
          if (onEditGoal == null)
            _count(context)
          else
            Semantics(
              label: goal == null
                  ? '$title: $value. Editar meta'
                  : '$title: $value de $goal. Editar meta',
              button: true,
              excludeSemantics: true,
              onTap: onEditGoal,
              child: InkWell(
                onTap: onEditGoal,
                borderRadius: BorderRadius.circular(8),
                child: _count(context),
              ),
            ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: compact ? compactButtonGap : 16,
            runSpacing: 4,
            children: [
              IconButton.filledTonal(
                enableFeedback: false,
                onPressed: onDecrement,
                icon: const Icon(Icons.remove),
                tooltip: 'Diminuir ${title.toLowerCase()}',
              ),
              IconButton.filled(
                enableFeedback: false,
                onPressed: onIncrement,
                icon: const Icon(Icons.add),
                tooltip: 'Aumentar ${title.toLowerCase()}',
              ),
              IconButton.filledTonal(
                enableFeedback: false,
                onPressed: onUndo,
                icon: const Icon(Icons.undo_rounded),
                tooltip: 'Desfazer ${title.toLowerCase()}',
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
