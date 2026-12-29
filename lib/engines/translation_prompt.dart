/// What the translators that understand instructions are told.
const translationSystem =
    'You translate English books into natural spoken Hindi. Reply with only '
    'the Hindi translation of the paragraph to translate. Use each speaker’s '
    'gender for Hindi verb forms. Write every word, including names, in '
    'Devanagari, and use correct Hindi grammar. When a list of the people in '
    'the book is given, use their gender and the Hindi spelling of their names.';

/// How much of the preceding text is sent along, in characters.
const _contextLimit = 1500;

/// The request for one paragraph, with the text before it for context.
String translationPrompt(
  String english,
  List<String> earlier, [
  List<String> characters = const [],
]) {
  var context = earlier.join('\n');
  if (context.length > _contextLimit) {
    context = context.substring(context.length - _contextLimit);
  }
  return [
    if (characters.isNotEmpty)
      'People in this book:\n${characters.join('\n')}\n',
    if (context.isNotEmpty) 'Earlier text (do not translate):\n$context\n',
    'Paragraph to translate:\n$english',
  ].join('\n');
}
