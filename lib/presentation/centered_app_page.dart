// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../services/platform_support.dart';

/// Keep browser controls readable without changing the Android page geometry.
class CenteredAppPage extends StatelessWidget {
  const CenteredAppPage({super.key, required this.child, this.width = 960});

  final Widget child;
  final double width;

  @override
  Widget build(BuildContext context) {
    if (supportsAndroidServices) return child;
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: width),
          child: child,
        ),
      ),
    );
  }
}
