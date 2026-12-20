import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride, kIsWeb;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:miau_croche/main.dart';
import 'package:miau_croche/services/app_notifications.dart';
import 'package:miau_croche/services/app_updater.dart';
import 'package:miau_croche/services/project_widget.dart';
import 'package:miau_croche/services/platform_support.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _app = MethodChannel('com.clara.miaucroche/app');
const _widget = MethodChannel('com.clara.miaucroche/project_widget');

void main() {
  testWidgets('desktop app and settings are centered without Android calls', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = kIsWeb
        ? TargetPlatform.android
        : TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
      appName: 'Miau Crochê',
      packageName: 'com.clara.miaucroche',
      version: '1.0.6',
      buildNumber: '7',
      buildSignature: '',
    );

    final messenger = tester.binding.defaultBinaryMessenger;
    final unexpected = <String>[];
    for (final channel in [_app, _widget]) {
      messenger.setMockMethodCallHandler(channel, (call) async {
        unexpected.add(call.method);
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    }

    await tester.pumpWidget(const MiauCrocheApp());
    await tester.pumpAndSettle();
    expect(find.text('Um ponto de cada vez.'), findsOneWidget);
    final shell = tester.getRect(find.byType(Scaffold));
    expect(shell.width, 960);
    if (kIsWeb) {
      final sidebar = tester.getRect(find.byType(NavigationRail));
      final workspaceLeft = sidebar.right + 1;
      expect(sidebar.left, 0);
      expect(shell.center.dx, (workspaceLeft + 1440) / 2);
      expect(find.byType(NavigationBar), findsNothing);
    } else {
      expect(shell.center.dx, 720);
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.byType(NavigationBar), findsOneWidget);
    }

    await tester.tap(find.byTooltip('Configurações'));
    await tester.pumpAndSettle();
    expect(find.text('Configurações'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Feito por: Clara Cavalcante'),
      180,
    );
    expect(find.text('Feito por: Clara Cavalcante'), findsOneWidget);
    expect(find.text('Verificar atualizações'), findsNothing);
    expect(find.text('Testar notificação'), findsNothing);
    expect(find.text('Adicionar widget'), findsNothing);
    final settings = tester.getRect(find.byType(Scaffold));
    expect(settings.width, 760);
    expect(settings.center.dx, 720);

    expect(await AppUpdater().checkForUpdate(), isNull);
    expect(await AppNotifications.requestPermission(), isFalse);
    await AppNotifications.syncSessionLimit('session', DateTime.utc(2026));
    expect(await ProjectWidget().readCounts(), isEmpty);
    expect(unexpected, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('web keeps tab state across sidebar and phone footer', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
      appName: 'Miau Crochê',
      packageName: 'com.clara.miaucroche',
      version: '1.0.6',
      buildNumber: '7',
      buildSignature: '',
    );

    Future<void> resize(double width, [double height = 900]) async {
      tester.view.physicalSize = Size(width, height);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    Finder inNav(Type navigation, String label) => find.descendant(
      of: find.byType(navigation),
      matching: find.text(label),
    );

    tester.view.physicalSize = const Size(390, 900);
    await tester.pumpWidget(const MiauCrocheApp());
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsNothing);
    await tester.tap(inNav(NavigationBar, 'Projetos'));
    await tester.pumpAndSettle();
    expect(find.text('Novo projeto'), findsOneWidget);
    final stack = tester.element(find.byType(IndexedStack).first);
    expect(tester.takeException(), isNull);

    await resize(800);
    expect(find.byType(NavigationRail), findsNothing);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      2,
    );
    expect(find.text('Novo projeto'), findsOneWidget);

    await resize(1440);
    expect(find.byType(NavigationBar), findsNothing);
    final rail = find.byType(NavigationRail);
    expect(tester.widget<NavigationRail>(rail).selectedIndex, 2);
    expect(tester.element(find.byType(IndexedStack).first), same(stack));
    expect(
      [
        for (final destination
            in tester.widget<NavigationRail>(rail).destinations)
          (destination.label as Text).data,
      ],
      ['Início', 'Contador', 'Projetos', 'Histórico', 'Receitas'],
    );
    await tester.tap(inNav(NavigationRail, 'Contador'));
    await tester.pumpAndSettle();
    expect(find.text('Contadores de crochê'), findsOneWidget);

    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    // Tab order must reach the sidebar; activate a destination without a mouse.
    bool inSidebar = false;
    for (var i = 0; i < 8 && !inSidebar; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final focused = FocusManager.instance.primaryFocus?.context;
      inSidebar =
          focused?.findAncestorWidgetOfExactType<NavigationRail>() != null;
    }
    expect(inSidebar, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    final selected = tester.widget<NavigationRail>(rail).selectedIndex!;
    expect(selected, isNot(1));
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text(
          ['Início', 'Contador', 'Projetos', 'Histórico', 'Receitas'][selected],
        ),
      ),
      findsOneWidget,
    );

    await resize(1440, 330);
    expect(rail, findsOneWidget);

    await resize(390);
    expect(find.byType(NavigationRail), findsNothing);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      selected,
    );
    expect(tester.element(find.byType(IndexedStack).first), same(stack));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }, skip: !kIsWeb);

  testWidgets('Android still calls the notification and project channels', (
    tester,
  ) async {
    debugAndroidServicesOverride = true;
    addTearDown(() => debugAndroidServicesOverride = null);
    final messenger = tester.binding.defaultBinaryMessenger;
    final calls = <String>[];
    messenger.setMockMethodCallHandler(_app, (call) async {
      calls.add(call.method);
      return call.method == 'requestNotificationPermission' ? true : null;
    });
    messenger.setMockMethodCallHandler(_widget, (call) async {
      calls.add(call.method);
      return call.method == 'requestPin' ? true : null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(_app, null));
    addTearDown(() => messenger.setMockMethodCallHandler(_widget, null));

    await AppNotifications.initialize();
    expect(await AppNotifications.requestPermission(), isTrue);
    expect(await ProjectWidget().requestPin(), isTrue);
    expect(calls, [
      'initializeNotifications',
      'requestNotificationPermission',
      'requestPin',
    ]);
  }, skip: kIsWeb);
}
