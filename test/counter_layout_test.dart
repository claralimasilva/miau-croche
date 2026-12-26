// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miau_croche/domain/models.dart';
import 'package:miau_croche/presentation/screens/counter_screen.dart';
import 'package:miau_croche/presentation/rolling_counter_digits.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    for (final family in ['Quicksand', 'Nunito']) {
      final loader = FontLoader(family)
        ..addFont(rootBundle.load('assets/fonts/$family.ttf'));
      await loader.load();
    }
  });

  Future<void> openCounter(
    WidgetTester tester,
    Size size, {
    double textScale = 1,
    int initialStitches = 2,
    int initialRows = 5,
    bool showGoals = false,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    var stitches = initialStitches;
    var rows = initialRows;
    int? stitchGoal = showGoals ? 56 : null;
    int? rowGoal = showGoals ? 56 : null;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark, fontFamily: 'Nunito'),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => CounterScreen(
              counters: [
                CrochetCounter(
                  id: 'atual',
                  name: 'Geral',
                  stitches: stitches,
                  rows: rows,
                  targetStitches: stitchGoal,
                  targetRows: rowGoal,
                ),
              ],
              selectedCounterId: 'atual',
              projects: const [],
              timeLabel: '00:00',
              isRunning: false,
              hasActiveSession: false,
              maximumMinutes: null,
              onSetMaximumMinutes: (_) async {},
              onFinishTimer: () {},
              onResetTimer: () {},
              onSelectCounter: (_) {},
              onAddCounter: () {},
              onIncrementStitch: () async {
                setState(() => stitches++);
                return stitches == stitchGoal;
              },
              onDecrementStitch: () => setState(() => stitches--),
              onIncrementRow: () async {
                setState(() => rows++);
                return false;
              },
              onDecrementRow: () => setState(() => rows--),
              onUpdateGoal: (_, isStitches, value) async {
                setState(() {
                  if (isStitches) {
                    stitchGoal = value;
                  } else {
                    rowGoal = value;
                  }
                });
              },
              onResetMeasure: (_, isStitches) async {
                setState(() {
                  if (isStitches) {
                    stitches = 0;
                  } else {
                    rows = 0;
                  }
                });
              },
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
  }

  Finder counterFor(String title) =>
      find.ancestor(of: find.text(title), matching: find.byType(Card)).first;

  RollingCounterDigits number(WidgetTester tester, String title) =>
      tester.widget<RollingCounterDigits>(
        find.descendant(
          of: counterFor(title),
          matching: find.byType(RollingCounterDigits),
        ),
      );

  Finder action(String title, IconData icon) => find.ancestor(
    of: find.descendant(of: counterFor(title), matching: find.byIcon(icon)),
    matching: find.byType(IconButton),
  );

  testWidgets('both counters fit without scrolling or reducing controls', (
    tester,
  ) async {
    await openCounter(tester, const Size(390, 640), showGoals: true);

    expect(find.text('Desfazer última ação'), findsNothing);
    final stitches = tester.getRect(counterFor('Pontos'));
    final rows = tester.getRect(counterFor('Carreiras'));
    expect(stitches.right, lessThanOrEqualTo(rows.left));
    expect(stitches.top, rows.top);
    for (final title in ['Pontos', 'Carreiras']) {
      for (final icon in [Icons.add, Icons.remove, Icons.undo_rounded]) {
        final button = action(title, icon);
        expect(button.hitTestable(), findsOneWidget);
        final size = tester.getSize(button);
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
      }
      expect(tester.widget<Text>(find.text(title)).style!.fontSize, 17);
    }
    expect(number(tester, 'Pontos').style.fontSize, 52);
    expect(number(tester, 'Carreiras').style.fontSize, 52);
    for (final title in ['Pontos', 'Carreiras']) {
      final label = tester.widget<Text>(
        find.descendant(of: counterFor(title), matching: find.text('/56')),
      );
      expect(label.style!.fontSize, 18);
    }

    await tester.tap(action('Pontos', Icons.add));
    await tester.pumpAndSettle();
    expect(number(tester, 'Pontos').value, 3);
    expect(number(tester, 'Carreiras').value, 5);
    await tester.tap(action('Carreiras', Icons.remove));
    await tester.pumpAndSettle();
    expect(number(tester, 'Pontos').value, 3);
    expect(number(tester, 'Carreiras').value, 4);
    expect(tester.takeException(), isNull);
  });

  testWidgets('expanded text on a narrow viewport stacks without overflow', (
    tester,
  ) async {
    await openCounter(
      tester,
      const Size(300, 900),
      textScale: 2,
      initialStitches: 9999,
      showGoals: true,
    );
    final stitches = tester.getRect(counterFor('Pontos'));
    final rows = tester.getRect(counterFor('Carreiras'));
    expect(stitches.left, rows.left);
    expect(stitches.bottom, lessThan(rows.top));
    expect(tester.takeException(), isNull);
  });

  testWidgets('count tap edits its goal and exposes reset actions', (
    tester,
  ) async {
    await openCounter(tester, const Size(390, 850));
    await tester.tap(find.text('2'));
    await tester.pumpAndSettle();
    expect(find.text('Meta de pontos'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '3');
    await tester.tap(find.text('Salvar meta'));
    await tester.pumpAndSettle();
    expect(number(tester, 'Pontos').value, 2);
    expect(find.text('/3'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);

    await tester.tap(action('Pontos', Icons.add));
    await tester.pumpAndSettle();
    expect(find.text('Você atingiu a meta de pontos!'), findsOneWidget);
    await tester.tap(find.text('Opções'));
    await tester.pumpAndSettle();
    expect(find.text('Editar meta'), findsOneWidget);
    expect(find.text('Continuar contando'), findsOneWidget);
    await tester.tap(find.text('Zerar só pontos'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Zerar'));
    await tester.pumpAndSettle();
    expect(number(tester, 'Pontos').value, 0);
    expect(find.text('/3'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
  });

  testWidgets('desktop fits six-digit results next to each other', (
    tester,
  ) async {
    await openCounter(
      tester,
      const Size(1440, 900),
      initialStitches: 999999,
      initialRows: 999998,
    );
    final stitches = tester.getRect(counterFor('Pontos'));
    final rows = tester.getRect(counterFor('Carreiras'));
    expect(stitches.right, lessThanOrEqualTo(rows.left));
    expect(stitches.top, rows.top);
    expect(tester.takeException(), isNull);
  });
}
