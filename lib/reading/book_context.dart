import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../language.dart';

enum Gender { woman, man, unknown }

/// A person in the book, as the translator should treat them.
class Character {
  final String name;
  String hindi;
  Gender gender;

  /// Corrected by the reader: the model no longer changes it.
  bool edited;

  /// Removed by the reader: kept so a later scan does not bring it back.
  bool removed;
  Character(
    this.name, {
    this.hindi = '',
    this.gender = Gender.unknown,
    this.edited = false,
    this.removed = false,
  });

  /// The line sent with a paragraph.
  String get line {
    final spelled = hindi.isEmpty ? name : '$name (write as $hindi)';
    return gender == Gender.unknown ? spelled : '$spelled: ${gender.name}';
  }

  Map<String, Object> toJson() => {
    'name': name,
    'hindi': hindi,
    'gender': gender.name,
    'edited': edited,
    'removed': removed,
  };

  static Character fromJson(Map<String, dynamic> json) => Character(
    '${json['name']}',
    hindi: '${json['hindi'] ?? ''}',
    gender:
        Gender.values.asNameMap()['${json['gender']}'.toLowerCase()] ??
        Gender.unknown,
    edited: json['edited'] == true,
    removed: json['removed'] == true,
  );
}

const _titles = {'mr', 'mrs', 'ms', 'miss', 'dr', 'sir', 'lady', 'the', 'old'};

List<String> _words(String name) => name
    .toLowerCase()
    .split(RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true))
    .where((w) => w.isNotEmpty)
    .toList();

/// What has been learnt about one book's people while listening to it, kept in
/// a JSON file.
class BookContext {
  final File? _file;
  final _characters = <Character>[];
  final _scanned = <int>{};
  BookContext([this._file]);

  static Future<BookContext> open(
    Directory folder,
    List<String> paragraphs, {
    String language = 'hi',
  }) async {
    final id = sha256.convert(utf8.encode(paragraphs.join('\n')));
    // Names are spelled differently in each language.
    final name = language == 'hi' ? '$id' : '$id-$language';
    final context = BookContext(File(p.join(folder.path, '$name.json')));
    try {
      final json = jsonDecode(await context._file!.readAsString());
      context._scanned.addAll((json['scanned'] as List).cast<int>());
      context._characters.addAll([
        for (final c in json['characters']) Character.fromJson(c),
      ]);
    } on FileSystemException {
      // A new book.
    } catch (_) {
      // A damaged file is learnt again.
      context._scanned.clear();
      context._characters.clear();
    }
    return context;
  }

  /// Those the reader has not removed.
  List<Character> get characters => [
    for (final c in _characters)
      if (!c.removed) c,
  ];

  bool isScanned(int block) => _scanned.contains(block);

  /// The people named in [text], to send along with it.
  List<Character> mentionedIn(String text) {
    final words = _words(text).toSet();
    return [
      for (final c in characters)
        if (_words(c.name)
            .any((w) => !_titles.contains(w) && words.contains(w)))
          c,
    ];
  }

  Character? _match(String name) {
    final words = _words(name).toSet();
    for (final c in _characters) {
      final other = _words(c.name).toSet();
      // "Lisa" and "Lisa Allen" are one person.
      if (words.containsAll(other) || other.containsAll(words)) return c;
    }
    return null;
  }

  /// Adds what a scan of [block] found. What is already known stays, so names
  /// are spelled the same way all through the book.
  Future<void> learn(int block, List<Character> found) async {
    for (final new_ in found) {
      if (_words(new_.name).isEmpty) continue;
      final known = _match(new_.name);
      if (known == null) {
        _characters.add(new_);
      } else if (!known.edited) {
        if (known.hindi.isEmpty) known.hindi = new_.hindi;
        if (known.gender == Gender.unknown) known.gender = new_.gender;
      }
    }
    _scanned.add(block);
    await save();
  }

  Future<void> save() async {
    final file = _file;
    if (file == null) return;
    await file.parent.create(recursive: true);
    final part = File('${file.path}.part');
    await part.writeAsString(
      jsonEncode({
        'scanned': _scanned.toList(),
        'characters': [for (final c in _characters) c.toJson()],
      }),
    );
    await part.rename(file.path);
  }
}

/// What the model is told when asked who is in a passage.
String characterSystem(Language language) =>
    'You list the people in a passage from a book, for a ${language.name} '
    'translator. Reply with only a JSON array. Each item is {"name": the name '
    'as written in the passage, "spelled": the name written in '
    '${language.name}, "gender": "woman", "man" or "unknown"}. Include only '
    'people. Take the gender only from what the passage says, such as he or '
    'she; otherwise use "unknown".';

/// Reads the reply to [characterSystem]; anything unusable is left out.
List<Character> parseCharacters(String reply) {
  final start = reply.indexOf('[');
  final end = reply.lastIndexOf(']');
  if (start < 0 || end < start) return const [];
  try {
    return [
      for (final item in jsonDecode(reply.substring(start, end + 1)) as List)
        if (item is Map<String, dynamic> && item['name'] is String)
          Character.fromJson({
            'name': item['name'],
            'hindi': item['spelled'] ?? item['hindi'],
            'gender': item['gender'],
          }),
    ];
  } on FormatException {
    return const [];
  }
}
