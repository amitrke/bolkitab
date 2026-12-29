import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'engine.dart';
import 'wav.dart';

const _missing =
    'This phone has no Hindi voice. Add one in the phone’s text-to-speech '
    'settings, or use the downloadable voice.';

/// Whether a voice listed by Android reads Hindi without the internet.
bool isInstalledHindiVoice(Object? voice) =>
    voice is Map &&
    '${voice['locale']}'.startsWith('hi') &&
    '${voice['network_required']}' != '1' &&
    !'${voice['features']}'.contains('notInstalled');

/// The phone's own Hindi text-to-speech.
class SystemVoice implements VoiceEngine {
  /// One of the phone's Hindi voices by name; null for its usual one.
  final String? voiceName;

  /// Tells several of the phone's voices apart.
  final int number;
  SystemVoice({this.voiceName, this.number = 0});

  /// The usual voice, then each other Hindi voice an Android phone has.
  static Future<List<SystemVoice>> available() async {
    final names = <String>[];
    if (Platform.isAndroid) {
      try {
        final voices = await FlutterTts().getVoices.timeout(
          const Duration(seconds: 5),
        );
        if (voices is List) {
          names.addAll([
            for (final voice in voices.where(isInstalledHindiVoice))
              '${(voice as Map)['name']}',
          ]);
        }
      } catch (e) {
        debugPrint('Listing the phone’s voices failed: $e');
      }
    }
    names.sort();
    return [
      SystemVoice(),
      if (names.length > 1)
        for (var i = 0; i < names.length; i++)
          SystemVoice(voiceName: names[i], number: i + 1),
    ];
  }

  late final FlutterTts _tts = FlutterTts();
  Completer<void>? _speaking;

  @override
  String get id => voiceName == null ? 'system-hi' : 'system-hi:$voiceName';

  @override
  String get label =>
      voiceName == null ? 'Phone’s Hindi voice' : 'Phone’s Hindi voice $number';

  @override
  String get description => voiceName == null
      ? 'Nothing to download. How it sounds depends on the phone.'
      : 'Another voice already on this phone.';

  @override
  String get setupNote => 'A Hindi voice in the phone’s settings';

  @override
  String get fileExtension => Platform.isIOS ? 'caf' : 'wav';

  @override
  Future<bool> isReady() async {
    if (!Platform.isAndroid) {
      return await _tts.isLanguageAvailable('hi-IN') == true;
    }
    // The plugin's own check looks at one Hindi voice only, and phones list
    // several, installed or not.
    final voices = await _tts.getVoices;
    return voices is List &&
        voices
            .where(isInstalledHindiVoice)
            .any((v) => voiceName == null || (v as Map)['name'] == voiceName);
  }

  /// The app cannot download the phone's voices, only say how to.
  @override
  Future<void> prepare({SetupStatus? onStatus}) async {
    if (!await isReady()) throw const EngineException(_missing);
  }

  /// The plugin's settings are shared by every instance, so they are made
  /// again before each paragraph.
  Future<void> _configure() async {
    await _tts.setLanguage('hi-IN');
    final name = voiceName;
    if (name != null) {
      await _tts.setVoice({'name': name, 'locale': 'hi-IN'});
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
    if (!await File(path).exists()) throw const EngineException(_missing);
  }

  @override
  Future<void> synthesize(String hindi, String outputPath) async {
    await _configure();
    // Android refuses more than 4000 characters at once.
    final pieces = Platform.isAndroid ? splitForSpeech(hindi, 3500) : [hindi];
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
