// ignore_for_file: deprecated_member_use

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miau_croche/app.dart';
import 'package:miau_croche/data/attachment_store.dart';
import 'package:miau_croche/data/crochet_repository.dart';
import 'package:miau_croche/domain/models.dart';
import 'package:miau_croche/presentation/screens/crochet_details_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _video = 'https://youtu.be/abc';
const _videoInPhotos = 'https://www.youtube.com/watch?v=xyz';
const _pdf = 'miau-local:fixture.pdf';
const _photo = 'miau-local:fixture.png';

class _PhotoStore extends AttachmentStore {
  @override
  Future<Uint8List?> read(String reference, {int? maxBytes}) async =>
      reference == _photo
      ? base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4v+8OAAVZApoaYiI3AAAAAElFTkSuQmCC',
        )
      : null;
}

void main() {
  test('accepts clean web references and rejects credentials and schemes', () {
    expect(safeCrochetWebReference(_video)?.host, 'youtu.be');
    for (final input in [
      'javascript:alert(1)',
      'file:///secret',
      'https://example.test:password@evil.test/a',
      'https://example.test/a\\b',
    ]) {
      expect(safeCrochetWebReference(input), isNull);
    }
  });

  testWidgets('project attachments work without a linked recipe', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(600, 1300));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final opened = <String>[];
    var editing = false;
    var counter = false;
    await tester.pumpWidget(
      MaterialApp(
        home: CrochetProjectDetails(
          project: CrochetProject(
            id: 'blank-recipe',
            name: 'Cachecol de teste',
            description: 'Montar 12 pontos',
            createdAt: DateTime(2026, 1, 5),
            targetDate: DateTime(2026, 1, 20),
            videoUrl: _video,
            pdfPath: _pdf,
            imagePaths: const [_video, _videoInPhotos, _photo],
          ),
          store: _PhotoStore(),
          onEdit: () => editing = true,
          onCounter: () => counter = true,
          onReference: opened.add,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sem receita vinculada'), findsOneWidget);
    expect(find.text('Prazo: 20/01/2026'), findsOneWidget);
    expect(find.text('Montar 12 pontos'), findsOneWidget);
    expect(find.text('Abrir link de vídeo anexado'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    expect(tester.widget<Image>(find.byType(Image)).image, isA<MemoryImage>());

    await tester.tap(find.text('Abrir vídeo'));
    await tester.tap(find.text('Abrir PDF'));
    await tester.tap(find.text('Abrir link de vídeo anexado'));
    expect(opened, [_video, _pdf, _videoInPhotos]);
    await tester.tap(find.text('Editar'));
    await tester.tap(find.text('Abrir no contador'));
    expect(editing && counter, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('real app opens project and linked recipe in reading mode', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(600, 1300));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    final repo = LocalCrochetRepository();
    const recipe = CrochetRecipe(
      id: 'recipe',
      title: 'Receita de teste',
      materials: ['Fio de algodão'],
      instructions: ['Faça 8 correntinhas'],
    );
    await repo.saveRecipes([recipe]);
    await repo.saveProjects([
      CrochetProject(
        id: 'project',
        name: 'Projeto de teste',
        createdAt: DateTime(2026),
        recipeId: recipe.id,
      ),
    ]);
    await tester.pumpWidget(const MiauCrocheApp());
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Projetos'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Projeto de teste'));
    await tester.pumpAndSettle();
    expect(find.byType(CrochetProjectDetails), findsOneWidget);
    expect(find.text('Editar projeto'), findsNothing);
    await tester.tap(find.text('Editar'));
    await tester.pumpAndSettle();
    expect(find.text('Editar projeto'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(find.byType(CrochetProjectDetails), findsOneWidget);
    await tester.tap(find.text('Receita de teste'));
    await tester.pumpAndSettle();
    expect(find.byType(CrochetRecipeDetails), findsOneWidget);
    expect(find.text('• Fio de algodão'), findsOneWidget);
    expect(find.text('1. Faça 8 correntinhas'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abrir no contador'));
    await tester.pumpAndSettle();
    expect(
      find.text('Crie contadores independentes para cada peça ou etapa.'),
      findsNothing,
    );
    expect(
      (await repo.load()).counters.any((c) => c.projectId == 'project'),
      isTrue,
    );
    expect(find.text('Desfazer última ação'), findsNothing);
    expect(find.text('Ver projeto'), findsNothing);

    final undoStitches = find.byWidgetPredicate(
      (widget) => widget is IconButton && widget.tooltip == 'Desfazer pontos',
    );

    Future<void> pressCounter(String label) async {
      await tester.tap(find.byTooltip(label));
      await tester.pumpAndSettle();
    }

    expect(tester.widget<IconButton>(undoStitches).onPressed, isNull);
    await pressCounter('Aumentar pontos');
    await pressCounter('Aumentar carreiras');
    await pressCounter('Aumentar pontos');
    await pressCounter('Desfazer carreiras');
    var saved = (await repo.load()).counters.firstWhere(
      (c) => c.projectId == 'project',
    );
    expect((saved.stitches, saved.rows), (2, 0));
    await pressCounter('Desfazer pontos');
    saved = (await repo.load()).counters.firstWhere(
      (c) => c.projectId == 'project',
    );
    expect((saved.stitches, saved.rows), (1, 0));

    await tester.tap(find.text('Ver receita'));
    await tester.pumpAndSettle();
    expect(find.byType(CrochetRecipeDetails), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Projeto: Projeto de teste'), findsOneWidget);
    expect(tester.widget<IconButton>(undoStitches).onPressed, isNotNull);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Receitas'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Receita de teste'));
    await tester.pumpAndSettle();
    expect(find.byType(CrochetRecipeDetails), findsOneWidget);
    expect(find.text('Editar receita'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
  testWidgets('unlinked counter opens own project references and returns', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(600, 1300));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    final repo = LocalCrochetRepository();
    await repo.saveProjects([
      CrochetProject(
        id: 'video-project',
        name: 'Xale',
        createdAt: DateTime(2026),
        videoUrl: _video,
      ),
    ]);
    await tester.pumpWidget(const MiauCrocheApp());
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Projetos'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xale'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abrir no contador'));
    await tester.pumpAndSettle();
    expect(find.text('Ver receita'), findsNothing);
    await tester.tap(find.text('Ver projeto'));
    await tester.pumpAndSettle();
    expect(find.byType(CrochetProjectDetails), findsOneWidget);
    expect(find.text('Abrir vídeo'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Projeto: Xale'), findsOneWidget);
  });
}
