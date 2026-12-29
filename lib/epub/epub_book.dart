import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;
import 'package:path/path.dart' as p;
import 'package:xml/xml.dart';

class EpubException implements Exception {
  final String message;
  const EpubException(this.message);
  @override
  String toString() => message;
}

class Chapter {
  final String title;

  /// Index into [EpubBook.paragraphs] of the chapter's first paragraph.
  final int start;
  final int length;
  const Chapter(this.title, this.start, this.length);
}

/// A book flattened into one list of paragraphs, so reading runs on across
/// chapters.
class EpubBook {
  final String title;
  final String author;

  /// The language code the file declares, often wrongly; may be empty.
  final String language;
  final List<Chapter> chapters;
  final List<String> paragraphs;

  /// Where a newly opened book starts: past the cover, copyright and contents.
  final int start;
  const EpubBook(
    this.title,
    this.author,
    this.chapters,
    this.paragraphs, {
    this.start = 0,
    this.language = '',
  });

  int chapterOf(int paragraph) {
    for (var i = chapters.length - 1; i >= 0; i--) {
      if (paragraph >= chapters[i].start) return i;
    }
    return 0;
  }
}

/// Font obfuscation is listed in encryption.xml too, but is not DRM.
const _fontObfuscation = {
  'http://www.idpf.org/2008/embedding',
  'http://ns.adobe.com/pdf/enc#RC',
};

/// Longer paragraphs are cut at sentence ends, so the first audio comes sooner.
const maxParagraphLength = 500;

EpubBook parseEpub(Uint8List bytes) {
  try {
    return _parse(bytes);
  } on EpubException {
    rethrow;
  } catch (e) {
    throw EpubException('This file is not a readable EPUB ($e).');
  }
}

EpubBook _parse(Uint8List bytes) {
  final files = {
    for (final f in ZipDecoder().decodeBytes(bytes))
      if (f.isFile) f.name: f,
  };
  String? read(String name) {
    final data = files[name]?.readBytes();
    return data == null ? null : _decode(data);
  }

  final container = read('META-INF/container.xml');
  if (container == null) {
    throw const EpubException('This file is not an EPUB.');
  }
  final opfPath = XmlDocument.parse(container)
      .findAllElements('rootfile', namespaceUri: '*')
      .first
      .getAttribute('full-path')!;
  final opf = XmlDocument.parse(read(opfPath)!);
  Iterable<XmlElement> all(String name) =>
      opf.findAllElements(name, namespaceUri: '*');

  String resolve(String base, String href) => p.posix.normalize(
    p.posix.join(
      p.posix.dirname(base),
      Uri.decodeComponent(href.split('#').first),
    ),
  );

  final manifest = {
    for (final item in all('item'))
      item.getAttribute('id'): item.getAttribute('href'),
  };
  final spine = [
    for (final ref in all('itemref'))
      if (ref.getAttribute('linear') != 'no' &&
          manifest[ref.getAttribute('idref')] != null)
        resolve(opfPath, manifest[ref.getAttribute('idref')]!),
  ];

  final encryption = read('META-INF/encryption.xml');
  if (encryption != null) {
    final doc = XmlDocument.parse(encryption);
    for (final data in doc.findAllElements(
      'EncryptedData',
      namespaceUri: '*',
    )) {
      final method = data
          .findAllElements('EncryptionMethod', namespaceUri: '*')
          .firstOrNull
          ?.getAttribute('Algorithm');
      if (_fontObfuscation.contains(method)) continue;
      final uri = data
          .findAllElements('CipherReference', namespaceUri: '*')
          .firstOrNull
          ?.getAttribute('URI');
      if (uri != null && spine.contains(Uri.decodeComponent(uri))) {
        throw const EpubException(
          'This book is DRM-protected, so BolKitab cannot open it.',
        );
      }
    }
  }

  // The book's own mark for where its text begins, when it has one.
  String? textStart;
  for (final ref in all('reference')) {
    final href = ref.getAttribute('href');
    if (ref.getAttribute('type') == 'text' && href != null) {
      textStart = resolve(opfPath, href);
    }
  }
  for (final item in all('item')) {
    final href = item.getAttribute('href');
    final properties = item.getAttribute('properties') ?? '';
    if (href == null || !properties.split(' ').contains('nav')) continue;
    final navPath = resolve(opfPath, href);
    final link = html
        .parse(read(navPath) ?? '')
        .querySelectorAll('a')
        .where((a) => a.attributes['epub:type'] == 'bodymatter')
        .firstOrNull
        ?.attributes['href'];
    if (link != null) textStart = resolve(navPath, link);
  }

  final chapters = <Chapter>[];
  final paragraphs = <String>[];
  int? markedStart;
  for (final path in spine) {
    final source = read(path);
    if (source == null) continue;
    final body = html.parse(source).body;
    if (body == null) continue;
    final blocks = _blocks(body);
    if (blocks.isEmpty) continue;
    final heading = body.querySelector('h1, h2, h3');
    // Not heading.text, which joins the words on either side of a <br>.
    var title = heading == null ? '' : _blocks(heading).join(' ');
    if (title.isEmpty) title = 'Section ${chapters.length + 1}';
    final start = paragraphs.length;
    if (path == textStart) markedStart = start;
    for (final block in blocks) {
      paragraphs.addAll(splitLong(block));
    }
    chapters.add(Chapter(title, start, paragraphs.length - start));
  }
  if (paragraphs.isEmpty) {
    throw const EpubException('No readable text was found in this book.');
  }

  String meta(String name) => _collapse(all(name).firstOrNull?.innerText ?? '');
  final title = meta('title');
  // Otherwise the first heading that sounds like the start of the text.
  final start =
      markedStart ??
      chapters.where((c) => _opening.hasMatch(c.title)).firstOrNull?.start ??
      0;
  return EpubBook(
    title.isEmpty ? 'Untitled' : title,
    meta('creator'),
    chapters,
    paragraphs,
    start: start,
    language: meta('language'),
  );
}

