import 'package:flutter/material.dart';

import '../reading/reading_controller.dart';

/// Progress through the chapter and the playback buttons.
class PlayerBar extends StatelessWidget {
  final ReadingState state;

  /// Paragraph within the chapter, from 0.
  final int paragraph;
  final int length;
  final VoidCallback onPrevious;
  final VoidCallback onPlayPause;
  final VoidCallback onNext;
  const PlayerBar({
    super.key,
    required this.state,
    required this.paragraph,
    required this.length,
    required this.onPrevious,
    required this.onPlayPause,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final playing =
        state == ReadingState.playing || state == ReadingState.preparing;
    final failed = state == ReadingState.error;
    return Material(
      color: colors.surfaceContainerLow,
      shape: Border(top: BorderSide(color: colors.outlineVariant)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LinearProgressIndicator(
                value: (paragraph + 1) / length,
                minHeight: 4,
                borderRadius: BorderRadius.circular(2),
                backgroundColor: colors.outlineVariant,
              ),
              const SizedBox(height: 8),
              Text(
                switch (state) {
                  ReadingState.preparing => 'Translating…',
                  ReadingState.error => 'Couldn’t read this paragraph.',
                  _ => 'Paragraph ${paragraph + 1} of $length',
                },
                style: theme.textTheme.bodySmall?.copyWith(
                  color: failed ? colors.error : colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    tooltip: 'Previous paragraph',
                    iconSize: 32,
                    icon: const Icon(Icons.skip_previous_rounded),
                    onPressed: onPrevious,
                  ),
                  const SizedBox(width: 28),
                  IconButton.filled(
                    tooltip: failed
                        ? 'Try again'
                        : playing
                        ? 'Pause'
                        : 'Play',
                    iconSize: 36,
                    padding: const EdgeInsets.all(14),
                    icon: Icon(
                      failed
                          ? Icons.refresh_rounded
                          : playing
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                    ),
                    onPressed: onPlayPause,
                  ),
                  const SizedBox(width: 28),
                  IconButton(
                    tooltip: 'Next paragraph',
                    iconSize: 32,
                    icon: const Icon(Icons.skip_next_rounded),
                    onPressed: onNext,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
