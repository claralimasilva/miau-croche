import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/crochet_repository.dart';
import '../domain/models.dart';

class CrochetAppState extends ChangeNotifier {
  CrochetAppState(this._repository, {this.onSessionAlertChanged});

  final CrochetRepository _repository;
  final Future<void> Function(String? sessionId, DateTime? alertAt)?
  onSessionAlertChanged;
  int stitches = 0;
  int rows = 0;
  int elapsedSeconds = 0;
  List<CrochetProject> projects = [];
  List<CrochetRecipe> recipes = [];
  List<CrochetCounter> counters = [];
  List<WorkSession> sessions = [];
  WorkSession? activeSession;
  int? _nextSessionMaximumMinutes;
  int? get sessionMaximumMinutes => activeSession == null
      ? _nextSessionMaximumMinutes
      : activeSession!.maximumMinutes;
  final Map<(String, bool), List<int>> _counterUndo = {};
  bool isLoaded = false;
  bool get isRunning => activeSession?.isRunning ?? false;
  bool get isPaused => activeSession?.isPaused ?? false;
  Timer? _ticker;

  Future<void> load() async {
    final data = await _repository.load();
    stitches = data.stitches;
    rows = data.rows;
    elapsedSeconds = data.elapsedSeconds;
    projects = data.projects;
    recipes = data.recipes;
    counters = data.counters;
    sessions = data.sessions;
    activeSession = _findActiveSession();
    if (counters.isEmpty) {
      counters = [
        CrochetCounter(
          id: 'general-counter',
          name: 'Contador geral',
          stitches: data.stitches,
          rows: data.rows,
        ),
      ];
      await _repository.saveCrochetCounters(counters);
    }
    isLoaded = true;
    if (isRunning) _startTicker();
    await _syncSessionAlert();
    notifyListeners();
  }

  CrochetAppData createBackupSnapshot() => CrochetAppData(
    stitches: stitches,
    rows: rows,
    elapsedSeconds: elapsedSeconds,
    projects: List.unmodifiable(projects),
    recipes: List.unmodifiable(recipes),
    counters: List.unmodifiable(counters),
    sessions: List.unmodifiable(sessions),
  );

  Future<void> restoreBackup(
    CrochetAppData incoming, {
    required bool merge,
  }) async {
    final current = createBackupSnapshot();
    List<T> combine<T>(
      List<T> existing,
      List<T> restored,
      String Function(T) id,
    ) {
      if (!merge) return List<T>.from(restored);
      final byId = <String, T>{for (final item in existing) id(item): item};
      for (final item in restored) {
        byId[id(item)] = item;
      }
      return byId.values.toList();
    }

    final restored = CrochetAppData(
      stitches: merge ? incoming.stitches : incoming.stitches,
      rows: merge ? incoming.rows : incoming.rows,
      elapsedSeconds: merge ? incoming.elapsedSeconds : incoming.elapsedSeconds,
      projects: combine(projects, incoming.projects, (item) => item.id),
      recipes: combine(recipes, incoming.recipes, (item) => item.id),
      counters: combine(counters, incoming.counters, (item) => item.id),
      sessions: combine(sessions, incoming.sessions, (item) => item.id),
    );
    if (restored.counters.isEmpty) {
      throw StateError('Mantenha pelo menos um contador.');
    }
    if (restored.sessions.where((item) => item.endedAt == null).length > 1) {
      throw StateError('O backup contém mais de uma sessão ativa.');
    }
    _ticker?.cancel();
    try {
      await _repository.replaceAll(restored);
    } catch (_) {
      await _repository.replaceAll(current);
      rethrow;
    }
    stitches = restored.stitches;
    rows = restored.rows;
    elapsedSeconds = restored.elapsedSeconds;
    projects = restored.projects;
    recipes = restored.recipes;
    counters = restored.counters;
    sessions = restored.sessions;
    activeSession = _findActiveSession();
    _counterUndo.clear();
    if (isRunning) _startTicker();
    await _syncSessionAlert();
    notifyListeners();
  }

  CrochetCounter get generalCounter => counters.firstWhere(
    (counter) => counter.projectId == null,
    orElse: () =>
        const CrochetCounter(id: 'general-counter', name: 'Contador geral'),
  );

