import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../engines/engine.dart';

class PreparedParagraph {
  final String hindi;
  final String audioPath;
  const PreparedParagraph(this.hindi, this.audioPath);
}

/// Thrown for a queued paragraph that is no longer wanted.
class Superseded implements Exception {}

/// Turns paragraphs into Hindi text and audio, one at a time, and keeps both on
/// disk so replaying costs nothing.
class ParagraphPreparer {
  /// Change only while nothing is being prepared; see [idle].
  TranslationEngine translator;
  final VoiceEngine voice;
  final Directory cache;
  ParagraphPreparer(this.translator, this.voice, this.cache);

  Future<void> _tail = Future.value();
  final _pending = <String, Future<PreparedParagraph>>{};
  final _wanted = <String>{};

  /// How long the last new translation took.
  Duration? lastTranslationTime;

  /// Completes when the queued work is done or dropped.
  Future<void> get idle => _tail;

  /// Queued work for any text not in [texts] is dropped before it starts.
  void keepOnly(Iterable<String> texts) => _wanted
    ..clear()
    ..addAll(texts);

  Future<PreparedParagraph> prepare(
    String english, {
    List<String> earlier = const [],
  }) {
    _wanted.add(english);
    final existing = _pending[english];
    if (existing != null) return existing;
    final job = _tail.then((_) => _make(english, earlier));
    _pending[english] = job;
    _tail = job.then<void>((_) {}, onError: (_) {}).whenComplete(() {
      _pending.remove(english);
    });
    return job;
  }

  String _key(String s) => sha256.convert(utf8.encode(s)).toString();

  Future<PreparedParagraph> _make(String english, List<String> earlier) async {
    if (!_wanted.contains(english)) throw Superseded();
    await cache.create(recursive: true);
    final engine = translator;
    final source = engine.usesContext
        ? [engine.id, ...earlier, english].join('\n')
        : '${engine.id}\n$english';
    final textFile = File(p.join(cache.path, '${_key(source)}.txt'));
    final String hindi;
    if (await textFile.exists()) {
      hindi = await textFile.readAsString();
    } else {
      final clock = Stopwatch()..start();
      hindi = await engine.translate(english, earlier: earlier);
      lastTranslationTime = clock.elapsed;
      await _atomically(textFile.path, (part) async {
        await File(part).writeAsString(hindi);
      });
    }
    final audio = p.join(
      cache.path,
      '${_key('${voice.id}\n$hindi')}.${voice.fileExtension}',
    );
    if (!await File(audio).exists()) {
      await _atomically(audio, (part) => voice.synthesize(hindi, part));
    }
    return PreparedParagraph(hindi, audio);
  }

  /// A file only gets its final name once it is complete.
  Future<void> _atomically(
    String path,
    Future<void> Function(String part) write,
  ) async {
    final part = '$path.part';
    await write(part);
    await File(part).rename(path);
  }
}
