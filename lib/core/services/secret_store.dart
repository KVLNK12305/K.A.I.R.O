import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// API keys and tokens, encrypted on the phone by Android's Keystore (see SecretChannel.kt).
/// Older versions kept them as plain text in SharedPreferences; those are moved across on first use.
class SecretStore {
  static const github = 'github_token';
  static const groq = 'groq_api_key';
  static const wakatime = 'wakatime_key';
  static const msTodo = 'ms_todo_token';
  static const msTodoCredentials = 'ms_todo_credentials';
  static const all = [github, groq, wakatime, msTodo, msTodoCredentials];

  static const _channel = MethodChannel('com.kairo.app/secrets');

  // One at a time, so moving an old key can't overwrite one being saved.
  static Future<void> _last = Future.value();
  /// Each widget test has its own clock, and a queue left on an old one never moves.
  @visibleForTesting
  static void resetQueue() => _last = Future.value();

  static Future<T> _inTurn<T>(Future<T> Function() work) {
    final result = _last.then((_) => work());
    _last = result.then((_) {}, onError: (_) {});
    return result;
  }

  /// Empty when nothing is saved or it can't be decrypted any more.
  static Future<String> read(String name) => _inTurn(() async {
        final prefs = await SharedPreferences.getInstance();
        final old = prefs.getString(name)?.trim() ?? '';
        if (old.isEmpty) {
          try {
            return await _read(name);
          } catch (_) {
            return '';
          }
        }
        try {
          await _write(name, old);
          await prefs.remove(name);
        } catch (_) {
          // Keep the old copy: losing the key would be worse. The next read tries again.
        }
        return old;
      });

  /// Throws if it couldn't be saved encrypted. An empty value removes the key.
  static Future<void> write(String name, String value) => _inTurn(() async {
        await _write(name, value.trim());
        await (await SharedPreferences.getInstance()).remove(name);
      });

  static Future<void> moveOldKeys() async {
    for (final name in all) {
      await read(name);
    }
  }

  static Future<String> _read(String name) async => await _channel.invokeMethod<String>('read', {'name': name}) ?? '';

  static Future<void> _write(String name, String value) async {
    final saved = await _channel.invokeMethod<bool>('write', {'name': name, 'value': value});
    if (saved != true || await _read(name) != value) throw PlatformException(code: 'SECRET_ERROR');
  }
}