  Future<void> _persistCounterChanges() async {
    await _repository.saveCrochetCounters(counters);
    final general = generalCounter;
    stitches = general.stitches;
    rows = general.rows;
    await _repository.saveCounters(stitches: stitches, rows: rows);
    notifyListeners();
  }

  Future<void> addCounter(CrochetCounter counter) async {
    if (counter.name.trim().isEmpty) {
      throw ArgumentError('Informe um nome para o contador.');
    }
    if (counters.any((item) => item.id == counter.id)) {
      throw ArgumentError('Já existe um contador com esse identificador.');
    }
    counters = [...counters, counter];
    await _persistCounterChanges();
  }

  Future<void> updateCounter(CrochetCounter counter) async {
    counters = [
      for (final item in counters)
        if (item.id == counter.id) counter else item,
    ];
    await _persistCounterChanges();
  }

  Future<void> removeCounter(String id) async {
    if (counters.length <= 1) {
      throw StateError('Mantenha pelo menos um contador.');
    }
    counters = counters.where((item) => item.id != id).toList();
    _clearCounterHistory(id);
    await _persistCounterChanges();
  }

  Future<bool> adjustCounter(
    String id, {
    int stitchesDelta = 0,
    int rowsDelta = 0,
  }) async {
    final index = counters.indexWhere((item) => item.id == id);
    if (index < 0) return false;
    final current = counters[index];
    final next = current.copyWith(
      stitches: (current.stitches + stitchesDelta).clamp(0, 999999).toInt(),
      rows: (current.rows + rowsDelta).clamp(0, 999999).toInt(),
    );
    if (next.stitches == current.stitches && next.rows == current.rows) {
      return false;
    }
    if (next.stitches != current.stitches) {
      _rememberCounterValue(id, true, current.stitches);
    }
    if (next.rows != current.rows) {
      _rememberCounterValue(id, false, current.rows);
    }
    counters = [...counters]..[index] = next;
    await _persistCounterChanges();
    final crossedStitches = _crossedGoal(
      current.stitches,
      next.stitches,
      current.targetStitches,
    );
    return crossedStitches ||
        _crossedGoal(current.rows, next.rows, current.targetRows);
  }

  bool _crossedGoal(int before, int after, int? target) =>
      target != null && target > 0 && before < target && after >= target;

  void _rememberCounterValue(String id, bool isStitches, int value) {
    final history = _counterUndo.putIfAbsent((id, isStitches), () => <int>[]);
    history.add(value);
    if (history.length > 50) history.removeAt(0);
  }

  void _clearCounterHistory(String id) {
    _counterUndo.remove((id, true));
    _counterUndo.remove((id, false));
  }

  bool canUndoCounterMeasure(String id, bool isStitches) =>
      _counterUndo[(id, isStitches)]?.isNotEmpty ?? false;

  Future<void> updateCounterGoal(
    String id,
    bool isStitches,
    int? target,
  ) async {
    if (target != null && (target < 1 || target > 999999)) {
      throw ArgumentError.value(target, 'target');
    }
    final index = counters.indexWhere((item) => item.id == id);
    if (index < 0) return;
    final current = counters[index];
    counters = [...counters]
      ..[index] = isStitches
          ? current.copyWith(
              targetStitches: target,
              clearTargetStitches: target == null,
            )
          : current.copyWith(
              targetRows: target,
              clearTargetRows: target == null,
            );
    await _persistCounterChanges();
  }

  Future<void> resetCounterMeasure(String id, bool isStitches) async {
    final index = counters.indexWhere((item) => item.id == id);
    if (index < 0) return;
    final current = counters[index];
    if ((isStitches ? current.stitches : current.rows) == 0) return;
    _rememberCounterValue(
      id,
      isStitches,
      isStitches ? current.stitches : current.rows,
    );
    counters = [...counters]
      ..[index] = isStitches
          ? current.copyWith(stitches: 0)
          : current.copyWith(rows: 0);
    await _persistCounterChanges();
  }

  Future<void> undoCounterMeasure(String id, bool isStitches) async {
    final history = _counterUndo[(id, isStitches)];
    if (history == null || history.isEmpty) return;
    final index = counters.indexWhere((item) => item.id == id);
    if (index < 0) return;
    final current = counters[index];
    final previous = history.removeLast();
    counters = [...counters]
      ..[index] = isStitches
          ? current.copyWith(stitches: previous)
          : current.copyWith(rows: previous);
    await _persistCounterChanges();
  }

