/// A language a book can be read or translated in.
class Language {
  final String code, name;

  /// The locale asked of the phone's speech.
  final String locale;
  final bool rightToLeft;
  const Language(this.code, this.name, this.locale, {this.rightToLeft = false});
}

const english = Language('en', 'English', 'en-US');
const hindi = Language('hi', 'Hindi', 'hi-IN');

/// Those Google ML Kit translates between on the phone.
const languages = [
  english,
  hindi,
  Language('bn', 'Bengali', 'bn-IN'),
  Language('gu', 'Gujarati', 'gu-IN'),
  Language('kn', 'Kannada', 'kn-IN'),
  Language('mr', 'Marathi', 'mr-IN'),
  Language('ta', 'Tamil', 'ta-IN'),
  Language('te', 'Telugu', 'te-IN'),
  Language('ur', 'Urdu', 'ur-PK', rightToLeft: true),
];

Language? languageByCode(String? code) =>
    languages.where((l) => l.code == code).firstOrNull;

/// Unicode blocks that give a language away.
const _scripts = {
  'hi': (0x0900, 0x097F),
  'bn': (0x0980, 0x09FF),
  'gu': (0x0A80, 0x0AFF),
  'ta': (0x0B80, 0x0BFF),
  'te': (0x0C00, 0x0C7F),
  'kn': (0x0C80, 0x0CFF),
  'ur': (0x0600, 0x06FF),
};

/// The language of a book, from the letters in it. What the file [declared] is
/// often wrong, so it only settles which of the languages sharing a script it
/// is. A book in Latin letters is taken to be English.
Language detectLanguage(Iterable<String> paragraphs, [String declared = '']) {
  final counts = <String, int>{};
  var letters = 0;
  // The middle of the book, past any front matter in another language.
  final list = paragraphs.toList();
  for (final paragraph in list.skip(list.length ~/ 4)) {
    for (final c in paragraph.codeUnits) {
      if (c >= 0x41 && c <= 0x5A || c >= 0x61 && c <= 0x7A) {
        letters++;
        continue;
      }
      for (final MapEntry(:key, :value) in _scripts.entries) {
        if (c >= value.$1 && c <= value.$2) {
          letters++;
          counts[key] = (counts[key] ?? 0) + 1;
          break;
        }
      }
    }
    if (letters > 5000) break;
  }
  for (final MapEntry(:key, :value) in counts.entries) {
    if (value * 2 <= letters) continue;
    if (key == 'hi' && declared.toLowerCase().startsWith('mr')) {
      return languageByCode('mr')!;
    }
    return languageByCode(key)!;
  }
  return english;
}
