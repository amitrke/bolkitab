import 'package:flutter/material.dart';

import '../language.dart';

/// Text in one of the book's languages, running the right way.
class BookText extends StatelessWidget {
  final String text;
  final Language language;
  final TextStyle? style;
  const BookText(this.text, this.language, {super.key, this.style});

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: style,
    textDirection: language.rightToLeft ? TextDirection.rtl : TextDirection.ltr,
  );
}

/// A paragraph of the book. The one being read is a card with the
/// translation as the main text and the original under it.
class ParagraphTile extends StatelessWidget {
  final String original;

  /// The translation being heard; null until it is ready, or when the book
  /// needs none.
  final String? translation;
  final Language from, to;
  final bool current;
  final VoidCallback onTap;
  const ParagraphTile({
    super.key,
    required this.original,
    required this.translation,
    required this.from,
    required this.to,
    required this.current,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final plain = theme.textTheme.bodyLarge?.copyWith(height: 1.55);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      height: 1.5,
      color: colors.onPrimaryContainer.withValues(alpha: 0.8),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: Material(
        color: current ? colors.primaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: !current
                ? BookText(original, from, style: plain)
                : translation == null
                ? BookText(
                    original,
                    from,
                    style: plain?.copyWith(color: colors.onPrimaryContainer),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      BookText(
                        translation!,
                        to,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontSize: 19,
                          fontWeight: FontWeight.w400,
                          height: 1.6,
                          color: colors.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(height: 10),
                      BookText(original, from, style: muted),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
