import 'package:flutter_test/flutter_test.dart';
import 'package:miau_croche/domain/models.dart';

void main() {
  group('domain model serialization', () {
    test('project preserves its fields', () {
      final value = CrochetProject(
        id: 'p1',
        name: 'Bolsa',
        createdAt: DateTime.utc(2026, 12, 8),
        description: 'Bolsa de fio',
        recipeId: 'r1',
      );
      final restored = CrochetProject.fromJson(value.toJson());
      expect(restored.id, value.id);
      expect(restored.name, value.name);
      expect(restored.description, value.description);
      expect(restored.recipeId, value.recipeId);
      expect(restored.createdAt, value.createdAt);
    });
    test('recipe preserves lists and metadata', () {
      const value = CrochetRecipe(
        id: 'r1',
        title: 'Sousplat',
        materials: ['fio', 'agulha'],
        yarn: 'Algodão',
        hook: '3,5 mm',
        instructions: ['anel mágico'],
        imagePaths: ['photo.jpg'],
        isFavorite: true,
      );
      final restored = CrochetRecipe.fromJson(value.toJson());
      expect(restored.materials, value.materials);
      expect(restored.instructions, value.instructions);
      expect(restored.imagePaths, value.imagePaths);
      expect(restored.isFavorite, isTrue);
    });
    test('counter preserves target and project association', () {
      const value = CrochetCounter(
        id: 'c1',
        name: 'Corpo',
        projectId: 'p1',
        stitches: 18,
        rows: 4,
        targetStitches: 50,
        targetRows: 12,
      );
      final restored = CrochetCounter.fromJson(value.toJson());
      expect(restored.projectId, 'p1');
      expect(restored.stitches, 18);
      expect(restored.targetRows, 12);
    });
    test('work session preserves duration and timestamps', () {
      final value = WorkSession(
        id: 's1',
        projectId: 'p1',
        startedAt: DateTime.utc(2026, 12, 8, 10),
        endedAt: DateTime.utc(2026, 12, 8, 11),
        durationSeconds: 3600,
      );
      final restored = WorkSession.fromJson(value.toJson());
      expect(restored.durationSeconds, 3600);
      expect(restored.projectId, 'p1');
      expect(restored.endedAt, value.endedAt);
    });
  });
}