  Future<void> resetCounter(String id) async {
    final index = counters.indexWhere((item) => item.id == id);
    if (index < 0) {
      return;
    }
    final current = counters[index];
    if (current.stitches == 0 && current.rows == 0) return;
    if (current.stitches > 0) _rememberCounterValue(id, true, current.stitches);
    if (current.rows > 0) _rememberCounterValue(id, false, current.rows);
    counters = [...counters]..[index] = current.copyWith(stitches: 0, rows: 0);
    await _persistCounterChanges();
  }

  Future<void> changeCounters({
    int stitchesDelta = 0,
    int rowsDelta = 0,
  }) async {
    await adjustCounter(
      generalCounter.id,
      stitchesDelta: stitchesDelta,
      rowsDelta: rowsDelta,
    );
  }

  Future<void> resetCounters() => resetCounter(generalCounter.id);

  Future<void> saveProject(CrochetProject project) async {
    if (project.name.trim().isEmpty) {
      throw ArgumentError('O projeto precisa de um nome.');
    }
    final index = projects.indexWhere((item) => item.id == project.id);
    if (index == -1) {
      projects = [...projects, project];
    } else {
      projects = [
        for (var i = 0; i < projects.length; i++)
          if (i == index) project else projects[i],
      ];
    }
    notifyListeners();
    await _repository.saveProjects(projects);
  }

  Future<void> removeProject(String id) async {
    projects = projects.where((item) => item.id != id).toList();
    notifyListeners();
    await _repository.saveProjects(projects);
  }

  Future<void> saveRecipe(CrochetRecipe recipe) async {
    if (recipe.title.trim().isEmpty) {
      throw ArgumentError('A receita precisa de um título.');
    }
    final index = recipes.indexWhere((item) => item.id == recipe.id);
    if (index == -1) {
      recipes = [...recipes, recipe];
    } else {
      recipes = [
        for (var i = 0; i < recipes.length; i++)
          if (i == index) recipe else recipes[i],
      ];
    }
    notifyListeners();
    await _repository.saveRecipes(recipes);
  }

  Future<void> removeRecipe(String id) async {
    recipes = recipes.where((item) => item.id != id).toList();
    projects = [
      for (final project in projects)
        if (project.recipeId == id)
          CrochetProject(
            id: project.id,
            name: project.name,
            createdAt: project.createdAt,
            description: project.description,
            status: project.status,
            startedAt: project.startedAt,
            targetDate: project.targetDate,
            completedAt: project.completedAt,
            imagePaths: project.imagePaths,
            videoUrl: project.videoUrl,
            pdfPath: project.pdfPath,
          )
        else
          project,
    ];
    notifyListeners();
    await _repository.saveRecipes(recipes);
    await _repository.saveProjects(projects);
  }

  Future<void> toggleRecipeFavorite(CrochetRecipe recipe) => saveRecipe(
    CrochetRecipe(
      id: recipe.id,
      title: recipe.title,
      description: recipe.description,
      materials: recipe.materials,
      yarn: recipe.yarn,
      yarnQuantity: recipe.yarnQuantity,
      hook: recipe.hook,
      gauge: recipe.gauge,
      instructions: recipe.instructions,
      imagePaths: recipe.imagePaths,
      isFavorite: !recipe.isFavorite,
    ),
  );

  WorkSession? _findActiveSession() {
    for (final session in sessions.reversed) {
      if (session.endedAt == null) return session;
    }
    return null;
  }

  int get currentSessionSeconds =>
      activeSession?.elapsedSecondsAt(DateTime.now()) ?? 0;

  int get totalTrackedSeconds =>
      elapsedSeconds +
      sessions.fold(
        0,
        (total, session) => total + session.elapsedSecondsAt(DateTime.now()),
      );

  int trackedSecondsForProject(String? projectId) => sessions
      .where((session) => session.projectId == projectId)
      .fold(
        0,
        (total, session) => total + session.elapsedSecondsAt(DateTime.now()),
      );

