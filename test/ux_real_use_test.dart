// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miau_croche/core/theme/app_theme.dart';
import 'package:miau_croche/domain/models.dart';
import 'package:miau_croche/presentation/screens/counter_screen.dart';
import 'package:miau_croche/presentation/screens/history_screen.dart';
import 'package:miau_croche/presentation/screens/home_screen.dart';
import 'package:miau_croche/presentation/screens/projects_screen.dart';
import 'package:miau_croche/presentation/screens/recipes_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    for (final family in ['Quicksand', 'Nunito']) {
      final loader = FontLoader(family)
        ..addFont(rootBundle.load('assets/fonts/$family.ttf'));
      await loader.load();
    }
  });

  group('Counter button stability and timer UX', () {
    testWidgets(
      'buttons stay at exact same positions across 9->10, 99->100 and 999->1000 with goals',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);

        var stitches = 9;
        var rows = 9;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark,
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) => CounterScreen(
                  counters: [
                    CrochetCounter(
                      id: 'c1',
                      name: 'Gola',
                      stitches: stitches,
                      rows: rows,
                      targetStitches: 10,
                      targetRows: 100,
                    ),
                  ],
                  selectedCounterId: 'c1',
                  projects: const [],
                  timeLabel: '01:23',
                  isRunning: true,
                  hasActiveSession: true,
                  maximumMinutes: null,
                  onSetMaximumMinutes: (_) async {},
                  onFinishTimer: () {},
                  onResetTimer: () {},
                  onSelectCounter: (_) {},
                  onAddCounter: () {},
                  onIncrementStitch: () async {
                    setState(() => stitches++);
                    return stitches == 10;
                  },
                  onDecrementStitch: () => setState(() => stitches--),
                  onIncrementRow: () async {
                    setState(() => rows++);
                    return rows == 100;
                  },
                  onDecrementRow: () => setState(() => rows--),
                  onUpdateGoal: (_, _, _) async {},
                  onResetMeasure: (_, _) async {},
                  onUndoStitch: () {},
                  onUndoRow: () {},
                  onToggleTimer: () {},
                  onReset: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        Map<String, Offset> buttonPositions() => {
          'stitch+': tester.getTopLeft(find.byTooltip('Aumentar pontos')),
          'stitch-': tester.getTopLeft(find.byTooltip('Diminuir pontos')),
          'stitchU': tester.getTopLeft(find.byTooltip('Desfazer pontos')),
          'row+': tester.getTopLeft(find.byTooltip('Aumentar carreiras')),
          'row-': tester.getTopLeft(find.byTooltip('Diminuir carreiras')),
          'rowU': tester.getTopLeft(find.byTooltip('Desfazer carreiras')),
          'pause': tester.getTopLeft(find.text('Pausar')),
          'finish': tester.getTopLeft(find.text('Encerrar')),
        };

        final baseline = buttonPositions();

        // 9 -> 10 (also reaches stitch goal)
        await tester.tap(find.byTooltip('Aumentar pontos'));
        await tester.pumpAndSettle();
        expect(buttonPositions(), baseline);

        // Goal options stay available right on the counter after snackbar.
        ScaffoldMessenger.of(
          tester.element(find.byType(CounterScreen)),
        ).clearSnackBars();
        await tester.pumpAndSettle();
        expect(find.byTooltip('Opções da meta de pontos'), findsOneWidget);

        // 99 -> 100
        final setState = tester.state<State>(find.byType(StatefulBuilder));
        // Jump via tapping isn't needed; re-render through same State.
        // ignore: invalid_use_of_protected_member
        setState.setState(() {
          stitches = 99;
          rows = 99;
        });
        await tester.pumpAndSettle();
        expect(buttonPositions(), baseline);

        await tester.tap(find.byTooltip('Aumentar pontos'));
        await tester.tap(find.byTooltip('Aumentar carreiras'));
        await tester.pumpAndSettle();
        expect(buttonPositions(), baseline);

        // 999 -> 1000
        // ignore: invalid_use_of_protected_member
        setState.setState(() {
          stitches = 999;
          rows = 999;
        });
        await tester.pumpAndSettle();
        expect(buttonPositions(), baseline);

        await tester.tap(find.byTooltip('Aumentar pontos'));
        await tester.tap(find.byTooltip('Aumentar carreiras'));
        await tester.pumpAndSettle();
        expect(buttonPositions(), baseline);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'reset actions live in secondary menu and require confirmation',
      (tester) async {
        var timerReset = false;
        var counterReset = false;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: CounterScreen(
                counters: const [CrochetCounter(id: 'c1', name: 'Cachecol')],
                selectedCounterId: 'c1',
                projects: const [],
                timeLabel: '05:00',
                isRunning: false,
                hasActiveSession: true,
                maximumMinutes: 15,
                onSetMaximumMinutes: (_) async {},
                onFinishTimer: () {},
                onResetTimer: () => timerReset = true,
                onSelectCounter: (_) {},
                onAddCounter: () {},
                onIncrementStitch: () async => false,
                onDecrementStitch: () {},
                onIncrementRow: () async => false,
                onDecrementRow: () {},
                onToggleTimer: () {},
                onReset: () => counterReset = true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Retomar'), findsOneWidget);
        expect(find.text('Encerrar'), findsOneWidget);
        expect(find.text('Zerar cronômetro'), findsNothing);
        expect(find.text('Zerar pontos e carreiras'), findsNothing);

        await tester.tap(find.byTooltip('Mais opções'));
        await tester.pumpAndSettle();
        expect(find.text('Zerar cronômetro'), findsOneWidget);
        expect(find.text('Zerar pontos e carreiras'), findsOneWidget);

        await tester.tap(find.text('Zerar cronômetro'));
        await tester.pumpAndSettle();
        expect(find.text('Zerar cronômetro?'), findsOneWidget);
        await tester.tap(find.text('Zerar'));
        await tester.pumpAndSettle();
        expect(timerReset, isTrue);

        await tester.tap(find.byTooltip('Mais opções'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Zerar pontos e carreiras'));
        await tester.pumpAndSettle();
        expect(find.text('Zerar contador?'), findsOneWidget);
        await tester.tap(find.text('Zerar'));
        await tester.pumpAndSettle();
        expect(counterReset, isTrue);
      },
    );
  });

  group('Secondary screens real-use UX', () {
    testWidgets('HomeScreen prioritizes resuming project and compacts stats', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: HomeScreen(
              stitches: 120,
              rows: 14,
              timeLabel: '02:15',
              projectCount: 3,
              recipeCount: 2,
              activeProjectName: 'Manta lilás',
              hasActiveSession: true,
              isRunning: true,
              onOpenCounter: () {},
              onOpenProjects: () {},
              onOpenRecipes: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Um ponto de cada vez.'), findsOneWidget);
      expect(find.text('Manta lilás'), findsOneWidget);
      expect(find.text('Retomar contador'), findsOneWidget);
      expect(find.text('120'), findsOneWidget);
      expect(find.text('14'), findsOneWidget);
      expect(find.text('02:15'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ProjectsScreen exposes direct Abrir contador button', (
      tester,
    ) async {
      CrochetProject? openedCounter;
      final project = CrochetProject(
        id: 'p1',
        name: 'Bolsa de praia',
        status: 'Em andamento',
        recipeId: 'r1',
        targetDate: DateTime(2026, 12, 31),
        createdAt: DateTime(2026, 12, 1),
      );
      const recipe = CrochetRecipe(id: 'r1', title: 'Ponto pipoca');

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: ProjectsScreen(
              projects: [project],
              recipes: [recipe],
              onAdd: () {},
              onOpen: (_) {},
              onEdit: (_) {},
              onWidget: null,
              onCounter: (p) => openedCounter = p,
              onReference: (_) {},
              onDelete: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Em andamento'), findsOneWidget);
      expect(find.text('Ponto pipoca'), findsOneWidget);
      expect(find.text('31/12/2026'), findsOneWidget);

      await tester.tap(find.byTooltip('Abrir contador'));
      await tester.pumpAndSettle();
      expect(openedCounter?.id, 'p1');
      expect(tester.takeException(), isNull);
    });

    testWidgets('RecipesScreen compacts favorites filter beside search', (
      tester,
    ) async {
      const fav = CrochetRecipe(
        id: 'r1',
        title: 'Gatinho',
        yarn: 'Amigurumi',
        hook: '2.5mm',
        instructions: ['Anel mágico', '6 pb'],
        isFavorite: true,
      );
      const other = CrochetRecipe(
        id: 'r2',
        title: 'Tapete',
        yarn: 'Barbante 6',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: RecipesScreen(
              recipes: [fav, other],
              onAdd: () {},
              onOpen: (_) {},
              onEdit: (_) {},
              onDelete: (_) {},
              onFavorite: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final searchRect = tester.getRect(find.byType(TextField));
      final filterRect = tester.getRect(
        find.byTooltip('Mostrar apenas favoritas'),
      );
      expect(filterRect.left, greaterThanOrEqualTo(searchRect.right));
      expect(find.text('Tapete'), findsOneWidget);

      await tester.tap(find.byTooltip('Mostrar apenas favoritas'));
      await tester.pumpAndSettle();
      expect(find.text('Gatinho'), findsOneWidget);
      expect(find.text('Tapete'), findsNothing);
      expect(find.text('2 etapas'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('HistoryScreen toggles between sessions and project totals', (
      tester,
    ) async {
      final now = DateTime(2026, 12, 28, 10);
      final project = CrochetProject(
        id: 'p1',
        name: 'Cardigã',
        status: 'Em andamento',
        createdAt: now,
      );
      final active = WorkSession(
        id: 's-active',
        projectId: 'p1',
        startedAt: now,
        resumedAt: now,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: HistoryScreen(
              projects: [project],
              sessions: [active],
              activeSession: active,
              totalSeconds: 180,
              onStart: (_) {},
              onPause: () {},
              onResume: () {},
              onFinish: () {},
              onDelete: (_) {},
              formatDuration: (s) => '${s}s',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Pausar'), findsOneWidget);
      expect(find.text('Encerrar'), findsOneWidget);
      expect(find.byTooltip('Excluir sessão'), findsOneWidget);

      await tester.tap(find.text('Por projeto'));
      await tester.pumpAndSettle();
      expect(find.text('1 sessões • Em andamento'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
