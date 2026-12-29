import 'package:google_mlkit_translation/google_mlkit_translation.dart';

import '../language.dart';
import 'engine.dart';

/// Google ML Kit on-device translation.
class MlKitTranslation implements TranslationEngine {
  final _models = OnDeviceTranslatorModelManager();
  OnDeviceTranslator? _translator;

  Language _from = english, _to = hindi;

  @override
  void translateBetween(Language from, Language to) {
    if (from.code == _from.code && to.code == _to.code) return;
    _from = from;
    _to = to;
    _translator?.close();
    _translator = null;
  }

  @override
  String get id => 'mlkit:${_from.code}-${_to.code}';

  @override
  String get label => 'Google ML Kit (on this phone)';

  @override
  String get setupNote =>
      '${_from.name} to ${_to.name} translation model, about 30 MB';

  @override
  String get description => 'Fast and small. Translates each paragraph alone.';

  @override
  bool get usesContext => false;

  /// English comes with ML Kit; every other language is a download.
  Iterable<String> get _needed => [
    for (final language in [_from, _to])
      if (language.code != 'en') language.code,
  ];

  @override
  Future<bool> isReady() async {
    for (final code in _needed) {
      if (!await _models.isModelDownloaded(code)) return false;
    }
    return true;
  }

  @override
  Future<void> prepare({SetupStatus? onStatus}) async {
    for (final code in _needed) {
      if (await _models.isModelDownloaded(code)) continue;
      onStatus?.call('Downloading the translation model…', null);
      final ok = await _models.downloadModel(code, isWifiRequired: false);
      if (!ok) throw Exception('The translation model did not download.');
    }
  }

  static TranslateLanguage _mlkit(Language language) =>
      TranslateLanguage.values.firstWhere((l) => l.bcpCode == language.code);

  @override
  Future<String> translate(
    String english, {
    List<String> earlier = const [],
    List<String> characters = const [],
  }) {
    final translator = _translator ??= OnDeviceTranslator(
      sourceLanguage: _mlkit(_from),
      targetLanguage: _mlkit(_to),
    );
    return translator.translateText(english);
  }

  @override
  Future<void> dispose() async {
    await _translator?.close();
    _translator = null;
  }
}
