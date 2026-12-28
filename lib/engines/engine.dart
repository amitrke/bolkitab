/// Progress of a setup: what is happening, and how far along from 0 to 1, or
/// null when that is unknown.
typedef SetupStatus = void Function(String status, double? progress);

/// What translation and voice engines share. An engine may need a one-time
/// setup (a model download, or later an API key) before it can be used.
abstract interface class Engine {
  /// Stable id; part of the cache key, so change it if output changes.
  String get id;
  String get label;

  /// What [prepare] will fetch, shown to the user before they agree to it.
  String get setupNote;

  Future<bool> isReady();

  /// Downloads whatever is missing. Does nothing when already ready.
  Future<void> prepare({SetupStatus? onStatus});

  Future<void> dispose();
}

abstract interface class TranslationEngine implements Engine {
  /// English to Hindi.
  Future<String> translate(String english);
}

abstract interface class VoiceEngine implements Engine {
  /// Extension of the files [synthesize] writes, without the dot.
  String get fileExtension;

  Future<void> synthesize(String hindi, String outputPath);
}
