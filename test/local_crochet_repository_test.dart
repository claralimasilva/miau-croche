import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:miau_croche/data/crochet_repository.dart';
import 'package:miau_croche/domain/models.dart';

void main() {
  group('LocalCrochetRepository', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));
    test('loads empty data with safe defaults', () async {
      final data = await LocalCrochetRepository().load();
      expect(data.stitches, 0);
      expect(data.rows, 0);
      expect(data.elapsedSeconds, 0);
      expect(data.projects, isEmpty);
      expect(data.recipes, isEmpty);
    });
    test('migrates values from the first app version', () async {
      SharedPreferences.setMockInitialValues({
        'stitches': 21,
        'rows': 5,
        'seconds': 90,
        'projects': ['Bolsa'],
        'recipes': ['Ponto alto'],
      });
      final data = await LocalCrochetRepository().load();
      expect(data.stitches, 21);
      expect(data.rows, 5);
      expect(data.elapsedSeconds, 90);
      expect(data.projects.single.name, 'Bolsa');
      expect(data.recipes.single.title, 'Ponto alto');
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('miau_croche.projects.v1'), isNotNull);
      expect(prefs.getString('miau_croche.recipes.v1'), isNotNull);
    });
    test('round-trips projects, recipes and counters', () async {
      final repo = LocalCrochetRepository();
      final project = CrochetProject(
        id: 'p1',
        name: 'Manta',
        createdAt: DateTime.utc(2026, 12, 8),
      );
      const recipe = CrochetRecipe(id: 'r1', title: 'Flor');
      await repo.saveProjects([project]);
      await repo.saveRecipes([recipe]);
      await repo.saveCounters(stitches: 12, rows: 3);
      await repo.saveElapsedSeconds(120);
      final data = await repo.load();
      expect(data.projects.single.name, 'Manta');
      expect(data.recipes.single.title, 'Flor');
      expect(data.stitches, 12);
      expect(data.rows, 3);
      expect(data.elapsedSeconds, 120);
    });
  });
}
