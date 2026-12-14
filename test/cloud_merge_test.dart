import 'package:flutter_test/flutter_test.dart';
import 'package:miau_croche/data/cloud_merge.dart';
import 'package:miau_croche/data/miau_cloud.dart';

Map<String, dynamic> snapshot(List<Map<String, dynamic>> counters) => {
  'data': {
    'projects': [],
    'recipes': [],
    'sessions': [],
    'counters': counters,
    'stitches': 0,
    'rows': 0,
    'elapsedSeconds': 0,
  },
  'preferences': <String, dynamic>{},
};
void main() {
  test('concurrent counter changes require choice and are not summed', () {
    final merge = CrochetCloudMerge(
      snapshot([
        {'id': 'a', 'stitches': 12},
      ]),
      snapshot([
        {'id': 'a', 'stitches': 15},
      ]),
      base: snapshot([
        {'id': 'a', 'stitches': 10},
      ]),
    );
    final result = merge.resolve(remoteChoices: {'counters/a'});
    expect(merge.conflicts, ['counters/a']);
    expect(result['data']['counters'].single['stitches'], 15);
  });
  test('remote deletion survives an unchanged local copy', () {
    final original = snapshot([
      {'id': 'a', 'stitches': 10},
    ]);
    final merge = CrochetCloudMerge(original, snapshot([]), base: original);
    expect(merge.resolve()['data']['counters'], isEmpty);
    expect(merge.conflicts, isEmpty);
  });
  test('independent records merge without duplicate ids', () {
    final merge = CrochetCloudMerge(
      snapshot([
        {'id': 'a'},
      ]),
      snapshot([
        {'id': 'b'},
      ]),
      base: snapshot([]),
    );
    expect(merge.resolve()['data']['counters'], hasLength(2));
    expect(merge.conflicts, isEmpty);
  });
  test('independent project fields survive concurrent edits', () {
    Map<String, dynamic> project(String name, String note) {
      final value = snapshot([]);
      value['data']['projects'] = [
        {'id': 'p', 'name': name, 'description': note},
      ];
      return value;
    }

    final merge = CrochetCloudMerge(
      project('Novo nome', 'Antiga'),
      project('Original', 'Nova'),
      base: project('Original', 'Antiga'),
    );
    final result = merge.resolve();
    expect(merge.conflicts, isEmpty);
    expect(result['data']['projects'].single['name'], 'Novo nome');
    expect(result['data']['projects'].single['description'], 'Nova');
  });
  test('persistent deletion prevents stale device from recreating record', () {
    final stale = snapshot([
      {'id': 'a', 'stitches': 10},
    ]);
    final remote = snapshot([])..['deleted'] = ['counters/a'];
    final result = CrochetCloudMerge(stale, remote).resolve();
    expect(result['data']['counters'], isEmpty);
    expect(result['deleted'], contains('counters/a'));
  });
  test('attachments follow merged records and unused bytes are removed', () {
    final local = snapshot([]);
    local['data']['projects'] = [
      {
        'id': 'p',
        'imagePaths': ['miau-attachment:a.jpg'],
      },
    ];
    local['images'] = {'miau-attachment:a.jpg': 'YQ==', 'unused': 'Yg=='};
    final merged = CrochetCloudMerge(local, snapshot([])).resolve();
    expect(merged['images'], {'miau-attachment:a.jpg': 'YQ=='});
  });
  test('widget checkpoints stay local across cloud restoration', () {
    final local = snapshot([
      {'id': 'a', 'stitches': 5, 'widgetSource': 'phone', 'widgetStitches': 3},
    ]);
    final remote = snapshot([
      {'id': 'a', 'stitches': 8, 'widgetSource': 'tablet', 'widgetStitches': 6},
    ]);
    final clean = withoutWidgetCheckpoints(remote);
    expect(
      clean['data']['counters'].single.containsKey('widgetSource'),
      isFalse,
    );
    final restored = withLocalWidgetCheckpoints(remote, local);
    expect(restored['data']['counters'].single['stitches'], 8);
    expect(restored['data']['counters'].single['widgetSource'], 'phone');
    expect(restored['data']['counters'].single['widgetStitches'], 3);
  });
  test('opposite deletions cannot upload an empty counter list', () {
    final a = {'id': 'a'};
    final b = {'id': 'b'};
    final merged = CrochetCloudMerge(
      snapshot([a]),
      snapshot([b]),
      base: snapshot([a, b]),
    ).resolve();
    expect(merged['data']['counters'], isEmpty);
    expect(() => validateCloudCounters(merged), throwsA(isA<CloudFailure>()));
    expect(() => validateCloudCounters(snapshot([a])), returnsNormally);
  });

  test(
    'remote tombstone conflicts with a local edit and either choice works',
    () {
      final original = snapshot([
        {'id': 'a', 'stitches': 10},
      ]);
      final local = snapshot([
        {'id': 'a', 'stitches': 12},
      ]);
      final remote = snapshot([])..['deleted'] = ['counters/a'];
      final merge = CrochetCloudMerge(local, remote, base: original);
      final kept = merge.resolve();
      expect(merge.conflicts, ['counters/a']);
      expect(kept['data']['counters'].single['stitches'], 12);
      expect(kept['deleted'], isNot(contains('counters/a')));
      final removed = merge.resolve(remoteChoices: {'counters/a'});
      expect(removed['data']['counters'], isEmpty);
      expect(removed['deleted'], contains('counters/a'));
      final unchanged = CrochetCloudMerge(original, remote, base: original);
      expect(unchanged.resolve()['data']['counters'], isEmpty);
      expect(unchanged.conflicts, isEmpty);
    },
  );

  test('local tombstone conflicts with a remote edit', () {
    final original = snapshot([
      {'id': 'a', 'stitches': 10},
    ]);
    final remote = snapshot([
      {'id': 'a', 'stitches': 15},
    ]);
    final local = snapshot([])..['deleted'] = ['counters/a'];
    final merge = CrochetCloudMerge(local, remote, base: original);
    final kept = merge.resolve(remoteChoices: {'counters/a'});
    expect(merge.conflicts, ['counters/a']);
    expect(kept['data']['counters'].single['stitches'], 15);
    expect(kept['deleted'], isEmpty);
  });

  test('mirrored totals come from the chosen general counter', () {
    Map<String, dynamic> general(int stitches, int rows) {
      final value = snapshot([
        {'id': 'general', 'stitches': stitches, 'rows': rows},
      ]);
      value['data']['stitches'] = stitches;
      value['data']['rows'] = rows;
      return value;
    }

    final merge = CrochetCloudMerge(
      general(12, 2),
      general(10, 3),
      base: general(10, 2),
    );
    final result = merge.resolve(remoteChoices: {'counters/general'});
    expect(merge.conflicts, ['counters/general']);
    expect(result['data']['stitches'], 10);
    expect(result['data']['rows'], 3);
  });
}
