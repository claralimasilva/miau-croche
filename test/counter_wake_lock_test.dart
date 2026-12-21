import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miau_croche/app.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Android lock follows the visible Counter route and lifecycle', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    SharedPreferences.setMockInitialValues({});
    const channel = MethodChannel('com.clara.miaucroche/app');
    final calls = <bool>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'setCounterScreenOn') {
        calls.add(call.arguments as bool);
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    Future<void> tab(String label) async {
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(label),
        ),
      );
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(const MiauCrocheApp());
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    await tab('Contador');
    expect(calls, [true]);
    await tester.tap(find.byTooltip('Novo contador'));
    await tester.pumpAndSettle();
    expect(calls, [true, false]);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(calls, [true, false, true]);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(calls, [true, false, true, false]);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(calls, [true, false, true, false, true]);

    await tab('Projetos');
    expect(calls, [true, false, true, false, true, false]);
    await tab('Contador');
    expect(calls.last, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(calls, [true, false, true, false, true, false, true, false]);
  });
}
