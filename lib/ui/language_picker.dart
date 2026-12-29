import 'package:flutter/material.dart';

import '../language.dart';

/// A labelled drop-down of the languages.
class LanguagePicker extends StatelessWidget {
  final String label;
  final Language value;
  final ValueChanged<Language> onChanged;
  const LanguagePicker({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => InputDecorator(
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
    ),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: value.code,
        isExpanded: true,
        items: [
          for (final language in languages)
            DropdownMenuItem(value: language.code, child: Text(language.name)),
        ],
        onChanged: (code) => onChanged(languageByCode(code)!),
      ),
    ),
  );
}
