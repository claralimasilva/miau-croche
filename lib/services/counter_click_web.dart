import 'dart:js_interop';

import 'package:web/web.dart' as web;

web.HTMLAudioElement? _click;

web.HTMLAudioElement _createClick() {
  return (web.document.createElement('audio') as web.HTMLAudioElement)
    ..src = 'assets/assets/sounds/counter_click.wav'
    ..preload = 'auto'
    ..volume = 0.55;
}

Future<void> playCounterClick() async {
  try {
    final sound = _click ??= _createClick();
    sound.currentTime = 0;
    await sound.play().toDart;
  } catch (_) {
    // Browsers may suppress sounds until user interaction or when muted.
  }
}
