import 'dart:io';

import 'package:bolkitab/reading/book_context.dart';
import 'package:bolkitab/reading/paragraph_preparer.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

void main() {
  late Directory folder;
  setUp(() => folder = Directory.systemTemp.createTempSync('bolkitab'));
  tearDown(() => folder.deleteSync(recursive: true));

  test('reads the people out of a reply that wraps them in other text', () {
    final found = parseCharacters(
      'Here:\n```json\n[{"name":"Lisa","hindi":"लिसा","gender":"Woman"},'
      '{"hindi":"x"}]\n```',
    );
    expect(found.single.line, 'Lisa (write as लिसा): woman');
    expect(parseCharacters('I cannot help.'), isEmpty);
    expect(parseCharacters('[not json]'), isEmpty);
  });

  test('keeps the first spelling, fills in gender, and is saved', () async {
    final context = await BookContext.open(folder, ['a book']);
    await context.learn(0, [Character('Dr. Sharma', hindi: 'डॉ. शर्मा')]);
    await context.learn(1, [
      Character('Sharma', hindi: 'सरमा', gender: Gender.woman),
    ]);
    await context.learn(2, [Character('Sharma', gender: Gender.man)]);

    final again = await BookContext.open(folder, ['a book']);
    expect(again.isScanned(2), isTrue);
    expect(again.characters.single.line, contains('डॉ. शर्मा): woman'));
    expect(again.mentionedIn('Then Sharma left.'), hasLength(1));
    expect(again.mentionedIn('The doctor left.'), isEmpty);
  });

  test('a correction or removal outlasts later scans', () async {
    final context = BookContext();
    await context.learn(0, [Character('Ravi'), Character('Anil')]);
    context.characters.first
      ..gender = Gender.man
      ..edited = true;
    context.characters.last.removed = true;
    await context.learn(1, [
      Character('Ravi', gender: Gender.woman),
      Character('Anil', gender: Gender.man),
    ]);
    expect(context.characters.single.gender, Gender.man);
  });

  test('a passage is scanned once and its people are sent along', () async {
    final translator = FakeContextualTranslator()
      ..reply = '[{"name":"Meera","gender":"woman"}]';
    final preparer = ParagraphPreparer(translator, FakeVoice(), folder)
      ..book = BookContext();
    const passage = Passage(0, 'Meera sat. She spoke.');
    await preparer.prepare('Meera sat.', passage: passage);
    await preparer.prepare(
      'She spoke.',
      earlier: ['Meera sat.'],
      passage: passage,
    );
    expect(translator.scanned, hasLength(1));
    expect(translator.people, [
      ['Meera: woman'],
      ['Meera: woman'],
    ]);
  });
}
