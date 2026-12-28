import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:bolkitab/epub/epub_book.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List epub(Map<String, String> extra) {
  final files = {
    'META-INF/container.xml':
        '<container xmlns="urn:oasis:names:tc:opendocument:xmlns:container">'
        '<rootfiles><rootfile full-path="OPS/book.opf"/></rootfiles>'
        '</container>',
    'OPS/book.opf':
        '<package xmlns="http://www.idpf.org/2007/opf" '
        'xmlns:dc="http://purl.org/dc/elements/1.1/"><metadata>'
        '<dc:title>A Test Book</dc:title><dc:creator>Someone</dc:creator>'
        '</metadata><manifest>'
        '<item id="two" href="text/two.xhtml"/>'
        '<item id="one" href="text/chapter%20one.xhtml"/>'
        '</manifest><spine><itemref idref="one"/><itemref idref="two"/>'
        '</spine></package>',
    'OPS/text/chapter one.xhtml':
        '<html><body><h1>The<br/>Start</h1>'
        '<nav><p>Contents</p></nav>'
        '<div>Loose text <p>First <em>paragraph</em>.</p></div>'
        '<p>***</p><ul><li>An item</li></ul></body></html>',
    'OPS/text/two.xhtml': '<html><body><p>Second file.</p></body></html>',
    ...extra,
  };
  final archive = Archive();
  files.forEach((name, text) {
    archive.addFile(ArchiveFile.bytes(name, utf8.encode(text)));
  });
  return ZipEncoder().encodeBytes(archive);
}

String encrypted(String algorithm, String uri) =>
    '<encryption xmlns="urn:oasis:names:tc:opendocument:xmlns:container" '
    'xmlns:e="http://www.w3.org/2001/04/xmlenc#"><e:EncryptedData>'
    '<e:EncryptionMethod Algorithm="$algorithm"/><e:CipherData>'
    '<e:CipherReference URI="$uri"/></e:CipherData></e:EncryptedData>'
    '</encryption>';

void main() {
  test('reads paragraphs and chapters in spine order', () {
    final book = parseEpub(epub({}));
    expect(book.title, 'A Test Book');
    expect(book.author, 'Someone');
    expect(book.paragraphs, [
      'The Start',
      'Loose text',
      'First paragraph.',
      'An item',
      'Second file.',
    ]);
    expect(book.chapters.map((c) => c.title), ['The Start', 'Section 2']);
    expect(book.chapterOf(3), 0);
    expect(book.chapterOf(4), 1);
  });

  test('a new book starts past the front matter', () {
    const page = '<html><body><h1>';
    const end = '</h1><p>Text.</p></body></html>';
    final book = parseEpub(
      epub({
        'OPS/text/chapter one.xhtml': '${page}Copyright$end',
        'OPS/text/two.xhtml': '${page}Prologue$end',
      }),
    );
    expect(book.start, 2);
    expect(parseEpub(epub({})).start, 0);
  });

  test('refuses a DRM-protected book', () {
    final bytes = epub({
      'META-INF/encryption.xml': encrypted(
        'http://www.w3.org/2001/04/xmlenc#aes128-cbc',
        'OPS/text/two.xhtml',
      ),
    });
    expect(
      () => parseEpub(bytes),
      throwsA(
        isA<EpubException>().having(
          (e) => e.message,
          'message',
          contains('DRM'),
        ),
      ),
    );
  });

  test('obfuscated fonts are not DRM', () {
    final bytes = epub({
      'META-INF/encryption.xml': encrypted(
        'http://www.idpf.org/2008/embedding',
        'OPS/fonts/a.otf',
      ),
    });
    expect(parseEpub(bytes).paragraphs, hasLength(5));
  });

  test('a file that is not an EPUB gives a readable error', () {
    expect(
      () => parseEpub(Uint8List.fromList([1, 2, 3])),
      throwsA(isA<EpubException>()),
    );
  });

  test('long paragraphs are cut at sentence ends without losing words', () {
    final text = List.filled(60, 'This is one sentence.').join(' ');
    final parts = splitLong(text);
    expect(parts.length, greaterThan(1));
    expect(parts.every((p) => p.length <= maxParagraphLength), isTrue);
    expect(parts.every((p) => p.endsWith('.')), isTrue);
    expect(parts.join(' '), text);

    final unbroken = List.filled(200, 'word').join(' ');
    expect(splitLong(unbroken).join(' '), unbroken);
  });
}
