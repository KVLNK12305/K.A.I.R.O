import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairo/core/services/secret_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final messenger = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  const channel = MethodChannel('com.kairo.app/secrets');
  late Map<String, String> encrypted;
  var broken = false;

  setUp(() {
    encrypted = {};
    broken = false;
    SharedPreferences.setMockInitialValues({});
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (broken) throw PlatformException(code: 'SECRET_ERROR');
      final name = call.arguments['name'] as String;
      if (call.method == 'read') return encrypted[name];
      final value = call.arguments['value'] as String;
      value.isEmpty ? encrypted.remove(name) : encrypted[name] = value;
      return true;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  Future<String?> plain(String name) async => (await SharedPreferences.getInstance()).getString(name);

  test('every key saved by an older version is encrypted and its plain copy removed', () async {
    SharedPreferences.setMockInitialValues({for (final name in SecretStore.all) name: 'old $name'});
    await SecretStore.moveOldKeys();
    for (final name in SecretStore.all) {
      expect(encrypted[name], 'old $name');
      expect(await plain(name), isNull);
      expect(await SecretStore.read(name), 'old $name');
    }
  });

  test('an old key survives when encryption fails, and moves once it works', () async {
    SharedPreferences.setMockInitialValues({SecretStore.groq: 'old'});
    broken = true;
    expect(await SecretStore.read(SecretStore.groq), 'old');
    expect(await plain(SecretStore.groq), 'old');
    broken = false;
    expect(await SecretStore.read(SecretStore.groq), 'old');
    expect(await plain(SecretStore.groq), isNull);
  });

  test('a new key is never saved as plain text, even when encryption fails', () async {
    await SecretStore.write(SecretStore.github, ' new ');
    expect(await SecretStore.read(SecretStore.github), 'new');
    expect(await plain(SecretStore.github), isNull);
    broken = true;
    await expectLater(SecretStore.write(SecretStore.github, 'newer'), throwsA(isA<PlatformException>()));
    expect(await plain(SecretStore.github), isNull);
    expect(await SecretStore.read(SecretStore.github), '', reason: 'unreadable, not a crash');
  });

  test('saving while an old key is being moved keeps the new one', () async {
    SharedPreferences.setMockInitialValues({SecretStore.groq: 'old'});
    final moving = SecretStore.moveOldKeys();
    await SecretStore.write(SecretStore.groq, 'new');
    await moving;
    expect(await SecretStore.read(SecretStore.groq), 'new');
  });

  test('clearing a key removes both copies', () async {
    SharedPreferences.setMockInitialValues({SecretStore.groq: 'old'});
    await SecretStore.write(SecretStore.groq, '');
    expect(encrypted, isEmpty);
    expect(await SecretStore.read(SecretStore.groq), '');
  });

  test('other apps can only reach the parts of the app that check who is calling', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    final open = RegExp(r'<(receiver|service|provider)\b[^>]*>')
        .allMatches(manifest)
        .map((m) => m[0]!)
        .where((tag) => tag.contains('android:exported="true"') && !tag.contains('android:permission='))
        .where((tag) => !tag.contains('android:name=".widgets.')); // The launcher has to reach these
    expect(open, isEmpty);
  });
}
