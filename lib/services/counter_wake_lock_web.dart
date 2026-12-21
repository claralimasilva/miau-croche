import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

@JS('navigator')
external _WakeNavigator get _navigator;

@JS('isSecureContext')
external bool? get _secureContext;

extension type _WakeNavigator(JSObject _) implements JSObject {
  external _WakeManager? get wakeLock;
}

extension type _WakeManager(JSObject _) implements JSObject {
  external JSPromise<_WakeSentinel> request(JSString type);
}

extension type _WakeSentinel(JSObject _) implements JSObject {
  external bool get released;
  external JSPromise<JSAny?> release();
}

class CounterWakeLock {
  bool _enabled = false;
  bool _requesting = false;
  int _revision = 0;
  JSFunction? _visibilityListener;
  _WakeSentinel? _sentinel;

  bool get _shouldHold => _enabled && web.document.visibilityState == 'visible';

  void setEnabled(bool enabled) {
    if (_enabled == enabled) return;
    _enabled = enabled;
    if (enabled) {
      final listener = ((web.Event _) => _reconcile()).toJS;
      _visibilityListener = listener;
      web.document.addEventListener('visibilitychange', listener);
    } else {
      web.document.removeEventListener('visibilitychange', _visibilityListener);
      _visibilityListener = null;
    }
    _reconcile();
  }

  void _reconcile() {
    _revision++;
    if (!_shouldHold) {
      final sentinel = _sentinel;
      _sentinel = null;
      if (sentinel != null) unawaited(_release(sentinel));
    } else if (!_requesting && (_sentinel?.released ?? true)) {
      unawaited(_request(_revision));
    }
  }

  Future<void> _request(int requestedRevision) async {
    _requesting = true;
    try {
      if (_secureContext != true) return;
      final manager = _navigator.wakeLock;
      if (manager == null) return;
      final sentinel = await manager.request('screen'.toJS).toDart;
      if (!_shouldHold || requestedRevision != _revision) {
        await _release(sentinel);
      } else {
        _sentinel = sentinel;
      }
    } catch (_) {
      // Unsupported, denied, or unavailable (for example, power saving).
    } finally {
      _requesting = false;
      if (_shouldHold && requestedRevision != _revision) {
        _reconcile();
      }
    }
  }

  Future<void> _release(_WakeSentinel sentinel) async {
    try {
      if (!sentinel.released) await sentinel.release().toDart;
    } catch (_) {
      // It may already have been released by the browser.
    }
  }

  void dispose() => setEnabled(false);
}
