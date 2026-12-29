import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';

import '../reading/reading_controller.dart';

/// Plays the prepared files with just_audio.
class PlayerOutput implements AudioOutput {
  // Interruptions are handled by the media session handler, so that the
  // reading controller always knows whether it is paused.
  final player = AudioPlayer(handleInterruptions: false);

  @override
  Future<void> load(String path) async {
    await player.pause();
    await player.setFilePath(path);
  }

  @override
  Future<void> resume() async {
    final session = await AudioSession.instance;
    if (await session.setActive(true)) await player.play();
  }

  @override
  Future<void> pause() => player.pause();

  @override
  Future<void> stop() => player.stop();

  @override
  Future<void> setSpeed(double speed) => player.setSpeed(speed);

  @override
  Future<void> finished() => player.processingStateStream.firstWhere(
    (s) => s == ProcessingState.completed || s == ProcessingState.idle,
  );
}

/// Puts the reading controller behind the system's media controls, which is
/// what keeps it running with the screen off.
class ReadingAudioHandler extends BaseAudioHandler {
  final ReadingController controller;
  String bookTitle = '';
  bool _resumeAfterInterruption = false;

  ReadingAudioHandler(this.controller) {
    controller.addListener(_publish);
  }

  static Future<ReadingAudioHandler> start(ReadingController controller) async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.speech());
    final handler = await AudioService.init(
      builder: () => ReadingAudioHandler(controller),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.subnext.bolkitab.playback',
        androidNotificationChannelName: 'Reading aloud',
        androidNotificationOngoing: true,
        androidNotificationIcon: 'drawable/ic_notification',
      ),
    );
    session.becomingNoisyEventStream.listen((_) => controller.pause());
    session.interruptionEventStream.listen(handler._onInterruption);
    return handler;
  }

  void _onInterruption(AudioInterruptionEvent event) {
    if (event.begin) {
      final busy =
          controller.state == ReadingState.playing ||
          controller.state == ReadingState.preparing;
      _resumeAfterInterruption =
          busy && event.type != AudioInterruptionType.unknown;
      if (busy) controller.pause();
    } else if (_resumeAfterInterruption) {
      _resumeAfterInterruption = false;
      controller.resume();
    }
  }

  void _publish() {
    final state = controller.state;
    if (state != ReadingState.idle) {
      mediaItem.add(
        MediaItem(
          id: 'paragraph-${controller.index}',
          title: bookTitle,
          artist: 'Paragraph ${controller.index + 1} of ${controller.length}',
        ),
      );
    }
    // "Preparing" counts as playing: the service must stay in the foreground
    // while the next paragraph is translated and spoken.
    final playing =
        state == ReadingState.playing || state == ReadingState.preparing;
    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          playing ? MediaControl.pause : MediaControl.play,
          MediaControl.skipToNext,
          // The plugin's own stop icon fills the whole button.
          MediaControl.stop.copyWith(androidIcon: 'drawable/ic_stop'),
        ],
        androidCompactActionIndices: const [0, 1, 2],
        playing: playing,
        processingState: switch (state) {
          ReadingState.idle => AudioProcessingState.idle,
          ReadingState.preparing => AudioProcessingState.buffering,
          ReadingState.error => AudioProcessingState.error,
          _ => AudioProcessingState.ready,
        },
      ),
    );
  }

  @override
  Future<void> play() => controller.resume();
  @override
  Future<void> pause() => controller.pause();
  @override
  Future<void> stop() => controller.stop();
  @override
  Future<void> skipToNext() => controller.next();
  @override
  Future<void> skipToPrevious() => controller.previous();
}
