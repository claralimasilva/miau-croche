import 'dart:io';

import 'package:flutter/services.dart';

typedef WidgetProject = ({
  String projectId,
  String? counterId,
  String name,
  int stitches,
});

class ProjectWidget {
  static const _channel = MethodChannel('com.clara.miaucroche/project_widget');

  WidgetProject? _lastProject;
  bool _hasPublished = false;

  Future<({String? projectId, String? counterId})?> initialize(
    void Function(String?) onOpen,
  ) async {
    if (!Platform.isAndroid) return null;

    Future<Map<Object?, Object?>?> readState() async {
      final state = await _call<Map<Object?, Object?>>('readState');
      if (state?.containsKey('launchProjectId') ?? false) {
        onOpen(state!['launchProjectId'] as String?);
      }
      return state;
    }

    _channel.setMethodCallHandler((call) async {
      if (call.method == 'launchAvailable') await readState();
    });
    final state = await readState();
    return (
      projectId: state?['projectId'] as String?,
      counterId: state?['counterId'] as String?,
    );
  }

  Future<void> update(WidgetProject? project) async {
    if (!Platform.isAndroid || (_hasPublished && project == _lastProject)) {
      return;
    }
    _hasPublished = true;
    _lastProject = project;
    await _call<void>(
      'updateProject',
      project == null
          ? null
          : {
              'projectId': project.projectId,
              'counterId': project.counterId,
              'name': project.name,
              'stitches': project.stitches,
            },
    );
  }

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
