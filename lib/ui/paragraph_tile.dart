import 'package:flutter/material.dart';

/// A paragraph of the book. The one being read is a card with the Hindi as the
/// main text and the English under it.
class ParagraphTile extends StatelessWidget {
  final String english;

  /// The translation being heard; null until it is ready.
  final String? hindi;
  final bool current;
  final VoidCallback onTap;
  const ParagraphTile({
    super.key,
    required this.english,
    required this.hindi,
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
                ? Text(english, style: plain)
                : hindi == null
                ? Text(
                    english,
                    style: plain?.copyWith(color: colors.onPrimaryContainer),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        hindi!,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontSize: 19,
                          fontWeight: FontWeight.w400,
                          height: 1.6,
                          color: colors.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(english, style: muted),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
