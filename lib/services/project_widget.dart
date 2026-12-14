import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

typedef WidgetProject = ({
  String? projectId,
  String counterId,
  String name,
  int stitches,
  int rows,
  int seconds,
  int? runningSince,
  String? widgetSource,
  int widgetStitches,
  int widgetRows,
});

class ProjectWidget {
  static const _channel = MethodChannel('com.clara.miaucroche/project_widget');

  List<WidgetProject> _lastProjects = const [];

  Future<void> initialize(
    void Function(String? projectId, String? counterId) onOpen,
  ) async {
    if (!Platform.isAndroid) return;

    Future<void> readState() async {
      final state = await _call<Map<Object?, Object?>>('readState');
      if (state?.containsKey('launchProjectId') ?? false) {
        onOpen(
          state!['launchProjectId'] as String?,
          state['launchCounterId'] as String?,
        );
      }
    }

    _channel.setMethodCallHandler((call) async {
      if (call.method == 'launchAvailable') await readState();
    });
    await readState();
  }

  Future<void> update(
    List<WidgetProject> projects, {
    String? selectCounterId,
  }) async {
    if (!Platform.isAndroid ||
        (selectCounterId == null && listEquals(projects, _lastProjects))) {
      return;
    }

    _lastProjects = projects;
    await _call<void>('updateProjects', {
      'selectCounterId': selectCounterId,
      'projects': [
        for (final item in projects)
          {
            'projectId': item.projectId,
            'counterId': item.counterId,
            'name': item.name,
            'stitches': item.stitches,
            'rows': item.rows,
            'seconds': item.seconds,
            'runningSince': item.runningSince,
            'widgetSource': item.widgetSource,
            'widgetStitches': item.widgetStitches,
            'widgetRows': item.widgetRows,
          },
      ],
    });
  }

  Future<Map<Object?, Object?>> readCounts() async => Platform.isAndroid
      ? await _call<Map<Object?, Object?>>('readCounts') ?? {}
      : {};

  Future<bool> openVideo(String url) async =>
      Platform.isAndroid && (await _call<bool>('openVideo', url) ?? false);

  Future<bool> openThemeSettings() async =>
      Platform.isAndroid && (await _call<bool>('openThemeSettings') ?? false);

  Future<bool> requestPin() async =>
      Platform.isAndroid && (await _call<bool>('requestPin') ?? false);

  Future<T?> _call<T>(String method, [Object? arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  void dispose() {
    if (Platform.isAndroid) _channel.setMethodCallHandler(null);
  }
}
