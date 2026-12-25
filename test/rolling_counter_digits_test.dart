// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miau_croche/presentation/rolling_counter_digits.dart';

void main() {
  const style = TextStyle(fontSize: 52, fontWeight: FontWeight.w800);

  Future<void> show(WidgetTester tester, int value, {bool reduced = false}) =>
      tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MediaQuery(
              data: MediaQueryData(disableAnimations: reduced),
              child: Center(
                child: RollingCounterDigits(value: value, style: style),
              ),
            ),
          ),
        ),
      );

  Finder old(int place) => find.byKey(ValueKey('roll-old-$place'));
  Finder next(int place) => find.byKey(ValueKey('roll-new-$place'));
  double dy(WidgetTester tester, Finder finder) =>
      tester.widget<FractionalTranslation>(finder).translation.dy;

  testWidgets('one change rolls only units upwards', (tester) async {
    await show(tester, 18);
    await show(tester, 19);
    await tester.pump(const Duration(milliseconds: 80));
    expect(old(0), findsOneWidget);
    expect(old(1), findsNothing);
    expect(dy(tester, old(0)), lessThan(0));
    expect(dy(tester, next(0)), greaterThan(0));
    await tester.pumpAndSettle();
    expect(old(0), findsNothing);
    expect(find.text('9'), findsOneWidget);
  });

  testWidgets('19 to 20 and 99 to 100 roll all changed places', (tester) async {
    await show(tester, 19);
    await show(tester, 20);
    await tester.pump(const Duration(milliseconds: 80));
    expect(old(0), findsOneWidget);
    expect(old(1), findsOneWidget);
    expect(old(2), findsNothing);
    await tester.pumpAndSettle();
    await show(tester, 99);
    await tester.pumpAndSettle();
    await show(tester, 100);
    await tester.pump(const Duration(milliseconds: 80));
    for (var place = 0; place < 3; place++) {
      expect(dy(tester, old(place)), lessThan(0));
      expect(dy(tester, next(place)), greaterThan(0));
    }
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);
    expect(find.text('0'), findsNWidgets(2));
  });

  testWidgets('100 to 99 rolls down and removes the hundreds place', (
    tester,
  ) async {
    await show(tester, 100);
    await show(tester, 99);
    await tester.pump(const Duration(milliseconds: 80));
    for (var place = 0; place < 3; place++) {
      expect(dy(tester, old(place)), greaterThan(0));
      expect(dy(tester, next(place)), lessThan(0));
    }
    await tester.pumpAndSettle();
    expect(find.text('9'), findsNWidgets(2));
    expect(find.text('1'), findsNothing);
  });

  testWidgets(
    'rapid changes resolve to the latest count and reduced motion is immediate',
    (tester) async {
      await show(tester, 9);
      await show(tester, 10);
      await tester.pump(const Duration(milliseconds: 30));
      await show(tester, 11);
      await show(tester, 12);
      await tester.pumpAndSettle();
      expect(find.text('1'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      await show(tester, 13, reduced: true);
      expect(old(0), findsNothing);
      expect(find.text('3'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