  Future<void> startSession({String? projectId}) async {
    if (activeSession != null) {
      throw StateError(
        'Finalize ou retome a sessão atual antes de iniciar outra.',
      );
    }
    final now = DateTime.now();
    final session = WorkSession(
      id: now.microsecondsSinceEpoch.toString(),
      projectId: projectId,
      startedAt: now,
      resumedAt: now,
      maximumMinutes: _nextSessionMaximumMinutes,
    );
    sessions = [...sessions, session];
    activeSession = session;
    _nextSessionMaximumMinutes = null;
    await _saveSessionChanges();
    if (isRunning) _startTicker();
    notifyListeners();
  }

  Future<void> pauseSession() async {
    final current = activeSession;
    if (current == null || !current.isRunning) return;
    _ticker?.cancel();
    final updated = current.pause(DateTime.now());
    _replaceSession(updated);
    await _saveSessionChanges();
    notifyListeners();
  }

  Future<void> resumeSession() async {
    final current = activeSession;
    if (current == null || !current.isPaused) return;
    final updated = current.resume(DateTime.now());
    _replaceSession(updated);
    await _saveSessionChanges();
    if (isRunning) _startTicker();
    notifyListeners();
  }

  Future<void> finishSession() async {
    final current = activeSession;
    if (current == null) return;
    _ticker?.cancel();
    final updated = current.finish(DateTime.now());
    _replaceSession(updated);
    await _saveSessionChanges();
    notifyListeners();
  }

  Future<void> resetSession() async {
    final current = activeSession;
    if (current == null) return;
    _ticker?.cancel();
    sessions = sessions.where((session) => session.id != current.id).toList();
    activeSession = null;
    await _saveSessionChanges();
    notifyListeners();
  }

  Future<void> removeSession(String id) async {
    if (activeSession?.id == id) {
      await resetSession();
      return;
    }
    sessions = sessions.where((session) => session.id != id).toList();
    await _repository.saveSessions(sessions);
    notifyListeners();
  }

  Future<void> applyWidgetCounts(
    String id,
    String source,
    int stitches,
    int rows,
  ) async {
    final index = counters.indexWhere((counter) => counter.id == id);
    if (index < 0) return;
    final counter = counters[index];
    final sameSource = counter.widgetSource == source;
    final previousStitches = sameSource ? counter.widgetStitches : 0;
    final previousRows = sameSource ? counter.widgetRows : 0;
    if (stitches <= previousStitches && rows <= previousRows) return;
    counters = [...counters]
      ..[index] = counter.copyWith(
        stitches: (counter.stitches + stitches - previousStitches)
            .clamp(0, 999999)
            .toInt(),
        rows: (counter.rows + rows - previousRows).clamp(0, 999999).toInt(),
        widgetSource: source,
        widgetStitches: stitches,
        widgetRows: rows,
      );
    _clearCounterHistory(id);
    await _persistCounterChanges();
  }

  Future<void> setSessionMaximum(int? minutes) async {
    if (minutes != null && (minutes < 1 || minutes > 1440)) {
      throw ArgumentError.value(minutes, 'minutes');
    }
    final current = activeSession;
    if (current == null) {
      _nextSessionMaximumMinutes = minutes;
    } else {
      _replaceSession(current.withMaximumMinutes(minutes));
      await _saveSessionChanges();
    }
    notifyListeners();
  }

  Future<void> _saveSessionChanges() async {
    await _repository.saveSessions(sessions);
    await _syncSessionAlert();
  }

  Future<void> _syncSessionAlert() async {
    final current = activeSession;
    await onSessionAlertChanged?.call(current?.id, current?.alertTime);
  }

  void _replaceSession(WorkSession updated) {
    sessions = [
      for (final session in sessions)
        if (session.id == updated.id) updated else session,
    ];
    activeSession = updated.endedAt == null ? updated : null;
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      notifyListeners();
    });
  }

  /// Compatibility with the previous single stopwatch control.
  Future<void> toggleTimer({String? projectId}) async {
    if (activeSession == null) {
      await startSession(projectId: projectId);
    } else if (isRunning) {
      await pauseSession();
    } else {
      await resumeSession();
    }
  }

  String formatDuration(int seconds) {
    final h = seconds ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    final s = seconds % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  String get timeLabel => activeSession == null
      ? formatDuration(elapsedSeconds)
      : formatDuration(currentSessionSeconds);

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }
}
