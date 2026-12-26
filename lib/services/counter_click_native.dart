import 'package:flutter/services.dart';

import 'platform_support.dart';

Future<void> playCounterClick() async {
  if (!supportsAndroidServices) return;
  try {
    await const MethodChannel(
      'com.clara.miaucroche/app',
    ).invokeMethod<void>('playCounterClick');
  } catch (_) {
    // An unsupported audio path must never interrupt counting.
  }
}
