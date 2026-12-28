import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

/// A model shipped as a .tar.bz2, pinned by size and SHA-256.
class ModelArchive {
  final String url;
  final int size;
  final String sha256;
  const ModelArchive(this.url, this.size, this.sha256);
}

/// Downloads [archive], checks it and unpacks its top folder as [target].
/// [target] only appears once everything is in place.
Future<void> installModel(
  ModelArchive archive,
  Directory target, {
  void Function(int received)? onProgress,
  http.Client? client,
}) async {
  final work = Directory('${target.path}.part');
  if (await work.exists()) await work.delete(recursive: true);
  await work.create(recursive: true);
  final ownClient = client ?? http.Client();
  try {
    final packed = File(p.join(work.path, 'model.tar.bz2'));
    final response = await ownClient
        .send(http.Request('GET', Uri.parse(archive.url)))
        .timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) {
      throw Exception('Download failed (HTTP ${response.statusCode}).');
    }
    var received = 0;
    final sink = packed.openWrite();
    try {
      await sink.addStream(
        response.stream.timeout(const Duration(seconds: 60)).map((chunk) {
          received += chunk.length;
          onProgress?.call(received);
          return chunk;
        }),
      );
    } finally {
      await sink.close();
    }
    final digest = await sha256.bind(packed.openRead()).first;
    if (received != archive.size || digest.toString() != archive.sha256) {
      throw Exception('The downloaded model is damaged. Please try again.');
    }
    final out = p.join(work.path, 'files');
    await _unpackInBackground(packed.path, out);
    if (await target.exists()) await target.delete(recursive: true);
    await Directory(out).rename(target.path);
  } finally {
    if (client == null) ownClient.close();
    if (await work.exists()) await work.delete(recursive: true);
  }
}

// Kept apart so the isolate's closure captures only the two paths.
Future<void> _unpackInBackground(String packed, String out) =>
    Isolate.run(() => _unpack(packed, out));

Future<void> _unpack(String packed, String out) async {
  final tar = '$packed.tar';
  final input = InputFileStream(packed);
  final output = OutputFileStream(tar);
  BZip2Decoder().decodeStream(input, output);
  await output.close();
  await input.close();

  final tarInput = InputFileStream(tar);
  for (final file in TarDecoder().decodeStream(tarInput)) {
    if (!file.isFile) continue;
    // Drop the archive's top folder, and refuse paths that climb out.
    final parts = p.posix.split(p.posix.normalize(file.name));
    if (parts.length < 2) continue;
    final path = p.joinAll([out, ...parts.skip(1)]);
    if (!p.isWithin(out, path)) continue;
    await File(path).create(recursive: true);
    final target = OutputFileStream(path);
    file.writeContent(target);
    await target.close();
  }
  await tarInput.close();
}
