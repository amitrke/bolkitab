import 'dart:typed_data';

import 'package:pdfrx/pdfrx.dart';

import '../epub/epub_book.dart';
import 'pdf_text.dart';

/// Whether these bytes are a PDF, going by how every PDF starts.
bool isPdf(Uint8List bytes) =>
    bytes.length > 4 && String.fromCharCodes(bytes, 0, 5) == '%PDF-';

/// Reads the text of a PDF. Scanned pages have none, and some PDFs, often in
/// Indian languages, hold letters that don't come out as they look.
Future<EpubBook> parsePdf(Uint8List bytes, String title) async {
  pdfrxFlutterInitialize();
  PdfDocument? document;
  try {
    document = await PdfDocument.openData(bytes);
    final pages = [
      for (final page in document.pages)
        (await page.loadStructuredText()).fullText,
    ];
    final outline = <(String, int)>[
      for (final node in await document.loadOutline())
        if (node.dest != null) (node.title, node.dest!.pageNumber - 1),
    ];
    return pdfBook(title, pages, outline);
  } on EpubException {
    rethrow;
  } on PdfPasswordException {
    throw const EpubException(
      'This PDF needs a password, so BolKitab cannot open it.',
    );
  } catch (e) {
    throw EpubException('This file is not a readable PDF ($e).');
  } finally {
    await document?.dispose();
  }
}
