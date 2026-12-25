import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'secret_store.dart';

class AiService {
  // Dev-only fallbacks via `--dart-define-from-file=.env`. Anything passed this way is
  // compiled into the binary, so release builds should rely on the key entered in Settings.
  static const String _devApiKey = String.fromEnvironment('GROQ_API_KEY');
  static const String model = String.fromEnvironment('MODEL', defaultValue: 'openai/gpt-oss-120b');
  static const _base = 'https://api.groq.com/openai/v1';

  final http.Client? _client;
  AiService({this._client});

  Future<String> _getApiKey() async {
    final prefKey = await SecretStore.read(SecretStore.groq);
    if (prefKey.isNotEmpty) return prefKey;
    return _devApiKey.trim();
  }

  Future<bool> hasKey() async => (await _getApiKey()).isNotEmpty;

  /// Only blames the API key when the key is actually the problem.
  static String describeStatus(int status) => switch (status) {
        401 || 403 => 'Groq rejected the API key ($status). Check it in Settings.',
        400 || 404 => 'Groq could not serve the model "$model" ($status). It may have been retired.',
        413 => 'That was too much for Groq to read at once. Ask about one thing at a time.',
        429 => 'Groq rate limit reached. Try again in a few minutes.',
        _ => 'Groq returned an error ($status). Try again later.',
      };

  Future<T> _run<T>(Future<T> Function(http.Client client) work) async {
    final client = _client ?? http.Client();
    try {
      return await work(client);
    } on TimeoutException {
      throw AiServiceException('Groq took too long to answer. Try again.');
    } on AiServiceException {
      rethrow;
    } on FormatException {
      throw AiServiceException('Groq sent an answer that couldn’t be read. Try again.');
    } catch (_) {
      throw AiServiceException('Couldn’t reach Groq. Check your internet and try again.');
    } finally {
      if (_client == null) client.close();
    }
  }

  /// One reply from the model: its text and any [tools] it wants to use.
  Future<Map<String, dynamic>> complete(
    List<Map<String, dynamic>> messages, {
    List<Map<String, dynamic>> tools = const [],
    bool allowTools = true,
    int? maxTokens,
  }) async {
    final apiKey = await _getApiKey();
    if (apiKey.isEmpty) throw AiServiceException('Add your Groq key in Settings first.');
    return _run((client) async {
      final response = await client
          .post(
            Uri.parse('$_base/chat/completions'),
            headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $apiKey'},
            body: jsonEncode({
              'model': model,
              'messages': messages,
              'stream': false,
              'max_completion_tokens': ?maxTokens,
              if (tools.isNotEmpty) ...{'tools': tools, 'tool_choice': allowTools ? 'auto' : 'none'},
            }),
          )
          .timeout(const Duration(seconds: 90));
      if (response.statusCode != 200) {
        // Never log the body: it can quote what was sent
        debugPrint('Groq error ${response.statusCode}');
        if (response.statusCode == 400 && _toolMixUp(response.body)) throw AiToolMixUp();
        throw AiServiceException(describeStatus(response.statusCode));
      }
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data case {'choices': [{'message': final Map<String, dynamic> message}, ...]}) return message;
      throw const FormatException();
    });
  }

  static bool _toolMixUp(String body) {
    try {
      final data = jsonDecode(body);
      return data is Map && data['error'] is Map && data['error']['code'] == 'tool_use_failed';
    } on FormatException {
      return false;
    }
  }

  Future<String> chat(List<Map<String, dynamic>> messages) async =>
      (await complete(messages))['content'] as String? ?? 'No response from Groq.';

  /// Checks a key by asking for the list of models. Nothing about the user is sent.
  /// Returns null when all is well, else what is wrong.
  Future<String?> testKey(String key) async {
    try {
      return await _run((client) async {
        final response = await client
            .get(Uri.parse('$_base/models'), headers: {'Authorization': 'Bearer ${key.trim()}'}).timeout(const Duration(seconds: 15));
        if (response.statusCode != 200) return describeStatus(response.statusCode);
        final data = jsonDecode(response.body);
        final models = data is Map && data['data'] is List ? data['data'] as List : const [];
        return models.any((m) => m is Map && m['id'] == model) ? null : 'The key works, but Groq no longer offers the model $model.';
      });
    } on AiServiceException catch (e) {
      return e.message;
    }
  }
}

/// Typed exception so the UI layer can distinguish errors from real AI responses.
class AiServiceException implements Exception {
  final String message;
  AiServiceException(this.message);

  @override
  String toString() => message;
}

/// The model wrote a tool request that Groq couldn't read. Asking again usually works.
class AiToolMixUp extends AiServiceException {
  AiToolMixUp() : super('Groq got mixed up. Try asking again.');
}
