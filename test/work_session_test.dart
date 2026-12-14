import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:miau_croche/data/crochet_repository.dart';
import 'package:miau_croche/domain/models.dart';
import 'package:miau_croche/presentation/app_state.dart';

void main() {
  test('deleting a session removes its time from persisted totals', () async {
    SharedPreferences.setMockInitialValues({});
    final repository = LocalCrochetRepository();
    final start = DateTime.utc(2026, 12, 8);
    await repository.saveSessions([
      WorkSession(
        id: 'accidental',
        startedAt: start,
        endedAt: start.add(const Duration(seconds: 30)),
        projectId: 'project',
        durationSeconds: 30,
      ),
    ]);
    final state = CrochetAppState(repository);
    addTearDown(state.dispose);
    await state.load();
    expect(state.totalTrackedSeconds, 30);
    await state.removeSession('accidental');
    expect(state.totalTrackedSeconds, 0);
    expect(state.trackedSecondsForProject('project'), 0);
    expect((await repository.load()).sessions, isEmpty);
  });

  test('widget counts are persisted and replayed only once', () async {
    SharedPreferences.setMockInitialValues({});
    final repository = LocalCrochetRepository();
    final state = CrochetAppState(repository);
    addTearDown(state.dispose);
    await state.load();
    await state.addCounter(
      const CrochetCounter(
        id: 'counter',
        name: 'Bolsa',
        projectId: 'project',
        stitches: 20,
      ),
    );
    await state.applyWidgetCounts('counter', 'device', 4, 2);
    final restarted = CrochetAppState(repository);
    addTearDown(restarted.dispose);
    await restarted.load();
    await restarted.applyWidgetCounts('counter', 'device', 4, 2);
    await restarted.applyWidgetCounts('counter', 'device', 5, 3);
    final result = restarted.counters.firstWhere(
      (item) => item.id == 'counter',
    );
    expect(result.stitches, 25);
    expect(result.rows, 3);
    expect(result.projectId, 'project');
  });

  group('WorkSession', () {
    final start = DateTime.utc(2026, 12, 8, 10);

    test('counts running time and excludes paused intervals', () {
      final running = WorkSession(
        id: 'session-1',
        projectId: 'project-1',
        startedAt: start,
        resumedAt: start,
      );

      final paused = running.pause(start.add(const Duration(seconds: 35)));
      expect(
        paused.elapsedSecondsAt(start.add(const Duration(minutes: 1))),
        35,
      );
      expect(paused.isPaused, isTrue);

      final resumed = paused.resume(start.add(const Duration(minutes: 2)));
      expect(
        resumed.elapsedSecondsAt(
          start.add(const Duration(minutes: 2, seconds: 10)),
        ),
        45,
      );

      final finished = resumed.finish(
        start.add(const Duration(minutes: 2, seconds: 20)),
      );
      expect(
        finished.elapsedSecondsAt(start.add(const Duration(minutes: 5))),
        55,
      );
      expect(
        finished.endedAt,
        start.add(const Duration(minutes: 2, seconds: 20)),
      );
      expect(finished.isRunning, isFalse);
    });

    test('recalculates the alert from the time remaining after a pause', () {
      final running = WorkSession(
        id: 'limited',
        startedAt: start,
        resumedAt: start,
        maximumMinutes: 2,
      );

      expect(running.alertTime, start.add(const Duration(minutes: 2)));
      final paused = running.pause(start.add(const Duration(seconds: 45)));
      expect(paused.alertTime, isNull);

      final resumedAt = start.add(const Duration(minutes: 5));
      final resumed = paused.resume(resumedAt);
      expect(resumed.alertTime, resumedAt.add(const Duration(seconds: 75)));
      final updated = resumed.withMaximumMinutes(1);
      expect(updated.alertTime, resumedAt.add(const Duration(seconds: 15)));
      expect(
        WorkSession.fromJson(updated.toJson()).alertTime,
        updated.alertTime,
      );
      expect(updated.withMaximumMinutes(null).alertTime, isNull);
      expect(updated.finish(resumedAt).alertTime, isNull);
    });

    test('does not add time after a session has ended', () {
      final session = WorkSession(
        id: 'session-2',
        startedAt: start,
        resumedAt: start,
      ).finish(start.add(const Duration(seconds: 12)));

      expect(session.elapsedSecondsAt(start.add(const Duration(hours: 1))), 12);
    });
  });

  test('app state starts, pauses, resumes and finishes one session', () async {
    SharedPreferences.setMockInitialValues({});
    final state = CrochetAppState(LocalCrochetRepository());
    await state.load();

    await state.startSession(projectId: 'project-1');
    expect(state.activeSession?.projectId, 'project-1');
    expect(state.isRunning, isTrue);
    await expectLater(
      state.startSession(projectId: 'project-2'),
      throwsStateError,
    );

    await state.pauseSession();
    expect(state.isPaused, isTrue);
    final pausedSeconds = state.activeSession!.durationSeconds;

    await state.resumeSession();
    expect(state.isRunning, isTrue);
    expect(state.activeSession!.durationSeconds, pausedSeconds);

    await state.finishSession();
    expect(state.activeSession, isNull);
    expect(state.sessions, hasLength(1));
    expect(state.sessions.single.endedAt, isNotNull);

    final persisted = await LocalCrochetRepository().load();
    expect(persisted.sessions, hasLength(1));
    expect(persisted.sessions.single.endedAt, isNotNull);
    state.dispose();
  });

  test('session controls update the scheduled alert', () async {
    SharedPreferences.setMockInitialValues({});
    final alerts = <(String?, DateTime?)>[];
    final state = CrochetAppState(
      LocalCrochetRepository(),
      onSessionAlertChanged: (id, alertAt) async => alerts.add((id, alertAt)),
    );
    addTearDown(state.dispose);
    await state.load();

    await state.setSessionMaximum(15);
    await state.startSession();
    final initial = state.activeSession!;
    expect(alerts.last, (initial.id, initial.alertTime));
    expect(alerts.last.$2, isNotNull);

    await state.pauseSession();
    expect(alerts.last, (initial.id, null));
    await state.setSessionMaximum(5);
    expect(alerts.last, (initial.id, null));
    await state.resumeSession();
    final resumed = state.activeSession!;
    expect(resumed.maximumMinutes, 5);
    expect(alerts.last, (initial.id, resumed.alertTime));
    expect(alerts.last.$2, isNotNull);

    await state.resetSession();
    expect(alerts.last, (null, null));
    expect(state.sessions, isEmpty);

    await state.startSession();
    expect(alerts.last.$2, isNull);
    await state.setSessionMaximum(6);
    expect(alerts.last.$2, isNotNull);
    await state.finishSession();
    expect(alerts.last, (null, null));
    expect(state.sessions.single.endedAt, isNotNull);
  });

  test(
    'aggregates tracked time by project and includes legacy total',
    () async {
      SharedPreferences.setMockInitialValues({});
      final repository = LocalCrochetRepository();
      final now = DateTime.utc(2026, 12, 8, 10);
      await repository.saveElapsedSeconds(10);
      await repository.saveSessions([
        WorkSession(
          id: 'a',
          projectId: 'p1',
          startedAt: now,
          durationSeconds: 90,
        ),
        WorkSession(
          id: 'b',
          projectId: 'p2',
          startedAt: now,
          durationSeconds: 30,
        ),
      ]);

      final state = CrochetAppState(repository);
      await state.load();
      expect(state.trackedSecondsForProject('p1'), 90);
      expect(state.trackedSecondsForProject('p2'), 30);
      expect(state.totalTrackedSeconds, 130);
      state.dispose();
    },
  );

  group('session persistence', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('persists running, paused and completed session fields', () async {
      final repository = LocalCrochetRepository();
      final now = DateTime.utc(2026, 12, 8, 10);
      final running = WorkSession(
        id: 'running',
        projectId: 'p1',
        startedAt: now,
        resumedAt: now,
      );
      final paused = WorkSession(
        id: 'paused',
        projectId: 'p2',
        startedAt: now,
        durationSeconds: 90,
      );
      final finished = WorkSession(
        id: 'finished',
        projectId: 'p1',
        startedAt: now,
        endedAt: now.add(const Duration(minutes: 2)),
        durationSeconds: 120,
      );

      await repository.saveSessions([running, paused, finished]);
      final loaded = await repository.load();

      expect(loaded.sessions, hasLength(3));
      expect(loaded.sessions[0].isRunning, isTrue);
      expect(loaded.sessions[1].isPaused, isTrue);
      expect(loaded.sessions[1].durationSeconds, 90);
      expect(loaded.sessions[2].endedAt, finished.endedAt);
      expect(
        loaded.sessions[2].elapsedSecondsAt(now.add(const Duration(hours: 1))),
        120,
      );
    });
  });
}
