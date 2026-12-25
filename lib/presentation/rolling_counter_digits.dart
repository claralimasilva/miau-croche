// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A short mechanical roll with independent decimal places. The numeric
/// value itself is never delayed; only the visual transition is animated.
class RollingCounterDigits extends StatefulWidget {
  const RollingCounterDigits({
    required this.value,
    required this.style,
    super.key,
  });

  final int value;
  final TextStyle style;

  static Size digitSize(BuildContext context, TextStyle style) {
    var width = 0.0;
    var height = 0.0;
    for (var digit = 0; digit < 10; digit++) {
      final painter = TextPainter(
        text: TextSpan(
          text: '$digit',
          style: DefaultTextStyle.of(context).style.merge(style),
        ),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      width = math.max(width, painter.width);
      height = math.max(height, painter.height);
      painter.dispose();
    }
    return Size(width.ceilToDouble(), height.ceilToDouble());
  }

  static double measureWidth(
    BuildContext context,
    int value,
    TextStyle style,
  ) => digitSize(context, style).width * '$value'.length;

  @override
  State<RollingCounterDigits> createState() => _RollingCounterDigitsState();
}

class _RollingCounterDigitsState extends State<RollingCounterDigits>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
    value: 1,
  );
  late int _previous = widget.value;
  bool _reducedMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reducedMotion = MediaQuery.disableAnimationsOf(context);
    if (_reducedMotion) _controller.value = 1;
  }

  @override
  void didUpdateWidget(covariant RollingCounterDigits oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value == widget.value) return;
    _previous = oldWidget.value;
    if (_reducedMotion) {
      _controller.value = 1;
    } else {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = RollingCounterDigits.digitSize(context, widget.style);
    return Semantics(
      label: '${widget.value}',
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final next = '${widget.value}';
          final previous = _controller.isCompleted ? next : '$_previous';
          final length = math.max(previous.length, next.length);
          final oldDigits = previous.padLeft(length);
          final newDigits = next.padLeft(length);
          final direction = widget.value >= _previous ? -1.0 : 1.0;
          final progress = Curves.easeOutCubic.transform(_controller.value);
          Widget digit(String character) =>
              Center(child: Text(character, style: widget.style, maxLines: 1));
          return Row(
            mainAxisSize: MainAxisSize.min,
            textDirection: TextDirection.ltr,
            children: [
              for (var i = 0; i < length; i++)
                SizedBox(
                  width: size.width,
                  height: size.height,
                  child: oldDigits[i] == newDigits[i]
                      ? digit(newDigits[i])
                      : ClipRect(
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              FractionalTranslation(
                                key: ValueKey('roll-old-${length - i - 1}'),
                                translation: Offset(0, direction * progress),
                                child: digit(oldDigits[i]),
                              ),
                              FractionalTranslation(
                                key: ValueKey('roll-new-${length - i - 1}'),
                                translation: Offset(
                                  0,
                                  -direction * (1 - progress),
                                ),
                                child: digit(newDigits[i]),
                              ),
                            ],
                          ),
                        ),
                ),
            ],
          );
        },
      ),
    );
  }
}
