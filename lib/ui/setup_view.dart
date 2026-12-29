import 'package:flutter/material.dart';

import '../engines/engine.dart';
import '../engines/system_voice.dart';
import '../language.dart';
import 'language_picker.dart';

/// The one-time download, shown before anything else.
class SetupView extends StatelessWidget {
  final List<Engine> missing;

  /// What is happening now; null while nothing is.
  final String? status;

  /// 0 to 1, or null when the download does not report it.
  final double? progress;
  final String? error;
  final VoidCallback onDownload;

  /// Other ways off this screen, by button label.
  final Map<String, VoidCallback> alternatives;

  /// The language wanted, chosen here before anything is downloaded for it.
  final Language language;
  final ValueChanged<Language> onLanguage;
  const SetupView({
    super.key,
    required this.missing,
    required this.status,
    required this.progress,
    required this.error,
    required this.onDownload,
    this.alternatives = const {},
    required this.language,
    required this.onLanguage,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyLarge?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return SafeArea(
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                const SizedBox(height: 24),
                Icon(
                  Icons.headphones,
                  size: 56,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(height: 16),
                Text(
                  'Your books, in your language',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'BolKitab needs these once, before it can read.',
                  style: muted,
                ),
                const SizedBox(height: 24),
                if (status == null) ...[
                  LanguagePicker(
                    label: 'My language',
                    value: language,
                    onChanged: onLanguage,
                  ),
                  const SizedBox(height: 16),
                ],
                for (final engine in missing)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      child: ListTile(
                        leading: Icon(
                          engine is VoiceEngine
                              ? Icons.record_voice_over_outlined
                              : Icons.translate,
                          color: theme.colorScheme.primary,
                        ),
                        title: Text(engine.setupNote),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (status != null) ...[
                  Text(status!, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: progress,
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ] else ...[
                  if (error != null) ...[
                    Text(
                      error!,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                    const SizedBox(height: 12),
                  ],
                  FilledButton(
                    onPressed: onDownload,
                    // The app cannot fetch a phone's voice, only look again.
                    child: Text(
                      missing.every((engine) => engine is SystemVoice)
                          ? 'Check again'
                          : error == null
                          ? 'Download'
                          : 'Try again',
                    ),
                  ),
                  for (final MapEntry(:key, :value) in alternatives.entries)
                    TextButton(onPressed: value, child: Text(key)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
