import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../language.dart';
import '../language.dart' as lang;
import 'engine.dart';
import 'secret_store.dart';
import 'translation_prompt.dart';

/// NVIDIA's hosted models, with the user's own key.
class NvidiaTranslation implements KeyedTranslator {
  /// Wrote the best Hindi of the models tried that answered in time.
  static const _defaultModel = 'nvidia/nemotron-3.5-super-vl-120b-a12b';
  static final _url = Uri.parse(
    'https://integrate.api.nvidia.com/v1/chat/completions',
  );

  final SecretStore _secrets;
  final http.Client _client;
  String _key = '';
  String _model = _defaultModel;
  NvidiaTranslation._(this._secrets, this._client);

  static Future<NvidiaTranslation> load({
    SecretStore secrets = const SecretStore(),
    http.Client? client,
  }) async {
    final engine = NvidiaTranslation._(secrets, client ?? http.Client());
    engine._key = await secrets.read('nvidia_key') ?? '';
    engine._model = await secrets.read('nvidia_model') ?? _defaultModel;
    return engine;
  }

  Language _from = lang.english, _to = lang.hindi;

  @override
  void translateBetween(Language from, Language to) {
    _from = from;
    _to = to;
  }

  @override
  String get id => 'nvidia:$_model:${_from.code}-${_to.code}';
  @override
  String get label => 'NVIDIA Nemotron (your key)';
  @override
  String get description =>
      'Online. Follows who is speaking. Sends the text to NVIDIA.';
  @override
  String get setupNote => 'Your NVIDIA API key';
  @override
  String get keyNote =>
      'Get a key at build.nvidia.com. The text being read is sent to NVIDIA. '
      'NVIDIA offers free access for trial use; check its terms.';
  @override
  bool get usesContext => true;
  @override
  String get apiKey => _key;
  @override
  String get model => _model;

  @override
  Future<void> save({required String apiKey, required String model}) async {
    _key = apiKey.trim();
    _model = model.trim().isEmpty ? _defaultModel : model.trim();
    await _secrets.write('nvidia_key', _key);
    await _secrets.write('nvidia_model', _model);
  }

  @override
  Future<bool> isReady() async => _key.isNotEmpty;

  @override
  Future<void> prepare({SetupStatus? onStatus}) async {
    if (_key.isEmpty) throw const EngineException('Add your NVIDIA key.');
  }

  @override
  Future<String> translate(
    String english, {
    List<String> earlier = const [],
    List<String> characters = const [],
  }) => complete(
    translationSystem(_from, _to),
    translationPrompt(english, earlier, characters),
  );

  @override
  Future<String> complete(String system, String prompt) async {
    final http.Response response;
    try {
      response = await _client
          .post(
            _url,
            headers: {
              'Authorization': 'Bearer $_key',
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'model': _model,
              'messages': [
                {'role': 'system', 'content': system},
                {'role': 'user', 'content': prompt},
              ],
              'temperature': 0.1,
              'max_tokens': 4096,
              // Thinking out loud only slows a translation down.
              'chat_template_kwargs': {'enable_thinking': false},
            }),
          )
          .timeout(const Duration(seconds: 90));
    } on TimeoutException {
      throw const EngineException('NVIDIA took too long to answer.');
    } on http.ClientException {
      throw const EngineException('Couldn’t reach NVIDIA. Are you online?');
    }
    switch (response.statusCode) {
      case 200:
        break;
      case 401 || 403:
        throw const EngineException('NVIDIA didn’t accept the key.');
      case 404 || 410:
        throw EngineException('NVIDIA has no model called $_model.');
      case 429:
        throw const EngineException(
          'NVIDIA’s limit was reached. Try again in a minute.',
        );
      default:
        throw EngineException('NVIDIA failed (${response.statusCode}).');
    }
    final body = jsonDecode(utf8.decode(response.bodyBytes));
    final content = body['choices']?[0]?['message']?['content'];
    final reply = content is String
        ? content.replaceAll(RegExp(r'<think>.*?</think>', dotAll: true), '')
        : '';
    if (reply.trim().isEmpty) {
      throw const EngineException('NVIDIA returned an empty reply.');
    }
    return reply.trim();
  }

  @override
  Future<void> dispose() async {}
}
