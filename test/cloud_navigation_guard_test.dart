// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miau_croche/presentation/screens/cloud_panel.dart';

void main() {
  testWidgets('settings cannot be popped until cloud operation completes', (
    tester,
  ) async {
    final busy = ValueNotifier<bool>(false);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => CloudNavigationGuard(
                      busy: busy,
                      child: Scaffold(
                        appBar: AppBar(title: const Text('Configurações')),
                      ),
                    ),
                  ),
                );
              },
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    busy.value = true;
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Configurações'), findsOneWidget);
    busy.value = false;
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Abrir'), findsOneWidget);
    busy.dispose();
  });
}
