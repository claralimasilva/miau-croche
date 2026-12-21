// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:miau_croche/main.dart';
import 'package:miau_croche/core/theme/app_theme.dart';
import 'package:miau_croche/presentation/screens/counter_screen.dart';
import 'package:miau_croche/domain/models.dart';

void main() {
  test('mantém a tipografia Miau nos temas claro e escuro', () {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      expect(theme.textTheme.bodyMedium?.fontFamily, 'Nunito');
      expect(theme.textTheme.labelLarge?.fontFamily, 'Nunito');
      expect(theme.textTheme.titleLarge?.fontFamily, 'Quicksand');
      expect(theme.textTheme.headlineSmall?.fontFamily, 'Quicksand');
    }
  });

  testWidgets('exibe a tela inicial do Miau Crochê', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MiauCrocheApp());
    await tester.pumpAndSettle();
    final heading = find.text('Um ponto de cada vez.');
    expect(heading, findsOneWidget);
    expect(tester.widget<Text>(heading).style?.fontFamily, 'Quicksand');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('nome longo do contador cabe antes do botão de adicionar', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const name =
        'Centro de mesa natalino com acabamento em fio de malha dourado';
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: CounterScreen(
            counters: const [
              CrochetCounter(id: 'counter', name: name, projectId: 'project'),
            ],
            selectedCounterId: 'counter',
            projects: [
              CrochetProject(
                id: 'project',
                name: name,
                createdAt: DateTime.utc(2026),
              ),
            ],
            timeLabel: '00:00',
            isRunning: false,
            hasActiveSession: false,
            maximumMinutes: null,
            onSetMaximumMinutes: (_) async {},
            onFinishTimer: () {},
            onResetTimer: () {},
            onSelectCounter: (_) {},
            onAddCounter: () {},
            onIncrementStitch: () async => false,
            onDecrementStitch: () {},
            onIncrementRow: () async => false,
            onDecrementRow: () {},
            onUndo: () {},
            onToggleTimer: () {},
            onReset: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final label = find.text(name);
    expect(label, findsOneWidget);
    expect(tester.widget<Text>(label).overflow, TextOverflow.ellipsis);
    expect(
      tester.getRect(label).right,
      lessThan(tester.getRect(find.byTooltip('Novo contador')).left),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('segue o tema do sistema ao abrir e durante o uso', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final platform = tester.binding.platformDispatcher;
    platform.platformBrightnessTestValue = Brightness.dark;
    addTearDown(platform.clearPlatformBrightnessTestValue);

    await tester.pumpWidget(const MiauCrocheApp());
    await tester.pumpAndSettle();

    final homeHeading = find.text('Um ponto de cada vez.');
    final darkTheme = Theme.of(tester.element(homeHeading));
    expect(darkTheme.brightness, Brightness.dark);

    platform.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();

    final lightTheme = Theme.of(tester.element(homeHeading));
    expect(lightTheme.brightness, Brightness.light);
    expect(
      lightTheme.scaffoldBackgroundColor,
      isNot(darkTheme.scaffoldBackgroundColor),
    );

    platform.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();

    expect(Theme.of(tester.element(homeHeading)).brightness, Brightness.dark);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
