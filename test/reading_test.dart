import 'dart:io';

import 'package:bolkitab/reading/paragraph_preparer.dart';
import 'package:bolkitab/reading/reading_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

void main() {
  late Directory cache;
  late FakeTranslator translator;
  late FakeVoice voice;
  late FakeOutput output;
  late ReadingController controller;
  final book = [for (var i = 0; i < 8; i++) 'p$i'];

  setUp(() {
    cache = Directory.systemTemp.createTempSync('bolkitab');
    translator = FakeTranslator();
    voice = FakeVoice();
    output = FakeOutput();
    controller = ReadingController(
      ParagraphPreparer(translator, voice, cache),
      output,
      ahead: 2,
    )..paragraphs = book;
  });

  tearDown(() async {
    await controller.stop();
    // Let a job that was already running finish before removing its folder.
    await Future<void>.delayed(const Duration(milliseconds: 50));
    cache.deleteSync(recursive: true);
  });

  test('plays from the chosen paragraph and prepares the next ones', () async {
    await controller.playFrom(2);
    await until(() => output.played.length == 1 && voice.spoken.length == 3);
    expect(output.played, ['hi:p2']);
    expect(translator.translated, ['p2', 'p3', 'p4']);
    expect(controller.state, ReadingState.playing);
    expect(controller.hindi, 'hi:p2');

    output.finish();
    await until(() => output.played.length == 2 && voice.spoken.length == 4);
    expect(output.played.last, 'hi:p3');
    expect(translator.translated.last, 'p5');
  });

  test('each paragraph is sent with the three before it', () async {
    await controller.playFrom(4);
    await until(() => voice.spoken.length == 3);
    expect(translator.contexts, [
      ['p1', 'p2', 'p3'],
      ['p2', 'p3', 'p4'],
      ['p3', 'p4', 'p5'],
    ]);
  });

  test('replaying uses the saved translation and audio', () async {
    await controller.playFrom(0);
    await until(() => voice.spoken.length == 3);
    await controller.stop();
    await controller.playFrom(0);
    await until(() => output.played.length == 2);
    expect(translator.translated, ['p0', 'p1', 'p2']);
    expect(voice.spoken.length, 3);
  });

  test('pausing before audio is ready keeps it paused', () async {
    await controller.playFrom(0);
    await controller.pause();
    await until(() => controller.hindi != null);
    expect(controller.state, ReadingState.paused);
    expect(output.played, isEmpty);
    await controller.resume();
    expect(output.played, ['hi:p0']);
  });

  test('stops after the last paragraph', () async {
    await controller.playFrom(7);
    await until(() => output.played.length == 1);
    output.finish();
    await until(() => controller.state == ReadingState.idle);
  });

  test('an engine failure is reported when its paragraph is reached', () async {
    translator.failOn = 'p1';
    await controller.playFrom(0);
    await until(() => output.played.length == 1);
    expect(controller.state, ReadingState.playing);
    output.finish();
    await until(() => controller.state == ReadingState.error);
    expect(controller.error, contains('cannot translate'));

    translator.failOn = null;
    await controller.resume();
    await until(() => output.played.length == 2);
    expect(output.played.last, 'hi:p1');
  });

  test('jumping elsewhere drops the queued paragraphs', () async {
    await controller.playFrom(0);
    await controller.playFrom(5);
    await until(() => output.played.length == 1 && voice.spoken.length >= 3);
    expect(output.played, ['hi:p5']);
    expect(translator.translated, isNot(contains('p2')));
  });
}
