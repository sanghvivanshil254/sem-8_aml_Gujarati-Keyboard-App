// Gujarati Keyboard App - Trackpad Space Bar Widget
// ==================================================
// A spacebar that activates trackpad mode when long-pressed
// and dragged, allowing smooth cursor movement similar to
// modern smartphone keyboards (like iOS/Gboard).

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/keyboard_provider.dart';

class TrackpadSpaceBar extends StatefulWidget {
  final double keyHeight;
  const TrackpadSpaceBar({super.key, this.keyHeight = 42});

  @override
  State<TrackpadSpaceBar> createState() => _TrackpadSpaceBarState();
}

class _TrackpadSpaceBarState extends State<TrackpadSpaceBar> {
  bool _isTrackpadActive = false;
  double _startX = 0;
  double _lastX = 0;
  double _accumulatedDelta = 0;
  static const double _sensitivity = 8.0; // pixels per cursor move

  void _onLongPressStart(LongPressStartDetails details) {
    setState(() {
      _isTrackpadActive = true;
      _startX = details.localPosition.dx;
      _lastX = _startX;
      _accumulatedDelta = 0;
    });
    HapticFeedback.mediumImpact();
  }

  void _onLongPressMoveUpdate(LongPressMoveUpdateDetails details) {
    if (!_isTrackpadActive) return;

    final currentX = details.localPosition.dx;
    _accumulatedDelta += currentX - _lastX;
    _lastX = currentX;

    // Move cursor when accumulated delta exceeds sensitivity threshold
    if (_accumulatedDelta.abs() >= _sensitivity) {
      final moves = (_accumulatedDelta / _sensitivity).truncate();
      if (moves != 0) {
        final provider = context.read<KeyboardProvider>();
        provider.moveCursorByDelta(moves);
        _accumulatedDelta -= moves * _sensitivity;
        HapticFeedback.selectionClick();
      }
    }
  }

  void _onLongPressEnd(LongPressEndDetails details) {
    setState(() {
      _isTrackpadActive = false;
      _accumulatedDelta = 0;
    });
  }

  void _onTap() {
    final provider = context.read<KeyboardProvider>();
    provider.insertSpace();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _onTap,
      onLongPressStart: _onLongPressStart,
      onLongPressMoveUpdate: _onLongPressMoveUpdate,
      onLongPressEnd: _onLongPressEnd,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        height: widget.keyHeight,
        decoration: BoxDecoration(
          color: _isTrackpadActive
              ? const Color(0xFF0A84FF)
              : const Color(0xFF636366),
          borderRadius: BorderRadius.circular(6),
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (_isTrackpadActive) ...[
              const Icon(Icons.open_with, color: Colors.white, size: 18),
              const SizedBox(width: 6),
              const Text(
                'ટ્રેકપેડ',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ] else ...[
              const Text(
                'સ્પેસ',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  letterSpacing: 2,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
