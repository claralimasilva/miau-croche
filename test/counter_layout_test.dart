import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miau_croche/domain/models.dart';
import 'package:miau_croche/presentation/screens/counter_screen.dart';

void main() {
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
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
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
                  targetStitches: showGoals ? 999999 : null,
                  targetRows: showGoals ? 999999 : null,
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
              onIncrementStitch: () => setState(() => stitches++),
              onDecrementStitch: () => setState(() => stitches--),
              onIncrementRow: () => setState(() => rows++),
              onDecrementRow: () => setState(() => rows--),
              onUndo: () {},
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

  Finder action(String title, IconData icon) => find.ancestor(
    of: find.descendant(of: counterFor(title), matching: find.byIcon(icon)),
    matching: find.byType(IconButton),
  );

  testWidgets('both counters fit without scrolling or reducing controls', (
    tester,
  ) async {
    await openCounter(tester, const Size(390, 640), showGoals: true);

    final stitches = tester.getRect(counterFor('Pontos'));
    final rows = tester.getRect(counterFor('Carreiras'));
    expect(stitches.right, lessThanOrEqualTo(rows.left));
    expect(stitches.top, rows.top);
    for (final title in ['Pontos', 'Carreiras']) {
      for (final icon in [Icons.add, Icons.remove]) {
        final button = action(title, icon);
        expect(button.hitTestable(), findsOneWidget);
        final size = tester.getSize(button);
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
      }
      expect(tester.widget<Text>(find.text(title)).style!.fontSize, 17);
    }
    expect(tester.widget<Text>(find.text('2')).style!.fontSize, 52);
    expect(tester.widget<Text>(find.text('5')).style!.fontSize, 52);

    await tester.tap(action('Pontos', Icons.add));
    await tester.pumpAndSettle();
    expect(find.text('3'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    await tester.tap(action('Carreiras', Icons.remove));
    await tester.pumpAndSettle();
    expect(find.text('3'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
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
