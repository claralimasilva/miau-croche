import 'dart:js_interop';

@JS('miauCrocheShowInstallHelp')
external JSBoolean _showInstallHelp();

bool showCrocheInstallHelp() {
  try {
    return _showInstallHelp().toDart;
  } catch (_) {
    // A missing browser helper should never prevent the app from opening.
    return false;
  }
}
