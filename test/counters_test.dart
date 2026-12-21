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

  test('goals persist and legacy counters have no goals', () async {
    SharedPreferences.setMockInitialValues({'stitches': 3, 'rows': 2});
    final state = CrochetAppState(LocalCrochetRepository());
    await state.load();
    final id = state.generalCounter.id;
    expect(state.generalCounter.targetStitches, isNull);
    expect(state.generalCounter.targetRows, isNull);
    await state.addCounter(const CrochetCounter(id: 'other', name: 'Outro'));

    await state.updateCounterGoal(id, true, 56);
    await state.updateCounterGoal(id, false, 12);
    await state.updateCounterGoal('other', false, 42);
    await state.updateCounterGoal(id, false, null);
    final restored = await LocalCrochetRepository().load();
    final first = restored.counters.firstWhere((counter) => counter.id == id);
    final other = restored.counters.firstWhere(
      (counter) => counter.id == 'other',
    );
    expect(first.targetStitches, 56);
    expect(first.targetRows, isNull);
    expect(other.targetStitches, isNull);
    expect(other.targetRows, 42);
    state.dispose();
  });

  test('crossing notifies and one-count reset is undoable', () async {
    final state = CrochetAppState(LocalCrochetRepository());
    await state.load();
    final id = state.generalCounter.id;
    await state.updateCounterGoal(id, true, 2);
    await state.updateCounterGoal(id, false, 7);
    expect(await state.adjustCounter(id, rowsDelta: 4), isFalse);
    expect(await state.adjustCounter(id, stitchesDelta: 1), isFalse);
    expect(await state.adjustCounter(id, stitchesDelta: 1), isTrue);
    expect(await state.adjustCounter(id, stitchesDelta: 1), isFalse);
    await state.resetCounterMeasure(id, true);
    expect(state.generalCounter.stitches, 0);
    expect(state.generalCounter.rows, 4);
    expect(state.generalCounter.targetStitches, 2);

    await state.updateCounterGoal(id, true, 4);
    await state.undoCounterMeasure(id, true);
    expect(state.generalCounter.stitches, 3);
    expect(state.generalCounter.rows, 4);
    expect(state.generalCounter.targetStitches, 4);
    expect(await state.adjustCounter(id, stitchesDelta: 1), isTrue);
    expect(await state.adjustCounter(id, rowsDelta: 3), isTrue);
    state.dispose();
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

      await state.undoCounterMeasure(id, false);
      expect(state.counters.first.stitches, 4);
      expect(state.counters.first.rows, 0);
      await state.undoCounterMeasure(id, true);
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
    await state.undoCounterMeasure(id, true);
    expect(state.counters.first.rows, 0);
    await state.undoCounterMeasure(id, false);
    expect(state.counters.first.stitches, 7);
    expect(state.counters.first.rows, 2);

    await expectLater(
      state.addCounter(const CrochetCounter(id: 'invalid', name: '  ')),
      throwsArgumentError,
    );
    state.dispose();
  });
}
