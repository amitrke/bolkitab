import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../engines/engine.dart';
import '../language.dart';
import 'book_context.dart';

/// A stretch of the book that is read once for its people, ahead of
/// translating it.
class Passage {
  final int block;
  final String text;
  const Passage(this.block, this.text);
}

class PreparedParagraph {
  final String hindi;
  final String audioPath;
  const PreparedParagraph(this.hindi, this.audioPath);
}

/// Thrown for a queued paragraph that is no longer wanted.
class Superseded implements Exception {}

/// Turns paragraphs into translated text and audio, one at a time, and keeps both on
/// disk so replaying costs nothing.
class ParagraphPreparer {
  /// Change only while nothing is being prepared; see [idle].
  TranslationEngine translator;
  VoiceEngine voice;
  final Directory cache;
  ParagraphPreparer(this.translator, this.voice, this.cache);

  /// False when the book is already in the language wanted, so its own text is
  /// read.
  bool translating = true;

  /// The language wanted.
  Language language = hindi;

  /// The open book's people, for translators that use context.
  BookContext? book;

  /// Scans that failed, not to be retried with every paragraph.
  final _failedScans = <(BookContext, int)>{};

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
    Passage? passage,
  }) {
    _wanted.add(english);
    final existing = _pending[english];
    if (existing != null) return existing;
    final job = _tail.then((_) => _make(english, earlier, passage));
    _pending[english] = job;
    _tail = job.then<void>((_) {}, onError: (_) {}).whenComplete(() {
      _pending.remove(english);
    });
    return job;
  }

  /// The translation alone, for reading on screen; null if [wanted] said no by
  /// the time its turn came.
  Future<String?> translate(
    String english, {
    List<String> earlier = const [],
    Passage? passage,
    bool Function()? wanted,
  }) {
    if (!translating) return Future.value(english);
    final job = _tail.then((_) async {
      if (wanted != null && !wanted()) return null;
      await cache.create(recursive: true);
      return _text(english, earlier, passage);
    });
    _tail = job.then<void>((_) {}, onError: (_) {});
    return job;
  }

  String _key(String s) => sha256.convert(utf8.encode(s)).toString();

  Future<List<String>> _people(
    TranslationEngine engine,
    String english,
    List<String> earlier,
    Passage? passage,
  ) async {
    final context = book;
    if (engine is! ContextualTranslator || context == null) return const [];
    if (passage != null &&
        !context.isScanned(passage.block) &&
        !_failedScans.contains((context, passage.block))) {
      try {
        final reply = await engine.complete(
          characterSystem(language),
          passage.text,
        );
        await context.learn(passage.block, parseCharacters(reply));
      } catch (e) {
        // The paragraph can still be translated without the list.
        debugPrint('Reading the people in the passage failed: $e');
        _failedScans.add((context, passage.block));
      }
    }
    final near = [...earlier, english].join(' ');
    return [for (final c in context.mentionedIn(near)) c.line];
  }

  Future<PreparedParagraph> _make(
    String english,
    List<String> earlier,
    Passage? passage,
  ) async {
    if (!_wanted.contains(english)) throw Superseded();
    await cache.create(recursive: true);
    final text = translating ? await _text(english, earlier, passage) : english;
    final speaker = voice;
    final audio = p.join(
      cache.path,
      '${_key('${speaker.id}\n$text')}.${speaker.fileExtension}',
    );
    if (!await File(audio).exists()) {
      await _atomically(audio, (part) => speaker.synthesize(text, part));
    }
    return PreparedParagraph(text, audio);
  }

  Future<String> _text(
    String english,
    List<String> earlier,
    Passage? passage,
  ) async {
    final engine = translator;
    final people = await _people(engine, english, earlier, passage);
    final source = engine.usesContext
        ? [engine.id, ...people, ...earlier, english].join('\n')
        : '${engine.id}\n$english';
    final textFile = File(p.join(cache.path, '${_key(source)}.txt'));
    final String hindi;
    if (await textFile.exists()) {
      hindi = await textFile.readAsString();
    } else {
      final clock = Stopwatch()..start();
      hindi = await engine.translate(
        english,
        earlier: earlier,
        characters: people,
      );
      lastTranslationTime = clock.elapsed;
      await _atomically(textFile.path, (part) async {
        await File(part).writeAsString(hindi);
      });
    }
    return hindi;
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
