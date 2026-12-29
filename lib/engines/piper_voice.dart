import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import 'engine.dart';
import 'model_download.dart';

/// A Piper Hindi voice that can be downloaded.
class PiperVoiceModel {
  final String name, label;
  final int size;
  final String sha256;
  const PiperVoiceModel(this.name, this.label, this.size, this.sha256);

  String get folder => 'vits-piper-hi_IN-$name-medium';

  ModelArchive get archive => ModelArchive(
    'https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/'
    '$folder.tar.bz2',
    size,
    sha256,
  );
}

/// Both are trained on AI4Bharat data under CC BY-NC-SA 4.0.
const piperVoices = [
  PiperVoiceModel(
    'pratham',
    'Pratham',
    67238438,
    '2084d321e1d2752f2b64ed3012ba27751df01a80da46f52920098cdcb7e35648',
  ),
  PiperVoiceModel(
    'priyamvada',
    'Priyamvada',
    67240610,
    '399d91cc97eb288725633261f26b715f9a971e3bf7ec4fa1d7910cd0080d37eb',
  ),
];

/// A Piper Hindi voice run on the phone by sherpa-onnx.
class PiperVoice implements VoiceEngine {
  final PiperVoiceModel voice;
  PiperVoice(this.voice);
  _TtsWorker? _worker;

  @override
  String get id => 'piper-hi-${voice.name}-medium';

  @override
  String get label => '${voice.label} Hindi voice';

  @override
  String get description =>
      'A 65 MB download. Sounds the same on every phone.\n'
      'Voice data: AI4Bharat, CC BY-NC-SA 4.0.';

  @override
  String get setupNote => '${voice.label} Hindi voice, about 65 MB';

  @override
  String get fileExtension => 'wav';

  Future<Directory> _dir() async => Directory(
    p.join(
      (await getApplicationSupportDirectory()).path,
      'models',
      voice.folder,
    ),
  );

  @override
  Future<bool> isReady() async => (await _dir()).exists();

  @override
  Future<void> prepare({SetupStatus? onStatus}) async {
    if (await isReady()) return;
    var shown = -1;
    await installModel(
      voice.archive,
      await _dir(),
      onProgress: (received) {
        final percent = received * 100 ~/ voice.size;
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
    final worker = _worker ??= await _TtsWorker.start(
      (await _dir()).path,
      voice.name,
    );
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

  static Future<_TtsWorker> start(String modelDir, String name) async {
    final ready = ReceivePort();
    await Isolate.spawn(_main, (modelDir, name, ready.sendPort));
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

  static Future<void> _main((String, String, SendPort) args) async {
    final (dir, name, ready) = args;
    final sherpa.OfflineTts tts;
    try {
      sherpa.initBindings();
      tts = sherpa.OfflineTts(
        sherpa.OfflineTtsConfig(
          model: sherpa.OfflineTtsModelConfig(
            vits: sherpa.OfflineTtsVitsModelConfig(
              model: p.join(dir, 'hi_IN-$name-medium.onnx'),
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
