// Gujarati Keyboard App - Suggestion Bar Widget
// ===============================================
// Displays predicted next-word suggestions above the keyboard.
// Count is controlled by numSuggestions (3–6) in KeyboardProvider.
// Width of each chip adapts to available space using LayoutBuilder.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../keyboard/keyboard_metrics.dart';
import '../models/prediction_suggestion.dart';
import '../providers/keyboard_provider.dart';

class SuggestionBar extends StatelessWidget {
  final bool compact;

  const SuggestionBar({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    // Use Selector to rebuild ONLY when suggestion-related state changes
    // (not on every keystroke or keyboard state change)
    return Selector<
      KeyboardProvider,
      ({List<PredictionSuggestion> suggestions, bool isLoading, int count})
    >(
      selector: (_, p) => (
        suggestions: p.suggestions,
        isLoading: p.isLoadingSuggestions,
        count: p.numSuggestions,
      ),
      builder: (context, data, _) {
        final provider = context.read<KeyboardProvider>();
        final barHeight = compact
            ? KeyboardMetrics.suggestionBarHeightCompact
            : KeyboardMetrics.suggestionBarHeight;
        final iconPadding = compact ? 6.0 : 8.0;
        final iconSize = compact ? 12.0 : 14.0;
        return Container(
          height: barHeight,
          decoration: const BoxDecoration(
            color: Color(0xFF2C2C2E),
            border: Border(
              bottom: BorderSide(color: Color(0xFF3A3A3C), width: 0.5),
            ),
          ),
          child: Row(
            children: [
              // Offline mode indicator
              Padding(
                padding: EdgeInsets.symmetric(horizontal: iconPadding),
                child: Tooltip(
                  message: 'ઑફલાઈન ભવિષ્યવાણી',
                  child: Icon(
                    Icons.offline_bolt_rounded,
                    size: iconSize,
                    color: Color(0xFF30D158),
                  ),
                ),
              ),
              // Suggestion chips – fills remaining width evenly
              Expanded(
                child: data.isLoading && data.suggestions.isEmpty
                    ? const Center(
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFF8E8E93),
                          ),
                        ),
                      )
                    : LayoutBuilder(
                        builder: (ctx, constraints) {
                          return _SuggestionChips(
                            suggestions: data.suggestions,
                            provider: provider,
                            maxCount: data.count,
                            availableWidth: constraints.maxWidth,
                            compact: compact,
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SuggestionChips extends StatelessWidget {
  final List<PredictionSuggestion> suggestions;
  final KeyboardProvider provider;
  final int maxCount;
  final double availableWidth;
  final bool compact;

  const _SuggestionChips({
    required this.suggestions,
    required this.provider,
    required this.maxCount,
    required this.availableWidth,
    required this.compact,
  });

  @override
  Widget build(BuildContext context) {
    if (suggestions.isEmpty) {
      return Center(
        child: Text(
          'ગુજરાતી ટાઈપ કરો...',
          style: TextStyle(
            color: Color(0xFF8E8E93),
            fontSize: compact ? 11 : 14,
          ),
        ),
      );
    }

    // How many chips actually fit (viewport-aware)
    // Min chip width: 60px; if viewport too narrow, reduce count
    final chipWidth = (availableWidth / maxCount).clamp(60.0, 120.0);
    final fitsCount = (availableWidth / chipWidth).floor().clamp(1, maxCount);
    final displayCount = suggestions.length.clamp(0, fitsCount);

    return Row(
      children: List.generate(displayCount, (i) {
        final s = suggestions[i];
        final isLast = i == displayCount - 1;
        return Expanded(
          child: Container(
            decoration: BoxDecoration(
              border: isLast
                  ? null
                  : const Border(
                      right: BorderSide(color: Color(0xFF48484A), width: 0.5),
                    ),
            ),
            child: InkWell(
              onTap: () => provider.acceptSuggestion(s),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    s.word,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: compact ? 12 : 16,
                      fontWeight: FontWeight.w400,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}
