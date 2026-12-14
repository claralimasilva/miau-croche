import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../presentation/app_state.dart';
import 'backup_service.dart';
import 'cloud_attachments.dart';
import 'cloud_merge.dart';
import 'miau_cloud.dart';

bool cloudOperationBusy = false;
const cloudStatusKey = 'miau_croche.cloud.status';
String cloudAutoKey(String user) => 'miau_croche.cloud.auto.$user';
String cloudBaseKey(String user) => 'miau_croche.cloud.base.$user';

Future<Map<String, dynamic>> cloudSnapshot(CrochetAppState state) async {
  final data = state.createBackupSnapshot();
  if (data.sessions.any((s) => s.endedAt == null)) {
    throw const CloudFailure('Finalize o cronômetro antes de sincronizar.');
  }
  return encodeCloudAttachments(
    withoutWidgetCheckpoints(
      Map<String, dynamic>.from(
        CrochetBackup(
          data: data,
          createdAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        ).toJson(),
      ),
    ),
  );
}

/// Automatic mode only uploads changes that can be merged without touching
/// live local state. Remote-only changes are left for explicit restoration.
Future<void> automaticCloudBackup(
  CrochetAppState state,
  Future<void> Function() readWidgets,
  bool Function() isAvailable,
) async {
  if (cloudOperationBusy ||
      !isAvailable() ||
      !state.isLoaded ||
      state.activeSession != null) {
    return;
  }
  cloudOperationBusy = true;
  final client = http.Client();
  SharedPreferences? prefs;
  try {
    final cloud = MiauCloud(client);
    await cloud.readSession();
    final user = cloud.userId;
    if (user == null) return;
    prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(cloudAutoKey(user)) != true) return;
    final raw = prefs.getString(cloudBaseKey(user));
    if (raw == null) return;
    final base = withoutWidgetCheckpoints(
      jsonDecode(raw) as Map<String, dynamic>,
    );
    await readWidgets();
    if (!isAvailable()) return;
    final local = await cloudSnapshot(state);
    final remote = await cloud.fetch();
    if (remote == null) {
      await prefs.setString(
        cloudStatusKey,
        'Backup removido. Sincronize manualmente para recriar.',
      );
      return;
    }
    final plan = CrochetCloudMerge(
      local,
      withoutWidgetCheckpoints(remote.payload),
      base: base,
    );
    final merged = plan.resolve();
    if (plan.conflicts.isNotEmpty ||
        !sameCloudValue(merged['data'], local['data']) ||
        !sameCloudValue(merged['images'], local['images']) ||
        !sameCloudValue(merged['preferences'], local['preferences'])) {
      await prefs.setString(
        cloudStatusKey,
        'Há alterações na nuvem. Abra Conta e backup para resolver.',
      );
      return;
    }
    await readWidgets();
    if (!isAvailable() || !sameCloudValue(local, await cloudSnapshot(state))) {
      return;
    }
    validateCloudAttachments(merged);
    if (!sameCloudValue(remote.payload, merged)) {
      await cloud.upload(merged, expectedRevision: remote.revision);
    }
    if (isAvailable() && sameCloudValue(local, await cloudSnapshot(state))) {
      await prefs.setString(cloudBaseKey(user), jsonEncode(merged));
      await prefs.setString(cloudStatusKey, 'Backup automático atualizado.');
    }
  } catch (_) {
    if (prefs != null) {
      await prefs.setString(
        cloudStatusKey,
        'Backup pendente. Confira Conta e backup.',
      );
    }
  } finally {
    client.close();
    cloudOperationBusy = false;
  }
}
