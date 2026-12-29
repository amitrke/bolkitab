import 'dart:ffi';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_edge_ai/flutter_edge_ai.dart';
import 'package:flutter_edge_ai_litertlm/flutter_edge_ai_litertlm.dart';

import 'engine.dart';

const _system =
    'You translate English books into natural spoken Hindi. Reply with only '
    'the Hindi translation of the paragraph to translate. Use each speaker’s '
    'gender for Hindi verb forms. Write every word, including names, in '
    'Devanagari, and use correct Hindi grammar.';

/// How much of the preceding text is sent along, in characters.
const _contextLimit = 1500;

/// The request for one paragraph, with the text before it for context.
String gemmaPrompt(String english, List<String> earlier) {
  var context = earlier.join('\n');
  if (context.length > _contextLimit) {
    context = context.substring(context.length - _contextLimit);
  }
  return [
    if (context.isNotEmpty) 'Earlier text (do not translate):\n$context\n',
    'Paragraph to translate:\n$english',
  ].join('\n');
}

/// Gemma 4 E2B on the phone. It reads the text before a paragraph, so it can
/// tell who is speaking.
class GemmaTranslation implements TranslationEngine {
  static const _variant = LiteRtLmModels.gemma4E2bIt;

  InferenceModel? _model;
  bool _initialized = false;

  /// The runtime ships for 64-bit ARM Android 11 and later only.
  static Future<bool> isSupported() async {
    if (!Platform.isAndroid || Abi.current() != Abi.androidArm64) return false;
    try {
      return (await androidSdk() ?? 0) >= 30;
    } catch (e) {
      // Never worth failing the start of the app over.
      debugPrint('Reading the Android version failed: $e');
      return false;
    }
  }

  static Future<int?> androidSdk() =>
      const MethodChannel('bolkitab/device').invokeMethod<int>('sdkInt');

  @override
  String get id => 'gemma-4-e2b';

  @override
  String get label => 'Gemma (on this phone)';

  @override
  String get setupNote => 'Gemma translation model, about 2.6 GB. Use Wi-Fi.';

  @override
  bool get usesContext => true;

  Future<void> _initialize() async {
    if (_initialized) return;
    await FlutterEdgeAi.initialize(inferenceEngines: const [LiteRtLmEngine()]);
    _initialized = true;
  }

  @override
  Future<bool> isReady() async {
    await _initialize();
    return FlutterEdgeAi.isModelInstalled(
      _variant.generic.file.installFilename,
    );
  }

  /// Downloads the model if it is missing, and makes it the active one.
  Future<void> _install(SetupStatus? onStatus) async {
    await _initialize();
    await FlutterEdgeAi.installModelFromCatalog(
          _variant.generic,
          foreground: true,
        )
        .withProgress(
          (percent) => onStatus?.call(
            'Downloading the Gemma model… $percent%',
            percent / 100,
          ),
        )
        .install();
  }

  @override
  Future<void> prepare({SetupStatus? onStatus}) => _install(onStatus);

  Future<InferenceModel> _load() async {
    final loaded = _model;
    if (loaded != null) return loaded;
    await _install(null);
    try {
      return _model = await FlutterEdgeAi.getActiveModel(
        maxTokens: 4096,
        preferredBackend: PreferredBackend.gpu,
      );
    } catch (e) {
      debugPrint('Gemma did not load on the GPU, trying the CPU: $e');
      return _model = await FlutterEdgeAi.getActiveModel(
        maxTokens: 4096,
        preferredBackend: PreferredBackend.cpu,
      );
    }
  }

  @override
  Future<String> translate(
    String english, {
    List<String> earlier = const [],
  }) async {
    final model = await _load();
    // A chat per paragraph, so one translation never colours the next.
    final chat = await model.openChat(
      systemInstruction: _system,
      temperature: 0.1,
      topK: 1,
    );
    try {
      await chat.addQueryChunk(
        Message.text(text: gemmaPrompt(english, earlier), isUser: true),
      );
      final reply = await chat.generateChatResponse();
      final hindi = reply is TextResponse ? reply.token.trim() : '';
      if (hindi.isEmpty) throw Exception('Gemma returned no translation.');
      return hindi;
    } finally {
      await chat.close();
    }
  }

  @override
  Future<void> dispose() async {
    await _model?.close();
    _model = null;
  }
}
