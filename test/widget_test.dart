// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:miau_croche/main.dart';
import 'package:miau_croche/data/crochet_repository.dart';
import 'package:miau_croche/domain/models.dart';

void main() {
  testWidgets('exibe a tela inicial do Miau Crochê', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MiauCrocheApp());
    await tester.pumpAndSettle();
    expect(find.text('Um ponto de cada vez.'), findsOneWidget);
  });

  testWidgets('nome longo do contador cabe antes do botão de adicionar', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    const name = 'Centro de mesa natalino com acabamento em fio de malha dourado';
    final repository = LocalCrochetRepository();
    await repository.saveProjects([
      CrochetProject(id: 'project', name: name, createdAt: DateTime.utc(2026)),
    ]);
    await repository.saveCrochetCounters([
      const CrochetCounter(id: 'counter', name: name, projectId: 'project'),
    ]);

    await tester.pumpWidget(const MiauCrocheApp());
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(NavigationDestination, 'Contador'));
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
  });
}
