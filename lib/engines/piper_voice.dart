import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import 'engine.dart';
import 'model_download.dart';

const _name = 'vits-piper-hi_IN-pratham-medium';
const _archive = ModelArchive(
  'https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/$_name.tar.bz2',
  67238438,
  '2084d321e1d2752f2b64ed3012ba27751df01a80da46f52920098cdcb7e35648',
);

/// A Piper Hindi voice run on the phone by sherpa-onnx.
class PiperVoice implements VoiceEngine {
  _TtsWorker? _worker;

  @override
  String get id => 'piper-hi-pratham-medium';

  @override
  String get label => 'Piper Hindi voice (on this phone)';

  @override
  String get setupNote => 'Piper Hindi voice, about 65 MB';

  @override
  String get fileExtension => 'wav';

  Future<Directory> _dir() async => Directory(
    p.join((await getApplicationSupportDirectory()).path, 'models', _name),
  );

  @override
  Future<bool> isReady() async => (await _dir()).exists();

  @override
  Future<void> prepare({SetupStatus? onStatus}) async {
    if (await isReady()) return;
    var shown = -1;
    await installModel(
      _archive,
      await _dir(),
      onProgress: (received) {
        final percent = received * 100 ~/ _archive.size;
        if (percent == shown) return;
        shown = percent;
        if (percent < 100) {
          onStatus?.call('Downloading the voice… $percent%', percent / 100);
        } else {
          onStatus?.call('Unpacking the voice…', null);
        }
      },
    );
  }

  @override
  Future<void> synthesize(String hindi, String outputPath) async {
    final worker = _worker ??= await _TtsWorker.start((await _dir()).path);
    await worker.synthesize(hindi, outputPath);
  }

  @override
  Future<void> dispose() async {
    _worker?.close();
    _worker = null;
  }
}

/// Keeps the voice loaded in its own isolate, so synthesis never blocks the UI.
class _TtsWorker {
  final SendPort _requests;
  _TtsWorker(this._requests);

  static Future<_TtsWorker> start(String modelDir) async {
    final ready = ReceivePort();
    await Isolate.spawn(_main, (modelDir, ready.sendPort));
    final first = await ready.first;
    if (first is! SendPort) throw Exception('Could not load the voice: $first');
    return _TtsWorker(first);
  }

  Future<void> synthesize(String text, String path) async {
    final reply = ReceivePort();
    _requests.send((text, path, reply.sendPort));
    final error = await reply.first;
    if (error != null) throw Exception('Speech failed: $error');
  }

  void close() => _requests.send(null);

  static Future<void> _main((String, SendPort) args) async {
    final (dir, ready) = args;
    final sherpa.OfflineTts tts;
    try {
      sherpa.initBindings();
      tts = sherpa.OfflineTts(
        sherpa.OfflineTtsConfig(
          model: sherpa.OfflineTtsModelConfig(
            vits: sherpa.OfflineTtsVitsModelConfig(
              model: p.join(dir, 'hi_IN-pratham-medium.onnx'),
              tokens: p.join(dir, 'tokens.txt'),
              dataDir: p.join(dir, 'espeak-ng-data'),
            ),
            numThreads: 2,
            debug: false,
          ),
        ),
      );
    } catch (e) {
      ready.send('$e');
      return;
    }
    final requests = ReceivePort();
    ready.send(requests.sendPort);
    await for (final request in requests) {
      if (request == null) break;
      final (text, path, reply) = request as (String, String, SendPort);
      try {
        final audio = tts.generate(text: text);
        if (audio.samples.isEmpty ||
            !sherpa.writeWave(
              filename: path,
              samples: audio.samples,
              sampleRate: audio.sampleRate,
            )) {
          throw Exception('no audio was produced');
        }
        reply.send(null);
      } catch (e) {
        reply.send('$e');
      }
    }
    tts.free();
    requests.close();
  }
}
