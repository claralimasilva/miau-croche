import 'dart:io';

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

  static Future<void> syncSessionLimit(
    String? sessionId,
    DateTime? alertTime,
  ) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('syncSessionLimit', {
        'sessionId': sessionId,
        'alertAt': alertTime?.millisecondsSinceEpoch,
      });
    } on MissingPluginException {
      // O canal nativo pode estar indisponível.
    } on PlatformException {
      // Uma falha no agendamento não impede o uso do cronômetro.
    }
  }

  static Future<bool> canSchedulePreciseAlerts() async {
    try {
      return await _channel.invokeMethod<bool>('canSchedulePreciseAlerts') ??
          true;
    } on MissingPluginException {
      return true;
    }
  }

  static Future<void> openPreciseAlertSettings() =>
      _channel.invokeMethod<void>('openPreciseAlertSettings');

  static Future<bool> requestPermission() async {
    try {
      return await _channel.invokeMethod<bool>(
            'requestNotificationPermission',
          ) ??
          false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<void> showTestNotification() =>
      _channel.invokeMethod<void>('showTestNotification');
}
