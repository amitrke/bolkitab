import 'dart:typed_data';

/// Splits [text] at sentence ends, or failing that at spaces, into pieces of at
/// most [limit] characters.
List<String> splitForSpeech(String text, int limit) {
  final pieces = <String>[];
  var rest = text.trim();
  while (rest.length > limit) {
    final head = rest.substring(0, limit);
    var cut = head.lastIndexOf(RegExp(r'[।۔.?!؟]'));
    if (cut < limit ~/ 2) cut = head.lastIndexOf(' ');
    if (cut <= 0) cut = limit - 1;
    pieces.add(rest.substring(0, cut + 1).trim());
    rest = rest.substring(cut + 1).trim();
  }
  if (rest.isNotEmpty) pieces.add(rest);
  return pieces;
}

/// Joins WAV files of one format into one.
Uint8List joinWavs(List<Uint8List> files) {
  final parts = [for (final file in files) _chunks(file)];
  final format = parts.first.format;
  final length = parts.fold(0, (sum, part) => sum + part.data.length);
  final out = BytesBuilder();
  void text(String s) => out.add(s.codeUnits);
  void size(int n) => out.add(
    (ByteData(4)..setUint32(0, n, Endian.little)).buffer.asUint8List(),
  );
  text('RIFF');
  size(4 + 8 + format.length + 8 + length);
  text('WAVE');
  text('fmt ');
  size(format.length);
  out.add(format);
  text('data');
  size(length);
  for (final part in parts) {
    out.add(part.data);
  }
  return out.takeBytes();
}

({Uint8List format, Uint8List data}) _chunks(Uint8List file) {
  final bytes = ByteData.sublistView(file);
  Uint8List? format, data;
  var at = 12;
  while (at + 8 <= file.length) {
    final name = String.fromCharCodes(file, at, at + 4);
    var size = bytes.getUint32(at + 4, Endian.little);
    // Some writers leave the size of the sound unfilled.
    if (at + 8 + size > file.length) size = file.length - at - 8;
    final body = Uint8List.sublistView(file, at + 8, at + 8 + size);
    if (name == 'fmt ') format = body;
    if (name == 'data') data = body;
    at += 8 + size + (size & 1);
  }
  if (format == null || data == null) {
    throw const FormatException('Not a WAV file');
  }
  return (format: format, data: data);
}
