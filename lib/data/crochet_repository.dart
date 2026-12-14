import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/models.dart';

class CrochetAppData {
  const CrochetAppData({
    this.stitches = 0,
    this.rows = 0,
    this.elapsedSeconds = 0,
    this.projects = const [],
    this.recipes = const [],
    this.counters = const [],
    this.sessions = const [],
  });

  final int stitches;
  final int rows;
  final int elapsedSeconds;
  final List<CrochetProject> projects;
  final List<CrochetRecipe> recipes;
  final List<CrochetCounter> counters;
  final List<WorkSession> sessions;
}

abstract interface class CrochetRepository {
  Future<CrochetAppData> load();
  Future<void> saveCounters({required int stitches, required int rows});
  Future<void> saveElapsedSeconds(int seconds);
  Future<void> saveProjects(List<CrochetProject> projects);
  Future<void> saveRecipes(List<CrochetRecipe> recipes);
  Future<void> saveCrochetCounters(List<CrochetCounter> counters);
  Future<void> saveSessions(List<WorkSession> sessions);
  Future<void> replaceAll(CrochetAppData data);
}

class LocalCrochetRepository implements CrochetRepository {
  LocalCrochetRepository({SharedPreferences? preferences})
    : _preferences = preferences;

  static const _projectsKey = 'miau_croche.projects.v1';
  static const _recipesKey = 'miau_croche.recipes.v1';
  static const _stitchesKey = 'miau_croche.stitches.v1';
  static const _rowsKey = 'miau_croche.rows.v1';
  static const _secondsKey = 'miau_croche.seconds.v1';
  static const _countersKey = 'miau_croche.counters.v1';
  static const _sessionsKey = 'miau_croche.sessions.v1';

  SharedPreferences? _preferences;
  Future<SharedPreferences> get _prefs async =>
      _preferences ??= await SharedPreferences.getInstance();

  @override
  Future<CrochetAppData> load() async {
    final prefs = await _prefs;
    final projects = _readProjects(prefs);
    final recipes = _readRecipes(prefs);
    final stitches =
        prefs.getInt(_stitchesKey) ?? prefs.getInt('stitches') ?? 0;
    final rows = prefs.getInt(_rowsKey) ?? prefs.getInt('rows') ?? 0;
    final seconds = prefs.getInt(_secondsKey) ?? prefs.getInt('seconds') ?? 0;
    final counters = _readCounters(prefs, stitches, rows);
    final sessions = _readSessions(prefs);
    if (!prefs.containsKey(_countersKey) && counters.isNotEmpty) {
      await saveCrochetCounters(counters);
    }

    if (!prefs.containsKey(_projectsKey) && prefs.containsKey('projects')) {
      await saveProjects(projects);
    }
    if (!prefs.containsKey(_recipesKey) && prefs.containsKey('recipes')) {
      await saveRecipes(recipes);
    }
    if (!prefs.containsKey(_stitchesKey) || !prefs.containsKey(_rowsKey)) {
      await saveCounters(stitches: stitches, rows: rows);
    }
    if (!prefs.containsKey(_secondsKey)) {
      await saveElapsedSeconds(seconds);
    }

    return CrochetAppData(
      stitches: stitches,
      rows: rows,
      elapsedSeconds: seconds,
      projects: projects,
      recipes: recipes,
      counters: counters,
      sessions: sessions,
    );
  }

  @override
  Future<void> replaceAll(CrochetAppData data) async {
    await saveProjects(data.projects);
    await saveRecipes(data.recipes);
    await saveCrochetCounters(data.counters);
    await saveSessions(data.sessions);
    await saveCounters(stitches: data.stitches, rows: data.rows);
    await saveElapsedSeconds(data.elapsedSeconds);
  }

  List<CrochetProject> _readProjects(SharedPreferences prefs) {
    final raw = prefs.getString(_projectsKey);
    if (raw != null) {
      try {
        return (jsonDecode(raw) as List)
            .map((e) => CrochetProject.fromJson(e as Map<String, dynamic>))
            .toList();
      } on FormatException {
        return [];
      } on TypeError {
        return [];
      }
    }
    return (prefs.getStringList('projects') ?? [])
        .asMap()
        .entries
        .map(
          (e) => CrochetProject(
            id: 'legacy-project-${e.key}',
            name: e.value,
            createdAt: DateTime.fromMillisecondsSinceEpoch(0),
          ),
        )
        .toList();
  }

  List<CrochetRecipe> _readRecipes(SharedPreferences prefs) {
    final raw = prefs.getString(_recipesKey);
    if (raw != null) {
      try {
        return (jsonDecode(raw) as List)
            .map((e) => CrochetRecipe.fromJson(e as Map<String, dynamic>))
            .toList();
      } on FormatException {
        return [];
      } on TypeError {
        return [];
      }
    }
    return (prefs.getStringList('recipes') ?? [])
        .asMap()
        .entries
        .map((e) => CrochetRecipe(id: 'legacy-recipe-${e.key}', title: e.value))
        .toList();
  }

  List<WorkSession> _readSessions(SharedPreferences prefs) {
    final raw = prefs.getString(_sessionsKey);
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List)
          .map((item) => WorkSession.fromJson(item as Map<String, dynamic>))
          .toList();
    } on FormatException {
      return [];
    } on TypeError {
      return [];
    }
  }

  @override
  Future<void> saveSessions(List<WorkSession> sessions) async {
    final prefs = await _prefs;
    await prefs.setString(
      _sessionsKey,
      jsonEncode(sessions.map((session) => session.toJson()).toList()),
    );
  }

  List<CrochetCounter> _readCounters(
    SharedPreferences prefs,
    int stitches,
    int rows,
  ) {
    final raw = prefs.getString(_countersKey);
    if (raw != null) {
      try {
        return (jsonDecode(raw) as List)
            .map((e) => CrochetCounter.fromJson(e as Map<String, dynamic>))
            .toList();
      } on FormatException {
        return [];
      } on TypeError {
        return [];
      }
    }
    if (stitches == 0 && rows == 0) return [];
    return [
      CrochetCounter(
        id: 'legacy-general-counter',
        name: 'Contador geral',
        stitches: stitches,
        rows: rows,
      ),
    ];
  }

  @override
  Future<void> saveCrochetCounters(List<CrochetCounter> counters) async {
    final prefs = await _prefs;
    await prefs.setString(
      _countersKey,
      jsonEncode(counters.map((e) => e.toJson()).toList()),
    );
  }

  @override
  Future<void> saveCounters({required int stitches, required int rows}) async {
    final prefs = await _prefs;
    await prefs.setInt(_stitchesKey, stitches);
    await prefs.setInt(_rowsKey, rows);
  }

  @override
  Future<void> saveElapsedSeconds(int seconds) async {
    final prefs = await _prefs;
    await prefs.setInt(_secondsKey, seconds);
  }

  @override
  Future<void> saveProjects(List<CrochetProject> projects) async {
    final prefs = await _prefs;
    await prefs.setString(
      _projectsKey,
      jsonEncode(projects.map((e) => e.toJson()).toList()),
    );
  }

  @override
  Future<void> saveRecipes(List<CrochetRecipe> recipes) async {
    final prefs = await _prefs;
    await prefs.setString(
      _recipesKey,
      jsonEncode(recipes.map((e) => e.toJson()).toList()),
    );
  }
}
