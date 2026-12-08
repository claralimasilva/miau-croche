import 'package:flutter/services.dart';

class AppNotifications {
  static const _channel = MethodChannel('com.clara.miaucroche/app');

  static Future<void> initialize() async {
    try {
      await _channel.invokeMethod<void>('initializeNotifications');
    } catch (_) {
      // A indisponibilidade de notificações não impede o uso do app.
    }
  }

  static Future<bool> requestPermission() async {
    return await _channel.invokeMethod<bool>('requestNotificationPermission') ??
        false;
  }

  static Future<void> showTestNotification() =>
      _channel.invokeMethod<void>('showTestNotification');
}
