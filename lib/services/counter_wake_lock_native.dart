import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class CounterWakeLock {
  static const _channel = MethodChannel('com.clara.miaucroche/app');
  bool _enabled = false;

  void setEnabled(bool enabled) {
    if (_enabled == enabled) return;
    _enabled = enabled;
    if (defaultTargetPlatform == TargetPlatform.android) {
      unawaited(_keepAndroidScreenOn(enabled));
    }
  }

  Future<void> _keepAndroidScreenOn(bool enabled) async {
    try {
      await _channel.invokeMethod<void>('setCounterScreenOn', enabled);
    } on MissingPluginException {
      // No bridge on older or unsupported builds.
    } on PlatformException {
      // The counter works normally if Android can't keep the display on.
    }
  }

  void dispose() => setEnabled(false);
}
