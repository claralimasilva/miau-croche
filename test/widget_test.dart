// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:miau_croche/main.dart';

void main() {
  testWidgets('exibe a tela inicial do Miau Crochê', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MiauCrocheApp());
    await tester.pumpAndSettle();
    expect(find.text('Um ponto de cada vez.'), findsOneWidget);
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
