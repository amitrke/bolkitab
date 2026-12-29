import 'package:bolkitab/epub/epub_book.dart';
import 'package:bolkitab/pdf/pdf_text.dart';
import 'package:flutter_test/flutter_test.dart';

/// A page as a PDF gives it: wrapped lines between a header and a page number.
String page(int number, String body) => 'The Lantern Maker\n$body\n$number';

const first =
    'Chapter One\n'
    'Meera opened the shop every morning before the sun had re-\n'
    'ached the river, and her grandfather watched her from the\n'
    'back room.\n'
    'He had made lanterns there for fifty years and he still liked\n'
    'to sit among them while the town woke up around the two';
const second =
    'of them.\n'
    'A boy came in holding a broken frame and asked whether it';
const third = 'could be mended before evening came to the riverside town.';

void main() {
  test('joins lines into paragraphs across pages, without margins', () {
    final book = pdfBook('Lanterns', [
      page(1, first),
      page(2, second),
      page(3, third),
    ]);
    expect(book.paragraphs, [
      'Chapter One',
      'Meera opened the shop every morning before the sun had reached the '
          'river, and her grandfather watched her from the back room.',
      'He had made lanterns there for fifty years and he still liked to sit '
          'among them while the town woke up around the two of them.',
      'A boy came in holding a broken frame and asked whether it could be '
          'mended before evening came to the riverside town.',
    ]);
    expect(book.chapters.single.title, 'Pages 1–3');
  });

  test('takes chapters from the contents list', () {
    final book = pdfBook(
      'Lanterns',
      ['The first page.', 'The second page.'],
      [('One', 0), ('Two', 1)],
    );
    expect(book.chapters.map((c) => c.title), ['One', 'Two']);
    expect(book.chapters.last.start, 1);
  });

  test('a scanned PDF says why it cannot be read', () {
    expect(() => pdfBook('Scan', ['', '']), throwsA(isA<EpubException>()));
  });
}
