import 'dart:convert';

import 'miau_cloud.dart';

/// Three-way merge of backup records. Null denotes an absent record.
/// Conflicting edits require an explicit choice; counters are never added.
Object? _canonical(Object? value) {
  if (value is Map) {
    final keys = value.keys.cast<String>().toList()..sort();
    return {for (final key in keys) key: _canonical(value[key])};
  }
  if (value is List) return value.map(_canonical).toList();
  return value;
}

bool sameCloudValue(Object? a, Object? b) =>
    jsonEncode(_canonical(a)) == jsonEncode(_canonical(b));

class CrochetCloudMerge {
  CrochetCloudMerge(this.local, this.remote, {this.base});
  final Map<String, dynamic> local, remote;
  final Map<String, dynamic>? base;
  final conflicts = <String>[];

  Object? _choose(
    String path,
    Object? l,
    Object? r,
    Object? b,
    Set<String> remoteChoices,
  ) {
    if (sameCloudValue(l, r)) return l;
    if (base != null && sameCloudValue(l, b)) return r;
    if (base != null && sameCloudValue(r, b)) return l;
    if (base == null && (l == null || r == null)) return l ?? r;
    conflicts.add(path);
    return remoteChoices.contains(path) ? r : l;
  }

  Map<String, dynamic> resolve({Set<String> remoteChoices = const {}}) {
    conflicts.clear();
    final l = local['data'] as Map;
    final r = remote['data'] as Map;
    final b = base?['data'] as Map? ?? {};
    final result = <String, dynamic>{};
    Set<String> tombstones(Map<String, dynamic>? source) =>
        ((source?['deleted'] as List?) ?? []).whereType<String>().toSet();
    final localDeleted = tombstones(local);
    final remoteDeleted = tombstones(remote);
    final baseDeleted = tombstones(base);
    final deleted = <String>{...localDeleted, ...remoteDeleted, ...baseDeleted};
    for (final group in ['projects', 'recipes', 'counters', 'sessions']) {
      Map<String, dynamic> rows(Map source) => {
        for (final row in (source[group] as List? ?? []))
          (row as Map)['id'] as String: row,
      };
      final a = rows(l), z = rows(r), old = rows(b);
      final records = <Object?>[];
      for (final id in {...a.keys, ...z.keys, ...old.keys}) {
        final path = '$group/$id';
        final localRow = a[id], remoteRow = z[id], baseRow = old[id];
        final Object? value;
        if (deleted.contains(path)) {
          final localWasDeleted = localDeleted.contains(path);
          final remoteWasDeleted = remoteDeleted.contains(path);
          if (localWasDeleted && remoteWasDeleted) {
            value = null;
          } else if (baseDeleted.contains(path) &&
              !localWasDeleted &&
              !remoteWasDeleted) {
            // A previously deleted record can be explicitly restored by a peer.
            value = _choose(path, localRow, remoteRow, baseRow, remoteChoices);
          } else if (baseRow != null) {
            // With a known ancestor, a concurrent edit must not be lost.
            value = _choose(
              path,
              localWasDeleted ? null : localRow,
              remoteWasDeleted ? null : remoteRow,
              baseRow,
              remoteChoices,
            );
          } else {
            // Without a common record, a tombstone protects against stale copies.
            value = null;
          }
        } else if ((group == 'projects' || group == 'recipes') &&
            localRow is Map &&
            remoteRow is Map &&
            baseRow is Map) {
          value = {
            for (final field in {
              ...localRow.keys,
              ...remoteRow.keys,
              ...baseRow.keys,
            })
              field: _choose(
                '$group/$id/$field',
                localRow[field],
                remoteRow[field],
                baseRow[field],
                remoteChoices,
              ),
          };
        } else {
          value = _choose(
            '$group/$id',
            localRow,
            remoteRow,
            baseRow,
            remoteChoices,
          );
        }
        if (value != null) {
          records.add(value);
          deleted.remove(path);
        } else if (baseRow != null) {
          deleted.add(path);
        }
      }
      result[group] = records;
    }
    Map? general;
    for (final value in result['counters'] as List) {
      final row = value as Map;
      if (row['projectId'] == null) {
        general = row;
        break;
      }
    }
    result['stitches'] = general?['stitches'] ?? 0;
    result['rows'] = general?['rows'] ?? 0;
    result['elapsedSeconds'] = _choose(
      'elapsedSeconds',
      l['elapsedSeconds'],
      r['elapsedSeconds'],
      b['elapsedSeconds'],
      remoteChoices,
    );
    final files = <String, dynamic>{
      ...Map<String, dynamic>.from(remote['images'] as Map? ?? {}),
      ...Map<String, dynamic>.from(local['images'] as Map? ?? {}),
    };
    final referenced = <String>{};
    for (final group in ['projects', 'recipes']) {
      for (final value in result[group] as List) {
        final row = value as Map;
        referenced.addAll(
          (row['imagePaths'] as List? ?? []).whereType<String>(),
        );
        if (row['pdfPath'] is String) referenced.add(row['pdfPath'] as String);
      }
    }
    return {
      ...local,
      'images': {
        for (final key in referenced)
          if (files.containsKey(key)) key: files[key],
      },
      'data': result,
      'deleted': deleted.toList()..sort(),
      'preferences': _choose(
        'preferences',
        local['preferences'],
        remote['preferences'],
        base?['preferences'],
        remoteChoices,
      ),
    };
  }
}

const widgetCheckpointFields = ['widgetSource', 'widgetStitches', 'widgetRows'];

Map<String, dynamic> withoutWidgetCheckpoints(Map<String, dynamic> payload) {
  final copy = jsonDecode(jsonEncode(payload)) as Map<String, dynamic>;
  for (final counter in (copy['data'] as Map)['counters'] as List) {
    for (final field in widgetCheckpointFields) {
      (counter as Map).remove(field);
    }
  }
  return copy;
}

Map<String, dynamic> withLocalWidgetCheckpoints(
  Map<String, dynamic> payload,
  Map<String, dynamic> local,
) {
  final copy = withoutWidgetCheckpoints(payload);
  final checkpoints = <String, Map>{
    for (final value in (local['data'] as Map)['counters'] as List)
      (value as Map)['id'] as String: value,
  };
  for (final value in (copy['data'] as Map)['counters'] as List) {
    final row = value as Map;
    final previous = checkpoints[row['id']];
    if (previous == null) continue;
    for (final field in widgetCheckpointFields) {
      if (previous.containsKey(field)) row[field] = previous[field];
    }
  }
  return copy;
}

/// Validate the final choice, not the preliminary conflict-resolution plan.
void validateCloudCounters(Map<String, dynamic> payload) {
  final counters = (payload['data'] as Map)['counters'];
  if (counters is! List || counters.isEmpty) {
    throw const CloudFailure(
      'A sincronização deixaria o app sem contadores. Mantenha pelo menos um contador e tente novamente.',
    );
  }
}
