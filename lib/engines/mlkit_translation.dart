import 'package:google_mlkit_translation/google_mlkit_translation.dart';

import 'engine.dart';

/// Google ML Kit on-device translation.
class MlKitTranslation implements TranslationEngine {
  final _models = OnDeviceTranslatorModelManager();
  OnDeviceTranslator? _translator;

  @override
  String get id => 'mlkit';

  @override
  String get label => 'Google ML Kit (on this phone)';

  @override
  String get setupNote => 'English to Hindi translation model, about 30 MB';

  @override
  Future<bool> isReady() =>
      _models.isModelDownloaded(TranslateLanguage.hindi.bcpCode);

  @override
  Future<void> prepare({void Function(String status)? onStatus}) async {
    if (await isReady()) return;
    onStatus?.call('Downloading the translation model…');
    final ok = await _models.downloadModel(
      TranslateLanguage.hindi.bcpCode,
      isWifiRequired: false,
    );
    if (!ok) throw Exception('The translation model did not download.');
  }

  @override
  Future<String> translate(String english) {
    final translator = _translator ??= OnDeviceTranslator(
      sourceLanguage: TranslateLanguage.english,
      targetLanguage: TranslateLanguage.hindi,
    );
    return translator.translateText(english);
  }

  @override
  Future<void> dispose() async {
    await _translator?.close();
    _translator = null;
  }
}
