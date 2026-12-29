import 'dart:async';
import 'dart:io';

import 'package:bolkitab/engines/engine.dart';
import 'package:bolkitab/language.dart';
import 'package:bolkitab/reading/reading_controller.dart';

class FakeTranslator implements TranslationEngine {
  final translated = <String>[];
  String? failOn;
  bool ready = true;
  final contexts = <List<String>>[];
  final people = <List<String>>[];

  final between = <String>[];
  @override
  void translateBetween(Language from, Language to) =>
      between.add('${from.code}-${to.code}');

  @override
  String get id => 'fake-translator';
  @override
  String get label => 'Fake translator';
  @override
  String get setupNote => 'Fake translation model';
  @override
  String get description => 'Translates nothing';
  @override
  bool get usesContext => false;
  @override
  Future<bool> isReady() async => ready;
  @override
  Future<void> prepare({SetupStatus? onStatus}) async => ready = true;
  @override
  Future<String> translate(
    String english, {
    List<String> earlier = const [],
    List<String> characters = const [],
  }) async {
    contexts.add(earlier);
    people.add(characters);
    if (english == failOn) throw Exception('cannot translate');
    translated.add(english);
    return 'hi:$english';
  }

  @override
  Future<void> dispose() async {}
}

class FakeVoice implements VoiceEngine {
  @override
  String get description => '';
  final spoken = <String>[];
  bool ready = true;

  @override
  String get id => 'fake-voice';
  @override
  String get label => 'Fake voice';
  @override
  String get setupNote => 'Fake voice model';
  @override
  String get fileExtension => 'wav';
  @override
  Future<bool> isReady() async => ready;
  @override
  Future<void> prepare({SetupStatus? onStatus}) async {}
  @override
  Future<void> synthesize(String hindi, String outputPath) async {
    spoken.add(hindi);
    await File(outputPath).writeAsString(hindi);
  }

  @override
  Future<void> dispose() async {}
}

/// Records what was played; [finish] ends the current file.
class FakeOutput implements AudioOutput {
  double speed = 1;
  @override
  Future<void> setSpeed(double value) async => speed = value;

  final played = <String>[];
  bool playing = false;
  String? _loaded;
  Completer<void>? _done;

  @override
  Future<void> load(String path) async {
    _loaded = File(path).readAsStringSync();
    playing = false;
  }

  @override
  Future<void> resume() async {
    playing = true;
    if (_loaded != null) played.add(_loaded!);
    _loaded = null;
  }

  @override
  Future<void> pause() async => playing = false;

  @override
  Future<void> stop() async => finish();

  @override
  Future<void> finished() => (_done = Completer<void>()).future;

  void finish() {
    playing = false;
    if (_done?.isCompleted == false) _done!.complete();
  }
}

/// Lets real file IO and queued futures run until [ready].
Future<void> until(bool Function() ready) async {
  for (var i = 0; i < 500 && !ready(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  if (!ready()) throw StateError('timed out');
}

class FakeContextualTranslator extends FakeTranslator
    implements ContextualTranslator {
  final scanned = <String>[];
  String reply = '[]';

  @override
  bool get usesContext => true;

  @override
  Future<String> complete(String system, String prompt) async {
    scanned.add(prompt);
    return reply;
  }
}
