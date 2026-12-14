import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:miau_croche/data/crochet_repository.dart';
import 'package:miau_croche/domain/models.dart';
import 'package:miau_croche/presentation/app_state.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('project and recipe CRUD persist complete data', () async {
    final state = CrochetAppState(LocalCrochetRepository());
    await state.load();
    final now = DateTime.utc(2026, 12, 8);
    const recipe = CrochetRecipe(
      id: 'recipe-1',
      title: 'Bolsa de crochê',
      description: 'Bolsa estruturada',
      materials: ['2 novelos', 'agulha'],
      yarn: 'Fio de malha',
      yarnQuantity: '2 novelos de 500 g',
      hook: '7 mm',
      gauge: '10 x 10 cm',
      instructions: ['Fundo', 'Laterais', 'Alças'],
      imagePaths: ['https://example.com/bolsa.jpg'],
    );
    await state.saveRecipe(recipe);
    final project = CrochetProject(
      id: 'project-1',
      name: 'Minha bolsa',
      createdAt: now,
      description: 'Presente',
      recipeId: recipe.id,
      status: 'Em andamento',
      startedAt: now,
      targetDate: now.add(const Duration(days: 7)),
      imagePaths: ['file:///photos/progresso.jpg'],
    );
    await state.saveProject(project);

    expect(state.recipes.single.yarnQuantity, '2 novelos de 500 g');
    expect(state.recipes.single.instructions, ['Fundo', 'Laterais', 'Alças']);
    expect(state.projects.single.recipeId, recipe.id);
    expect(state.projects.single.status, 'Em andamento');

    await state.saveProject(
      CrochetProject(
        id: project.id,
        name: 'Bolsa atualizada',
        createdAt: project.createdAt,
        recipeId: recipe.id,
        status: 'Concluído',
        completedAt: now,
      ),
    );
    expect(state.projects.single.name, 'Bolsa atualizada');
    expect(state.projects.single.status, 'Concluído');

    await state.toggleRecipeFavorite(recipe);
    expect(state.recipes.single.isFavorite, isTrue);

    await state.removeRecipe(recipe.id);
    expect(state.recipes, isEmpty);
    expect(state.projects.single.recipeId, isNull);

    final persisted = await LocalCrochetRepository().load();
    expect(persisted.recipes, isEmpty);
    expect(persisted.projects.single.name, 'Bolsa atualizada');
    state.dispose();
  });

  test('rejects projects and recipes without names', () async {
    final state = CrochetAppState(LocalCrochetRepository());
    await state.load();
    await expectLater(
      state.saveProject(
        CrochetProject(id: 'p', name: ' ', createdAt: DateTime.utc(2026)),
      ),
      throwsArgumentError,
    );
    await expectLater(
      state.saveRecipe(const CrochetRecipe(id: 'r', title: '')),
      throwsArgumentError,
    );
    state.dispose();
  });
}
