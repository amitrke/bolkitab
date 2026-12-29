import 'dart:typed_data';

import 'package:bolkitab/engines/wav.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List wav(List<int> data) {
  final header = ByteData(44);
  void text(int at, String s) {
    for (var i = 0; i < s.length; i++) {
      header.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  text(0, 'RIFF');
  header.setUint32(4, 36 + data.length, Endian.little);
  text(8, 'WAVE');
  text(12, 'fmt ');
  header.setUint32(16, 16, Endian.little);
  header.setUint16(20, 1, Endian.little);
  text(36, 'data');
  header.setUint32(40, data.length, Endian.little);
  return Uint8List.fromList([...header.buffer.asUint8List(), ...data]);
}

void main() {
  test('joined files hold both sounds under one header', () {
    expect(
      joinWavs([
        wav([1, 2]),
        wav([3, 4]),
      ]),
      wav([1, 2, 3, 4]),
    );
  });

  test('long text is split at sentence ends', () {
    expect(splitForSpeech('एक दो। तीन चार।', 10), ['एक दो।', 'तीन चार।']);
    expect(splitForSpeech('छोटा', 10), ['छोटा']);
    expect(splitForSpeech('a' * 25, 10).map((s) => s.length), [10, 10, 5]);
  });
}
