import 'dart:async';

import 'package:flutter/foundation.dart';

import 'paragraph_preparer.dart';

/// Where the audio goes. The real one wraps just_audio; tests use a fake.
abstract interface class AudioOutput {
  /// Gets a file ready, paused.
  Future<void> load(String path);
  Future<void> resume();
  Future<void> pause();
  Future<void> stop();

  /// How fast to play, 1 being as spoken.
  Future<void> setSpeed(double speed);

  /// Completes when the loaded file has played to the end, or is stopped.
  Future<void> finished();
}

enum ReadingState { idle, preparing, playing, paused, error }

/// Plays paragraphs in order from a chosen one, preparing the next few while
/// the current one plays.
class ReadingController extends ChangeNotifier {
  final ParagraphPreparer preparer;
  final AudioOutput output;

  /// How many paragraphs to have ready beyond the current one.
  final int ahead;
  ReadingController(this.preparer, this.output, {this.ahead = 3});

  List<String> _paragraphs = const [];
  int _index = 0;
  int _run = 0;
  bool _paused = false;
  bool _loaded = false;
  bool _active = false;
  ReadingState _state = ReadingState.idle;
  String? _hindi;
  String? _error;

  int get index => _index;
  ReadingState get state => _state;
  String? get hindi => _hindi;
  String? get error => _error;

  /// What went wrong, behind [error].
  Object? get cause => _cause;
  Object? _cause;
  int get length => _paragraphs.length;

  set paragraphs(List<String> value) {
    _paragraphs = value;
  }

  /// The paragraphs before [index], for translators that use context.
  List<String> earlierThan(int index) =>
      _paragraphs.sublist(index < 3 ? 0 : index - 3, index);

  static const _blockSize = 10;
  static const _passageLimit = 6000;

  /// The block of paragraphs around [index].
  Passage passageAt(int index) {
    final block = index ~/ _blockSize;
    final text = _paragraphs
        .skip(block * _blockSize)
        .take(_blockSize)
        .join('\n');
    return Passage(
      block,
      text.length > _passageLimit ? text.substring(0, _passageLimit) : text,
    );
  }

  Future<void> playFrom(int index) async {
    if (index < 0 || index >= _paragraphs.length) return;
    final run = ++_run;
    _index = index;
    _paused = false;
    _loaded = false;
    _active = true;
    _hindi = null;
    _error = null;
    _set(ReadingState.preparing);
    await output.stop();
    if (run == _run) unawaited(_playLoop(run));
  }

  Future<void> pause() async {
    if (!_active || _paused) return;
    _paused = true;
    _set(ReadingState.paused);
    await output.pause();
  }

  Future<void> resume() async {
    if (!_active) return playFrom(_index);
    if (!_paused) return;
    _paused = false;
    _set(_loaded ? ReadingState.playing : ReadingState.preparing);
    if (_loaded) await output.resume();
  }

  Future<void> stop() async {
    _run++;
    _active = false;
    _paused = false;
    preparer.keepOnly(const []);
    _set(ReadingState.idle);
    await output.stop();
  }

  Future<void> next() => playFrom(_index + 1);
  Future<void> previous() => playFrom(_index - 1);

  Future<void> _playLoop(int run) async {
    try {
      while (run == _run) {
        final window = _paragraphs.skip(_index).take(ahead + 1).toList();
        preparer.keepOnly(window);
        final current = preparer.prepare(
          window.first,
          earlier: earlierThan(_index),
          passage: passageAt(_index),
        );
        for (var i = 1; i < window.length; i++) {
          // Errors here surface when the paragraph becomes the current one.
          preparer
              .prepare(
                window[i],
                earlier: earlierThan(_index + i),
                passage: passageAt(_index + i),
              )
              .ignore();
        }
        final item = await current;
        if (run != _run) return;
        await output.load(item.audioPath);
        if (run != _run) return;
        _loaded = true;
        _hindi = item.hindi;
        _set(_paused ? ReadingState.paused : ReadingState.playing);
        final done = output.finished();
        if (!_paused) unawaited(output.resume());
        await done;
        if (run != _run) return;
        _loaded = false;
        if (_index + 1 >= _paragraphs.length) {
          await stop();
          return;
        }
        _index++;
        _hindi = null;
        _set(_paused ? ReadingState.paused : ReadingState.preparing);
      }
    } catch (e) {
      if (run != _run) return;
      _active = false;
      _error = '$e';
      _cause = e;
      _set(ReadingState.error);
    }
  }

  void _set(ReadingState state) {
    _state = state;
    notifyListeners();
  }
}
