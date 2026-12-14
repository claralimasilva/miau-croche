import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:miau_croche/data/crochet_repository.dart';
import 'package:miau_croche/domain/models.dart';
import 'package:miau_croche/presentation/app_state.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'backup restore replaces all data and reloads active session state',
    () async {
      final state = CrochetAppState(LocalCrochetRepository());
      await state.load();
      await state.saveProject(
        CrochetProject(
          id: 'old',
          name: 'Projeto antigo',
          createdAt: DateTime.utc(2026, 1, 1),
        ),
      );

      final startedAt = DateTime.utc(2026, 12, 8, 10);
      await state.restoreBackup(
        CrochetAppData(
          stitches: 8,
          rows: 2,
          projects: [
            CrochetProject(
              id: 'new',
              name: 'Projeto restaurado',
              createdAt: startedAt,
            ),
          ],
          counters: const [
            CrochetCounter(
              id: 'new-counter',
              name: 'Corpo',
              stitches: 8,
              rows: 2,
            ),
          ],
          sessions: [
            WorkSession(
              id: 'active',
              startedAt: startedAt,
              resumedAt: startedAt,
            ),
          ],
        ),
        merge: false,
      );

      expect(state.projects.map((item) => item.id), ['new']);
      expect(state.counters.single.id, 'new-counter');
      expect(state.stitches, 8);
      expect(state.activeSession?.id, 'active');
      expect(state.isRunning, isTrue);
      state.dispose();
    },
  );

  test(
    'backup merge keeps unrelated records and updates matching ids',
    () async {
      final state = CrochetAppState(LocalCrochetRepository());
      await state.load();
      await state.saveProject(
        CrochetProject(
          id: 'existing',
          name: 'Nome antigo',
          createdAt: DateTime.utc(2026, 1, 1),
        ),
      );
      await state.saveProject(
        CrochetProject(
          id: 'keep',
          name: 'Manter',
          createdAt: DateTime.utc(2026, 1, 2),
        ),
      );

      await state.restoreBackup(
        CrochetAppData(
          projects: [
            CrochetProject(
              id: 'existing',
              name: 'Nome atualizado',
              createdAt: DateTime.utc(2026, 1, 1),
            ),
            CrochetProject(
              id: 'imported',
              name: 'Novo',
              createdAt: DateTime.utc(2026, 1, 3),
            ),
          ],
        ),
        merge: true,
      );

      expect(state.projects.map((item) => item.id).toSet(), {
        'existing',
        'keep',
        'imported',
      });
      expect(
        state.projects.firstWhere((item) => item.id == 'existing').name,
        'Nome atualizado',
      );
      state.dispose();
    },
  );

  test('restore refuses backups with multiple active sessions', () async {
    final state = CrochetAppState(LocalCrochetRepository());
    await state.load();
    final active = WorkSession(
      id: 'one',
      startedAt: DateTime.utc(2026, 12, 8),
      resumedAt: DateTime.utc(2026, 12, 8),
    );
    final second = WorkSession(
      id: 'two',
      startedAt: DateTime.utc(2026, 12, 8),
      resumedAt: DateTime.utc(2026, 12, 8),
    );

    await expectLater(
      state.restoreBackup(
        CrochetAppData(sessions: [active, second]),
        merge: false,
      ),
      throwsStateError,
    );
    expect(state.sessions, isEmpty);
    state.dispose();
  });
  test(
    'restore rejects empty counters without altering the current state',
    () async {
      final state = CrochetAppState(LocalCrochetRepository());
      await state.load();
      final id = state.counters.single.id;
      await expectLater(
        state.restoreBackup(const CrochetAppData(), merge: false),
        throwsStateError,
      );
      expect(state.counters.single.id, id);
      state.dispose();
    },
  );
}
