import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairo/core/services/kairo_isar.dart';
import 'package:kairo/core/services/secret_store.dart';
import 'package:kairo/core/theme/app_theme.dart';
import 'package:kairo/main.dart' as app;
import 'package:material_ui/material_ui.dart';
import 'test_isar.dart';

// Set KAIRO_SHOTS to a folder to also save pictures of each screen.
final _shots = Platform.environment['KAIRO_SHOTS'];

const smallPhone = Size(320, 640);

/// Keeps keys in memory, as SecretChannel.kt does on the phone.
Map<String, String> fakeSecrets([Map<String, String> start = const {}]) {
  final saved = {...start};
  SecretStore.resetQueue();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(const MethodChannel('com.kairo.app/secrets'), (call) async {
    final name = call.arguments['name'] as String;
    if (call.method == 'read') return saved[name] ?? '';
    saved[name] = call.arguments['value'] as String;
    return true;
  });
  return saved;
}

Future<void> settlePage(WidgetTester t) async {
  for (var i = 0; i < 15; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> openPage(
  WidgetTester t,
  Widget page, {
  Future<void> Function()? data,
  double textScale = 1,
  Size size = const Size(412, 915),
  ProviderContainer? container,
}) async {
  await t.runAsync(() async {
    Future<void> load(String family, String path) =>
        (FontLoader(family)..addFont(Future.value(ByteData.sublistView(File(path).readAsBytesSync())))).load();
    await load('Anek Latin', 'assets/fonts/AnekLatin.ttf');
    final icons = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
    if (File(icons).existsSync()) await load('MaterialIcons', icons);
    app.isar = await openTestIsar(kairoIsarSchemas);
    await data?.call();
  });
  t.view.devicePixelRatio = 2;
  t.view.physicalSize = size * 2;
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  final screen = MaterialApp(debugShowCheckedModeBanner: false, theme: AppTheme.brutalist, home: page);
  await t.pumpWidget(container == null
      ? ProviderScope(retry: (_, _) => null, child: screen)
      : UncontrolledProviderScope(container: container, child: screen));
  await settlePage(t);
}

Future<void> tapOn(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await settlePage(t);
}

Future<void> shoot(String name) async {
  if (_shots != null) await expectLater(find.byType(MaterialApp), matchesGoldenFile('$_shots/$name.png'));
}

Future<void> closePage(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 1));
}

/// Scrolls the whole page past, so anything that doesn't fit is reported.
Future<void> scrollThrough(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.drag(find.byType(Scrollable).first, const Offset(0, -400), warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 50));
  }
}
