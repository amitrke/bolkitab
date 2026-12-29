import 'package:flutter/material.dart';

import '../engines/engine.dart';

/// Where the user types their own API key.
class KeyDialog extends StatefulWidget {
  final KeyedTranslator translator;
  const KeyDialog({super.key, required this.translator});

  @override
  State<KeyDialog> createState() => _KeyDialogState();
}

class _KeyDialogState extends State<KeyDialog> {
  late final _key = TextEditingController(text: widget.translator.apiKey);
  late final _model = TextEditingController(text: widget.translator.model);

  @override
  void dispose() {
    _key.dispose();
    _model.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await widget.translator.save(apiKey: _key.text, model: _model.text);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.translator.label),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(widget.translator.keyNote),
        const SizedBox(height: 16),
        TextField(
          controller: _key,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          decoration: const InputDecoration(labelText: 'API key'),
        ),
        TextField(
          controller: _model,
          autocorrect: false,
          enableSuggestions: false,
          decoration: const InputDecoration(labelText: 'Model'),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _save, child: const Text('Save')),
    ],
  );
}
