import 'package:flutter/material.dart';

import '../language.dart';
import 'paragraph_tile.dart';

/// A paragraph when reading without a voice. It is translated as it comes into
/// view; a tap shows the original under it.
class ReadingTile extends StatefulWidget {
  final String original;
  final Language from, to;

  /// The translation, or null if this tile had gone before its turn.
  final Future<String?> Function(bool Function() wanted) translate;

  /// Told when a translation fails.
  final ValueChanged<Object> onError;
  const ReadingTile({
    super.key,
    required this.original,
    required this.from,
    required this.to,
    required this.translate,
    required this.onError,
  });

  @override
  State<ReadingTile> createState() => _ReadingTileState();
}

class _ReadingTileState extends State<ReadingTile> {
  String? _translation;
  bool _failed = false;
  bool _showOriginal = false;

  bool get _translating => widget.from.code != widget.to.code;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!_translating) return;
    try {
      final translation = await widget.translate(() => mounted);
      if (mounted) setState(() => _translation = translation);
    } catch (e) {
      if (!mounted) return;
      setState(() => _failed = true);
      widget.onError(e);
    }
  }

  void _tap() {
    if (_failed) {
      setState(() => _failed = false);
      _load();
    } else if (_translation != null) {
      setState(() => _showOriginal = !_showOriginal);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final plain = theme.textTheme.bodyLarge?.copyWith(height: 1.6);
    final translation = _translation;
    return InkWell(
      onTap: _translating ? _tap : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (translation != null)
              BookText(translation, widget.to, style: plain)
            else
              // The original stands in until the translation is there.
              BookText(
                widget.original,
                widget.from,
                style: _translating ? plain?.copyWith(color: muted) : plain,
              ),
            if (_showOriginal) ...[
              const SizedBox(height: 8),
              BookText(
                widget.original,
                widget.from,
                style: theme.textTheme.bodyMedium?.copyWith(
                  height: 1.5,
                  color: muted,
                ),
              ),
            ],
            if (_failed)
              Text(
                'Couldn’t translate. Tap to try again.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
