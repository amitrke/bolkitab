import '../epub/epub_book.dart';

/// A PDF has lines on pages, not paragraphs, so those are worked out here.

/// Pages to a chapter when the file has no contents list.
const _pagesPerSection = 10;

final _sentenceEnd = RegExp(r'[.!?…।۔؟:]["”’)\]]?$');
final _pageNumber = RegExp(
  r'^(page\s*)?[-–—]?\s*(\d+|[ivxlc]+)\s*[-–—]?(\s*(of|/)\s*\d+)?$',
  caseSensitive: false,
);
final _speakable = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// Pdfium marks a word broken across lines with one of these.
final _brokenWord = RegExp('[\u0002\uFFFE]');

List<String> _lines(String page) => [
  for (final line in page.split('\n'))
    line.replaceAll(_brokenWord, '-').replaceAll(RegExp(r'\s+'), ' ').trim(),
];

/// The same header or footer on every page differs only by its number.
String _shape(String line) => line.replaceAll(RegExp(r'\d+'), '#');

/// Drops page numbers, and the lines repeated at the top or bottom of pages.
List<List<String>> _withoutMargins(List<List<String>> pages) {
  Iterable<int> edges(List<String> page) {
    final filled = [
      for (var i = 0; i < page.length; i++)
        if (page[i].isNotEmpty) i,
    ];
    return filled.isEmpty ? const [] : {filled.first, filled.last};
  }

  final seen = <String, int>{};
  for (final page in pages) {
    for (final i in edges(page)) {
      seen.update(_shape(page[i]), (n) => n + 1, ifAbsent: () => 1);
    }
  }
  final often = pages.length < 10 ? 3 : pages.length * 0.3;
  return [
    for (final page in pages)
      () {
        final drop = {
          for (final i in edges(page))
            if (_pageNumber.hasMatch(page[i]) ||
                seen[_shape(page[i])]! >= often)
              i,
        };
        return [
          for (var i = 0; i < page.length; i++)
            if (!drop.contains(i)) page[i],
        ];
      }(),
  ];
}

/// The length of a full line in this book.
int _fullLine(List<List<String>> pages) {
  final lengths = [
    for (final page in pages)
      for (final line in page)
        if (line.isNotEmpty) line.length,
  ]..sort();
  return lengths.isEmpty ? 0 : lengths[lengths.length * 3 ~/ 4];
}

/// Joins wrapped lines. A paragraph ends at a blank line, at a sentence that
/// stops short of the margin, or at a heading.
List<String> joinLines(List<String> lines, int fullLine) {
  final out = <String>[];
  var current = '';
  void flush() {
    if (_speakable.hasMatch(current)) out.add(current);
    current = '';
  }

  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    if (line.isEmpty) {
      flush();
      continue;
    }
    if (current.isEmpty) {
      current = line;
    } else if (current.endsWith('-') &&
        RegExp(r'^\p{Ll}', unicode: true).hasMatch(line)) {
      current = current.substring(0, current.length - 1) + line;
    } else {
      current = '$current $line';
    }
    final next = i + 1 < lines.length ? lines[i + 1] : '';
    final ends = _sentenceEnd.hasMatch(line) && line.length < fullLine * 0.85;
    // A very short line before a capital is a heading.
    final heading =
        line.length < fullLine * 0.5 &&
        !line.endsWith(',') &&
        RegExp(r'^[\p{Lu}"“]', unicode: true).hasMatch(next);
    if (ends || heading) flush();
  }
  flush();
  return out;
}

/// Builds a book from the text of each page. [outline] is the file's contents
/// list: titles with the page, from 0, each starts on.
EpubBook pdfBook(
  String title,
  List<String> pageTexts, [
  List<(String, int)> outline = const [],
]) {
  final pages = _withoutMargins([for (final page in pageTexts) _lines(page)]);
  final full = _fullLine(pages);

  final starts = <int, String>{};
  for (final (name, page) in outline) {
    if (page >= 0 && page < pages.length && name.trim().isNotEmpty) {
      starts.putIfAbsent(page, () => name.trim());
    }
  }
  if (starts.length < 2) {
    starts.clear();
    for (var i = 0; i < pages.length; i += _pagesPerSection) {
      final end = (i + _pagesPerSection).clamp(0, pages.length);
      starts[i] = 'Pages ${i + 1}–$end';
    }
  } else {
    starts.putIfAbsent(0, () => 'Start');
  }

  final from = starts.keys.toList()..sort();
  final chapters = <Chapter>[];
  final paragraphs = <String>[];
  for (var i = 0; i < from.length; i++) {
    final to = i + 1 < from.length ? from[i + 1] : pages.length;
    final lines = [for (final page in pages.sublist(from[i], to)) ...page];
    final start = paragraphs.length;
    for (final paragraph in joinLines(lines, full)) {
      paragraphs.addAll(splitLong(paragraph));
    }
    if (paragraphs.length == start) continue;
    chapters.add(Chapter(starts[from[i]]!, start, paragraphs.length - start));
  }
  if (paragraphs.isEmpty) {
    throw const EpubException(
      'No text was found in this PDF. Scanned pages cannot be read.',
    );
  }
  return EpubBook(title, '', chapters, paragraphs);
}
