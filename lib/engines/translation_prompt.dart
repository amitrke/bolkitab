import '../language.dart';

/// What the translators that understand instructions are told.
String translationSystem(Language from, Language to) =>
    'You translate ${from.name} books into natural spoken ${to.name}. Reply '
    'with only the ${to.name} translation of the paragraph to translate. Use '
    'each speaker’s gender for verb forms where ${to.name} has them. Write '
    'every word, including names, in the usual script of ${to.name}, and use '
    'correct grammar. When a list of the people in the book is given, use '
    'their gender and the ${to.name} spelling of their names.';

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
