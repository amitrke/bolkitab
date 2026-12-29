import 'dart:ffi';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_edge_ai/flutter_edge_ai.dart';
import 'package:flutter_edge_ai_litertlm/flutter_edge_ai_litertlm.dart';

import '../language.dart';
import '../language.dart' as lang;
import 'engine.dart';
import 'translation_prompt.dart';

/// Gemma 4 E2B on the phone. It reads the text before a paragraph, so it can
/// tell who is speaking.
class GemmaTranslation implements ContextualTranslator {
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

  Language _from = lang.english, _to = lang.hindi;

  @override
  void translateBetween(Language from, Language to) {
    _from = from;
    _to = to;
  }

  @override
  String get id => 'gemma-4-e2b:${_from.code}-${_to.code}';

  @override
  String get label => 'Gemma (on this phone)';

  @override
  String get setupNote => 'Gemma translation model, about 2.6 GB. Use Wi-Fi.';

  @override
  String get description =>
      'Experimental. Follows who is speaking. Slower, 2.6 GB download.';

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
    List<String> characters = const [],
  }) => complete(
    translationSystem(_from, _to),
    translationPrompt(english, earlier, characters),
  );

  @override
  Future<String> complete(String system, String prompt) async {
    final model = await _load();
    // A chat per request, so one never colours the next.
    final chat = await model.openChat(
      systemInstruction: system,
      temperature: 0.1,
      topK: 1,
    );
    try {
      await chat.addQueryChunk(Message.text(text: prompt, isUser: true));
      final reply = await chat.generateChatResponse();
      final text = reply is TextResponse ? reply.token.trim() : '';
      if (text.isEmpty) throw Exception('Gemma returned an empty reply.');
      return text;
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
