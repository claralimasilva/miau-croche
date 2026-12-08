import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/crochet_repository.dart';
import '../domain/models.dart';

class CrochetAppState extends ChangeNotifier {
  CrochetAppState(this._repository);
  final CrochetRepository _repository;
  int stitches = 0;
  int rows = 0;
  int elapsedSeconds = 0;
  List<CrochetProject> projects = [];
  List<CrochetRecipe> recipes = [];
  bool isLoaded = false;
  bool isRunning = false;
  Timer? _ticker;

  Future<void> load() async {
    final data = await _repository.load();
    stitches = data.stitches; rows = data.rows; elapsedSeconds = data.elapsedSeconds;
    projects = data.projects; recipes = data.recipes; isLoaded = true;
    notifyListeners();
  }
  Future<void> changeCounters({int stitchesDelta = 0, int rowsDelta = 0}) async {
    stitches = (stitches + stitchesDelta).clamp(0, 999999).toInt();
    rows = (rows + rowsDelta).clamp(0, 999999).toInt();
    notifyListeners();
    await _repository.saveCounters(stitches: stitches, rows: rows);
  }
  Future<void> resetCounters() async {
    stitches = 0; rows = 0; notifyListeners();
    await _repository.saveCounters(stitches: 0, rows: 0);
  }
  Future<void> addProject(String name) async {
    projects = [...projects, CrochetProject(id: DateTime.now().microsecondsSinceEpoch.toString(), name: name, createdAt: DateTime.now())];
    notifyListeners(); await _repository.saveProjects(projects);
  }
  Future<void> removeProject(String id) async {
    projects = projects.where((e) => e.id != id).toList();
    notifyListeners(); await _repository.saveProjects(projects);
  }
  Future<void> addRecipe(String title) async {
    recipes = [...recipes, CrochetRecipe(id: DateTime.now().microsecondsSinceEpoch.toString(), title: title)];
    notifyListeners(); await _repository.saveRecipes(recipes);
  }
  Future<void> removeRecipe(String id) async {
    recipes = recipes.where((e) => e.id != id).toList();
    notifyListeners(); await _repository.saveRecipes(recipes);
  }
  void toggleTimer() {
    if (isRunning) { _ticker?.cancel(); isRunning = false; _persistTime(); notifyListeners(); return; }
    isRunning = true;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      elapsedSeconds++; notifyListeners();
      if (elapsedSeconds % 10 == 0) _persistTime();
    });
    notifyListeners();
  }
  Future<void> _persistTime() => _repository.saveElapsedSeconds(elapsedSeconds);
  String get timeLabel {
    final h = elapsedSeconds ~/ 3600; final m = (elapsedSeconds % 3600) ~/ 60; final s = elapsedSeconds % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }
  @override
  void dispose() { _ticker?.cancel(); _persistTime(); super.dispose(); }
}
