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
    stitches = data.stitches;
    rows = data.rows;
    elapsedSeconds = data.elapsedSeconds;
    projects = data.projects;
    recipes = data.recipes;
    isLoaded = true;
    notifyListeners();
  }

  Future<void> changeCounters({int stitchesDelta = 0, int rowsDelta = 0}) async {
    stitches = (stitches + stitchesDelta).clamp(0, 999999).toInt();
    rows = (rows + rowsDelta).clamp(0, 999999).toInt();
    notifyListeners();
    await _repository.saveCounters(stitches: stitches, rows: rows);
  }

  Future<void> resetCounters() async {
    stitches = 0;
    rows = 0;
    notifyListeners();
    await _repository.saveCounters(stitches: 0, rows: 0);
  }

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
          )
        else
          project,
    ];
    notifyListeners();
    await _repository.saveRecipes(recipes);
    await _repository.saveProjects(projects);
  }

  Future<void> toggleRecipeFavorite(CrochetRecipe recipe) =>
      saveRecipe(CrochetRecipe(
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
      ));

  void toggleTimer() {
    if (isRunning) {
      _ticker?.cancel();
      isRunning = false;
      _persistTime();
      notifyListeners();
      return;
    }
    isRunning = true;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      elapsedSeconds++;
      notifyListeners();
      if (elapsedSeconds % 10 == 0) _persistTime();
    });
    notifyListeners();
  }

  Future<void> _persistTime() => _repository.saveElapsedSeconds(elapsedSeconds);

  String get timeLabel {
    final h = elapsedSeconds ~/ 3600;
    final m = (elapsedSeconds % 3600) ~/ 60;
    final s = elapsedSeconds % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _persistTime();
    super.dispose();
  }
}