String _decode(Uint8List data) {
  if (data.length >= 2 &&
      ((data[0] == 0xff && data[1] == 0xfe) ||
          (data[0] == 0xfe && data[1] == 0xff))) {
    final little = data[0] == 0xff;
    return String.fromCharCodes([
      for (var i = 2; i + 1 < data.length; i += 2)
        little ? data[i] | data[i + 1] << 8 : data[i] << 8 | data[i + 1],
    ]);
  }
  final text = utf8.decode(data, allowMalformed: true);
  return text.startsWith('\uFEFF') ? text.substring(1) : text;
}

const _blockTags = {
  'address', 'article', 'aside', 'blockquote', 'body', 'dd', 'div', 'dl', 'dt',
  'figcaption', 'figure', 'footer', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6',
  'header', 'hr', 'li', 'main', 'ol', 'p', 'pre', 'section', 'table', 'td',
  'th', 'tr', 'ul', //
};
final _opening = RegExp(
  r'^(prologue|preface|foreword|introduction|chapter\b|part\b|(1|one|i)\b)',
  caseSensitive: false,
);
const _skippedTags = {'script', 'style', 'nav', 'svg', 'math'};
final _speakable = RegExp(r'[\p{L}\p{N}]', unicode: true);

String _collapse(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();

List<String> _blocks(dom.Element body) {
  final out = <String>[];
  final buffer = StringBuffer();
  void flush() {
    final text = _collapse(buffer.toString());
    buffer.clear();
    if (_speakable.hasMatch(text)) out.add(text);
  }

  void walk(dom.Node node) {
    if (node is dom.Text) {
      buffer.write(node.data);
    } else if (node is dom.Element) {
      final tag = node.localName;
      if (_skippedTags.contains(tag)) return;
      if (tag == 'br') buffer.write(' ');
      final block = _blockTags.contains(tag);
      if (block) flush();
      node.nodes.forEach(walk);
      if (block) flush();
    }
  }

  walk(body);
  flush();
  return out;
}

List<String> splitLong(String text, {int max = maxParagraphLength}) {
  if (text.length <= max) return [text];
  final out = <String>[];
  var current = '';
  for (var sentence in text.split(RegExp(r'(?<=[.!?…।۔؟]["”’)]?)\s+'))) {
    // A "sentence" with no end in sight is cut between words.
    while (sentence.length > max) {
      var cut = sentence.lastIndexOf(' ', max);
      if (cut <= 0) cut = max;
      if (current.isNotEmpty) out.add(current);
      current = '';
      out.add(sentence.substring(0, cut).trim());
      sentence = sentence.substring(cut).trim();
    }
    if (current.isEmpty) {
      current = sentence;
    } else if (current.length + 1 + sentence.length <= max) {
      current = '$current $sentence';
    } else {
      out.add(current);
      current = sentence;
    }
  }
  if (current.isNotEmpty) out.add(current);
  return out;
}
