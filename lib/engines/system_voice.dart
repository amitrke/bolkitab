import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../language.dart';
import 'engine.dart';
import 'wav.dart';

/// Whether a voice listed by Android reads [language] without the internet.
bool isInstalledVoice(Object? voice, Language language) =>
    voice is Map &&
    '${voice['locale']}'.split(RegExp('[-_]')).first == language.code &&
    '${voice['network_required']}' != '1' &&
    !'${voice['features']}'.contains('notInstalled');

/// The phone's own text-to-speech in one language.
class SystemVoice implements VoiceEngine {
  final Language language;

  /// One of the phone's voices by name; null for its usual one.
  final String? voiceName;

  /// The locale of [voiceName], which setting it asks for.
  final String? voiceLocale;

  /// Tells several of the phone's voices apart.
  final int number;
  SystemVoice({
    this.language = hindi,
    this.voiceName,
    this.voiceLocale,
    this.number = 0,
  });

  /// The usual voice, then each other voice an Android phone has for
  /// [language].
  static Future<List<SystemVoice>> available(Language language) async {
    final found = <String, String>{};
    if (Platform.isAndroid) {
      try {
        final voices = await FlutterTts().getVoices.timeout(
          const Duration(seconds: 5),
        );
        if (voices is List) {
          for (final voice in voices) {
            if (!isInstalledVoice(voice, language)) continue;
            found['${(voice as Map)['name']}'] = '${voice['locale']}';
          }
        }
      } catch (e) {
        debugPrint('Listing the phone’s voices failed: $e');
      }
    }
    final names = found.keys.toList()..sort();
    return [
      SystemVoice(language: language),
      if (names.length > 1)
        for (var i = 0; i < names.length; i++)
          SystemVoice(
            language: language,
            voiceName: names[i],
            voiceLocale: found[names[i]],
            number: i + 1,
          ),
    ];
  }

  late final FlutterTts _tts = FlutterTts();
  Completer<void>? _speaking;

  String get _missing =>
      'This phone has no ${language.name} voice. Add one in the phone’s '
      'text-to-speech settings.';

  @override
  String get id => voiceName == null
      ? 'system-${language.code}'
      : 'system-${language.code}:$voiceName';

  @override
  String get label => voiceName == null
      ? 'Phone’s ${language.name} voice'
      : 'Phone’s ${language.name} voice $number';

  @override
  String get description => voiceName == null
      ? 'Nothing to download. How it sounds depends on the phone.'
      : 'Another voice already on this phone.';

  @override
  String get setupNote => 'A ${language.name} voice in the phone’s settings';

  @override
  String get fileExtension => Platform.isIOS ? 'caf' : 'wav';

  @override
  Future<bool> isReady() async {
    if (!Platform.isAndroid) {
      return await _tts.isLanguageAvailable(language.locale) == true;
    }
    // The plugin's own check looks at one voice only, and phones list several,
    // installed or not.
    final voices = await _tts.getVoices;
    return voices is List &&
        voices
            .where((v) => isInstalledVoice(v, language))
            .any((v) => voiceName == null || (v as Map)['name'] == voiceName);
  }

  /// The app cannot download the phone's voices, only say how to.
  @override
  Future<void> prepare({SetupStatus? onStatus}) async {
    if (!await isReady()) throw EngineException(_missing);
  }

  /// The plugin's settings are shared by every instance, so they are made
  /// again before each paragraph.
  Future<void> _configure() async {
    await _tts.setLanguage(language.locale);
    final name = voiceName;
    if (name != null) {
      await _tts.setVoice({
        'name': name,
        'locale': voiceLocale ?? language.locale,
      });
    }
    await _tts.awaitSynthCompletion(true);
    // A failed synthesis is only reported here, and never completes its call.
    _tts.setErrorHandler((message) {
      final speaking = _speaking;
      if (speaking != null && !speaking.isCompleted) {
        speaking.completeError(Exception('Speech failed: $message'));
      }
    });
  }

  Future<void> _toFile(String text, String path) async {
    final speaking = _speaking = Completer<void>();
    unawaited(
      _tts
          .synthesizeToFile(text, path, true)
          .then(
            (_) {
              if (!speaking.isCompleted) speaking.complete();
            },
            onError: (Object e) {
              if (!speaking.isCompleted) speaking.completeError(e);
            },
          ),
    );
    await speaking.future.timeout(const Duration(seconds: 90));
    if (!await File(path).exists()) throw EngineException(_missing);
  }

  @override
  Future<void> synthesize(String text, String outputPath) async {
    await _configure();
    // Android refuses more than 4000 characters at once.
    final pieces = Platform.isAndroid ? splitForSpeech(text, 3500) : [text];
    // The file's extension tells iOS what to write.
    final files = [
      for (var i = 0; i < pieces.length; i++) '$outputPath.$i.$fileExtension',
    ];
    for (var i = 0; i < pieces.length; i++) {
      await _toFile(pieces[i], files[i]);
    }
    if (files.length == 1) {
      await File(files.single).rename(outputPath);
      return;
    }
    await File(outputPath).writeAsBytes(
      joinWavs([for (final file in files) await File(file).readAsBytes()]),
    );
    for (final file in files) {
      await File(file).delete();
    }
  }

  @override
  Future<void> dispose() async {}
}
