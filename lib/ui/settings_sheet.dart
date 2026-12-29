import 'package:flutter/material.dart';

import '../engines/engine.dart';
import '../language.dart';
import 'language_picker.dart';

final speeds = {
  0.75: '0.75×',
  1.0: '1×',
  1.25: '1.25×',
  1.5: '1.5×',
  2.0: '2×',
};

final textSizes = {0.9: 'Small', 1.0: 'Normal', 1.25: 'Large', 1.5: 'Larger'};

/// A language picked in the sheet: the book's, or the one wanted.
class LanguageChoice {
  final Language language;
  final bool ofBook;
  const LanguageChoice(this.language, {required this.ofBook});
}

/// The languages, and how the book sounds and looks. Speed and text size apply
/// at once; a voice, translator or language chosen here closes the sheet and is
/// returned from it.
class SettingsSheet extends StatefulWidget {
  final double speed, textSize;
  final ValueChanged<double> onSpeed, onTextSize;
  final List<VoiceEngine> voices;
  final List<TranslationEngine> translators;
  final VoiceEngine voice;
  final TranslationEngine translator;
  final ValueChanged<KeyedTranslator> onEditKey;

  /// The language the book is in and the one wanted.
  final Language bookLanguage, language;

  /// Reading without a voice, so there is no voice or speed to choose.
  final bool readOnly;

  /// How long the last translation took, if one was made.
  final Duration? took;
  const SettingsSheet({
    super.key,
    required this.speed,
    required this.textSize,
    required this.onSpeed,
    required this.onTextSize,
    required this.voices,
    required this.translators,
    required this.voice,
    required this.translator,
    required this.onEditKey,
    required this.bookLanguage,
    required this.language,
    this.readOnly = false,
    this.took,
  });

  @override
  State<SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<SettingsSheet> {
  late double _speed = widget.speed;
  late double _textSize = widget.textSize;

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
    child: Text(text, style: Theme.of(context).textTheme.titleSmall),
  );

  Widget _chips(
    Map<double, String> choices,
    double chosen,
    ValueChanged<double> onPick,
  ) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Wrap(
      spacing: 8,
      children: [
        for (final MapEntry(:key, :value) in choices.entries)
          ChoiceChip(
            label: Text(value),
            selected: chosen == key,
            onSelected: (_) => onPick(key),
          ),
      ],
    ),
  );

  Widget _engine(Engine engine, String description, {required bool chosen}) =>
      ListTile(
        selected: chosen,
        title: Text(engine.label),
        subtitle: Text(description),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (chosen) const Icon(Icons.check),
            if (engine is KeyedTranslator && engine.apiKey.isNotEmpty)
              IconButton(
                tooltip: 'Change key or model',
                icon: const Icon(Icons.key_outlined),
                onPressed: () {
                  Navigator.pop(context);
                  widget.onEditKey(engine);
                },
              ),
          ],
        ),
        onTap: () => Navigator.pop(context, engine),
      );

  @override
  Widget build(BuildContext context) {
    final took = widget.took;
    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Column(
                children: [
                  LanguagePicker(
                    label: widget.readOnly ? 'Read in' : 'Listen in',
                    value: widget.language,
                    onChanged: (language) => Navigator.pop(
                      context,
                      LanguageChoice(language, ofBook: false),
                    ),
                  ),
                  const SizedBox(height: 12),
                  LanguagePicker(
                    label: 'This book is in',
                    value: widget.bookLanguage,
                    onChanged: (language) => Navigator.pop(
                      context,
                      LanguageChoice(language, ofBook: true),
                    ),
                  ),
                ],
              ),
            ),
            if (!widget.readOnly) ...[
              _heading('Reading speed'),
              _chips(speeds, _speed, (speed) {
                setState(() => _speed = speed);
                widget.onSpeed(speed);
              }),
            ],
            _heading('Text size'),
            _chips(textSizes, _textSize, (size) {
              setState(() => _textSize = size);
              widget.onTextSize(size);
            }),
            if (!widget.readOnly && widget.voices.length > 1) ...[
              _heading('Voice'),
              for (final voice in widget.voices)
                _engine(
                  voice,
                  voice.description,
                  chosen: voice == widget.voice,
                ),
            ],
            if (widget.bookLanguage.code != widget.language.code &&
                widget.translators.length > 1) ...[
              _heading('Translator'),
              for (final translator in widget.translators)
                _engine(
                  translator,
                  translator.description,
                  chosen: translator == widget.translator,
                ),
              if (took != null)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    'Last paragraph took '
                    '${(took.inMilliseconds / 1000).toStringAsFixed(1)} s '
                    'to translate.',
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
