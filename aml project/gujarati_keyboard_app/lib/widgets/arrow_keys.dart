// Gujarati Keyboard App - Arrow Keys Widget
// ==========================================
// Four fixed navigation arrow keys (Up, Down, Left, Right)
// for precise cursor control.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../keyboard/keyboard_metrics.dart';
import '../providers/keyboard_provider.dart';

class ArrowKeys extends StatelessWidget {
  final bool compact;

  const ArrowKeys({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<KeyboardProvider>();
    final rowHeight = compact
        ? KeyboardMetrics.arrowRowHeightCompact
        : KeyboardMetrics.arrowRowHeightPortrait;

    return Container(
      height: rowHeight,
      // Match the main keyboard background color
      color: const Color(0xFF1B1B1D),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildKey(
            provider.moveCursorLeft,
            Icons.keyboard_arrow_left,
            'Move Left',
          ),
          _buildKey(provider.moveCursorUp, Icons.keyboard_arrow_up, 'Move Up'),
          _buildKey(
            provider.moveCursorDown,
            Icons.keyboard_arrow_down,
            'Move Down',
          ),
          _buildKey(
            provider.moveCursorRight,
            Icons.keyboard_arrow_right,
            'Move Right',
          ),
        ],
      ),
    );
  }

  Widget _buildKey(VoidCallback onTap, IconData icon, String tooltip) {
    return Expanded(
      child: Padding(
        // Match exact padding from gujarati_keyboard.dart
        padding: EdgeInsets.symmetric(
          horizontal: compact
              ? KeyboardMetrics.keyPadHorizontalCompact
              : KeyboardMetrics.keyPadHorizontalPortrait,
          vertical: compact
              ? KeyboardMetrics.keyPadVerticalCompact
              : KeyboardMetrics.keyPadVerticalPortrait,
        ),
        child: _ArrowKey(
          icon: icon,
          onTap: onTap,
          tooltip: tooltip,
          compact: compact,
        ),
      ),
    );
  }
}

class _ArrowKey extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;
  final bool compact;

  const _ArrowKey({
    required this.icon,
    required this.onTap,
    required this.tooltip,
    required this.compact,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: const Color(0xFF3A3A3C),
        borderRadius: BorderRadius.circular(compact ? 5 : 6),
        child: InkWell(
          borderRadius: BorderRadius.circular(compact ? 5 : 6),
          onTap: onTap,
          child: Center(
            child: Icon(icon, color: Colors.white, size: compact ? 20 : 24),
          ),
        ),
      ),
    );
  }
}
