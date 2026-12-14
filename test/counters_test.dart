import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:miau_croche/data/crochet_repository.dart';
import 'package:miau_croche/domain/models.dart';
import 'package:miau_croche/presentation/app_state.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('legacy counters migrate and are persisted in the new format', () async {
    SharedPreferences.setMockInitialValues({'stitches': 37, 'rows': 8});
    final repository = LocalCrochetRepository();
    final migrated = await repository.load();

    expect(migrated.counters, hasLength(1));
    expect(migrated.counters.single.id, 'legacy-general-counter');
    expect(migrated.counters.single.stitches, 37);
    expect(migrated.counters.single.rows, 8);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('miau_croche.counters.v1'), isNotNull);
  });

  test('counter values are capped at 999999', () async {
    final state = CrochetAppState(LocalCrochetRepository());
    await state.load();
    final id = state.counters.first.id;

    await state.adjustCounter(id, stitchesDelta: 1000005, rowsDelta: 1000005);
    expect(state.counters.first.stitches, 999999);
    expect(state.counters.first.rows, 999999);
    state.dispose();
  });

  test('counters are independent and persist by project', () async {
    final state = CrochetAppState(LocalCrochetRepository());
    await state.load();
    await state.saveProject(
      CrochetProject(
        id: 'project-a',
        name: 'Bolsa',
        createdAt: DateTime.utc(2026, 12, 8),
      ),
    );
    await state.addCounter(
      const CrochetCounter(
        id: 'bag-body',
        name: 'Corpo da bolsa',
        projectId: 'project-a',
        targetStitches: 80,
        targetRows: 20,
      ),
    );
    await state.addCounter(
      const CrochetCounter(
        id: 'bag-handle',
        name: 'Alça',
        projectId: 'project-a',
      ),
    );

    await state.adjustCounter('bag-body', stitchesDelta: 12, rowsDelta: 3);
    await state.adjustCounter('bag-handle', stitchesDelta: 5);

    expect(state.counters.firstWhere((c) => c.id == 'bag-body').stitches, 12);
    expect(state.counters.firstWhere((c) => c.id == 'bag-body').rows, 3);
    expect(state.counters.firstWhere((c) => c.id == 'bag-handle').stitches, 5);

    final restored = await LocalCrochetRepository().load();
    expect(restored.counters, hasLength(3));
    expect(
      restored.counters.firstWhere((c) => c.id == 'bag-body').targetStitches,
      80,
    );
    expect(
      restored.counters.firstWhere((c) => c.id == 'bag-body').projectId,
      'project-a',
    );
    state.dispose();
  });

  test(
    'counter decrements never go below zero and undo restores previous state',
    () async {
      final state = CrochetAppState(LocalCrochetRepository());
      await state.load();
      final id = state.counters.first.id;

      await state.adjustCounter(id, stitchesDelta: -1, rowsDelta: -1);
      expect(state.counters.first.stitches, 0);
      expect(state.counters.first.rows, 0);

      await state.adjustCounter(id, stitchesDelta: 4);
      await state.adjustCounter(id, rowsDelta: 2);
      expect(state.counters.first.stitches, 4);
      expect(state.counters.first.rows, 2);

      await state.undoCounter(id);
      expect(state.counters.first.stitches, 4);
      expect(state.counters.first.rows, 0);
      await state.undoCounter(id);
      expect(state.counters.first.stitches, 0);
      expect(state.counters.first.rows, 0);
      state.dispose();
    },
  );

  test('reset is undoable and counters reject empty names', () async {
    final state = CrochetAppState(LocalCrochetRepository());
    await state.load();
    final id = state.counters.first.id;
    await state.adjustCounter(id, stitchesDelta: 7, rowsDelta: 2);
    await state.resetCounter(id);
    expect(state.counters.first.stitches, 0);
    expect(state.counters.first.rows, 0);
    await state.undoCounter(id);
    expect(state.counters.first.stitches, 7);
    expect(state.counters.first.rows, 2);

    await expectLater(
      state.addCounter(const CrochetCounter(id: 'invalid', name: '  ')),
      throwsArgumentError,
    );
    state.dispose();
  });
}
