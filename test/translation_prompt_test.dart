import 'package:bolkitab/engines/translation_prompt.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the prompt keeps the context apart from the paragraph', () {
    final prompt = translationPrompt('She left.', ['Meera arrived.']);
    expect(prompt, contains('do not translate):\nMeera arrived.'));
    expect(prompt, endsWith('Paragraph to translate:\nShe left.'));
    expect(translationPrompt('Hello.', []), 'Paragraph to translate:\nHello.');
  });

  test('long context keeps its end, nearest the paragraph', () {
    final prompt = translationPrompt('Next.', ['a' * 3000, 'the nearest line']);
    expect(prompt.length, lessThan(1700));
    expect(prompt, contains('the nearest line'));
  });
}
