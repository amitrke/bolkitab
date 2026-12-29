import '../language.dart';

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
  /// One line for the person choosing between translators.
  String get description;

  /// Whether [translate] reads `earlier`, so the same paragraph can come out
  /// differently in another place.
  bool get usesContext;

  /// Sets what [translate] turns into what. [id], [setupNote] and [isReady]
  /// follow it.
  void translateBetween(Language from, Language to);

  /// [earlier] is the book's text just before [english], which despite its
  /// name is in whatever language the book is.
  Future<String> translate(
    String english, {
    List<String> earlier,
    List<String> characters,
  });
}

/// A translator that follows instructions, so it can also be asked who is in a
/// passage.
abstract interface class ContextualTranslator implements TranslationEngine {
  Future<String> complete(String system, String prompt);
}

/// An online translator that works with the user's own API key.
abstract interface class KeyedTranslator implements ContextualTranslator {
  String get apiKey;
  String get model;

  /// Shown where the key is typed: where to get one and what gets sent.
  String get keyNote;

  /// An empty [apiKey] removes the key; an empty [model] picks the default.
  Future<void> save({required String apiKey, required String model});
}

/// A failure with a message fit to show.
class EngineException implements Exception {
  final String message;
  const EngineException(this.message);

  @override
  String toString() => message;
}

abstract interface class VoiceEngine implements Engine {
  /// One line for the person choosing between voices.
  String get description;

  /// Extension of the files [synthesize] writes, without the dot.
  String get fileExtension;

  Future<void> synthesize(String hindi, String outputPath);
}
