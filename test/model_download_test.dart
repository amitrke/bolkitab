import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:bolkitab/engines/model_download.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory temp;
  setUp(() => temp = Directory.systemTemp.createTempSync('bolkitab'));
  tearDown(() => temp.deleteSync(recursive: true));

  final tar = Archive()
    ..addFile(ArchiveFile.bytes('voice/model.onnx', utf8.encode('model')))
    ..addFile(ArchiveFile.bytes('voice/data/hi', utf8.encode('data')))
    ..addFile(ArchiveFile.bytes('voice/../../escape', utf8.encode('no')));
  final packed = BZip2Encoder().encodeBytes(TarEncoder().encodeBytes(tar));
  final client = MockClient((_) async => http.Response.bytes(packed, 200));

  test('downloads, checks and unpacks a model', () async {
    final target = Directory(p.join(temp.path, 'models', 'voice'));
    await installModel(
      ModelArchive(
        'https://example.test/v',
        packed.length,
        sha256.convert(packed).toString(),
      ),
      target,
      client: client,
    );
    expect(File(p.join(target.path, 'model.onnx')).readAsStringSync(), 'model');
    expect(File(p.join(target.path, 'data', 'hi')).readAsStringSync(), 'data');
    expect(File(p.join(temp.path, 'escape')).existsSync(), isFalse);
    expect(Directory('${target.path}.part').existsSync(), isFalse);
  });

  test('a damaged download installs nothing', () async {
    final target = Directory(p.join(temp.path, 'voice'));
    await expectLater(
      installModel(
        ModelArchive('https://example.test/v', packed.length, 'wrong'),
        target,
        client: client,
      ),
      throwsException,
    );
    expect(target.existsSync(), isFalse);
  });
}
