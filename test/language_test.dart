import 'dart:io';

import 'package:bolkitab/language.dart';
import 'package:bolkitab/reading/paragraph_preparer.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

void main() {
  test('tells the language from the letters, not what the file says', () {
    expect(detectLanguage(['She left.'], 'hi').code, 'en');
    expect(detectLanguage(['वह चली गई।'], 'en').code, 'hi');
    expect(detectLanguage(['ती निघून गेली.'], 'mr-IN').code, 'mr');
    expect(detectLanguage(['அவள் சென்றாள்.']).code, 'ta');
    expect(
      detectLanguage(['A Hindi word, किताब, in English text.']).code,
      'en',
    );
  });

  test('a book in the language wanted is spoken as it is', () async {
    final cache = Directory.systemTemp.createTempSync('bolkitab');
    final translator = FakeTranslator();
    final voice = FakeVoice();
    final preparer = ParagraphPreparer(translator, voice, cache)
      ..translating = false;
    expect((await preparer.prepare('वह गई।')).hindi, 'वह गई।');
    expect(await preparer.translate('वह गई।'), 'वह गई।');
    expect(voice.spoken, ['वह गई।']);
    expect(translator.translated, isEmpty);
    cache.deleteSync(recursive: true);
  });

  test('a translation nobody is waiting for is not made', () async {
    final cache = Directory.systemTemp.createTempSync('bolkitab');
    final translator = FakeTranslator();
    final preparer = ParagraphPreparer(translator, FakeVoice(), cache);
    expect(await preparer.translate('Gone.', wanted: () => false), isNull);
    expect(await preparer.translate('Here.'), 'hi:Here.');
    expect(translator.translated, ['Here.']);
    cache.deleteSync(recursive: true);
  });
}
