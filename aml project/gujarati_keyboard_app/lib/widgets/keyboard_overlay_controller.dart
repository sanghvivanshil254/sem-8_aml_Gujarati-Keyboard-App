// Gujarati Keyboard App - Overlay-based Keyboard Controller
// ===========================================================
// Manages the keyboard as an OverlayEntry that appears above the native
// keyboard area when a TextField is focused. Inspired by flutter_keyboard_actions.

import 'dart:async';
import 'package:flutter/material.dart';
import 'gujarati_keyboard.dart';

/// Configuration for the keyboard overlay
class KeyboardOverlayConfig {
  /// The focus node for the input field
  final FocusNode focusNode;

  /// Background color of the keyboard bar
  final Color keyboardBarColor;

  /// Whether to show the keyboard for this platform
  final bool enabled;

  /// Custom height for the keyboard (if null, uses default)
  final double? keyboardHeight;

  const KeyboardOverlayConfig({
    required this.focusNode,
    this.keyboardBarColor = const Color(0xFF1C1C1E),
    this.enabled = true,
    this.keyboardHeight,
  });
}

/// Widget that manages keyboard overlay for its child inputs
class KeyboardOverlay extends StatefulWidget {
  final Widget child;
  final KeyboardOverlayConfig config;

  const KeyboardOverlay({super.key, required this.child, required this.config});

  @override
  State<KeyboardOverlay> createState() => KeyboardOverlayState();
}

class KeyboardOverlayState extends State<KeyboardOverlay>
    with WidgetsBindingObserver {
  static const double _defaultKeyboardHeightRatio = 0.40;

  OverlayEntry? _overlayEntry;
  bool _isShowing = false;
  final GlobalKey _parentKey = GlobalKey();

  /// Subscribes to focus changes and window metric updates.
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.config.focusNode.addListener(_onFocusChanged);
  }

  /// Unsubscribes listeners and removes overlay safely.
  @override
  void dispose() {
    widget.config.focusNode.removeListener(_onFocusChanged);
    _removeOverlay(fromDispose: true);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Rebuilds overlay when system insets/metrics change.
  @override
  void didChangeMetrics() {
    // Update overlay position when keyboard appears/disappears
    if (_isShowing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _overlayEntry?.markNeedsBuild();
      });
    }
  }

  /// Toggles overlay visibility based on current focus state.
  void _onFocusChanged() {
    final hasFocus = widget.config.focusNode.hasFocus;
    if (hasFocus && !_isShowing) {
      _insertOverlay();
    } else if (!hasFocus && _isShowing) {
      _removeOverlay();
    }
  }

  /// Creates and inserts the keyboard overlay entry.
  void _insertOverlay() {
    if (!widget.config.enabled || !mounted) return;

    final overlay = Overlay.of(context);
    _isShowing = true;

    _overlayEntry = OverlayEntry(
      builder: (context) {
        final mediaQuery = MediaQuery.of(context);
        final keyboardHeight = mediaQuery.viewInsets.bottom;
        final isLandscape =
            mediaQuery.orientation == Orientation.landscape;
        final safeBottom = mediaQuery.viewPadding.bottom;
        final gestureBottom = mediaQuery.systemGestureInsets.bottom;
        final navInset = safeBottom > gestureBottom
            ? safeBottom
            : gestureBottom;
        final baseBottomGap = isLandscape ? 8.0 : 14.0;
        final extraBottomGap = navInset > baseBottomGap
            ? navInset
            : baseBottomGap;
        final overlayHeight =
            widget.config.keyboardHeight ??
            (mediaQuery.size.height * _defaultKeyboardHeightRatio);
        final minOverlayHeight = isLandscape ? 150.0 : 220.0;
        final effectiveOverlayHeight =
            (overlayHeight - extraBottomGap).clamp(minOverlayHeight, overlayHeight)
                .toDouble();

        // Only the keyboard overlay at the bottom – no full-screen
        // dismiss barrier so the text editor remains interactive.
        return Positioned(
          left: 0,
          right: 0,
          bottom: keyboardHeight + extraBottomGap,
          child: Material(
            color: widget.config.keyboardBarColor,
            elevation: 20,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              height: effectiveOverlayHeight,
              child: const GujaratiKeyboard(),
            ),
          ),
        );
      },
    );

    overlay.insert(_overlayEntry!);
  }

  /// Removes keyboard overlay entry with optional dispose mode.
  void _removeOverlay({bool fromDispose = false}) async {
    if (!_isShowing) return;

    _isShowing = false;

    if (!fromDispose) {
      // Animate out
      await Future.delayed(const Duration(milliseconds: 100));
    }

    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  /// Builds the wrapped child area that hosts focusable input.
  @override
  Widget build(BuildContext context) {
    return Container(key: _parentKey, child: widget.child);
  }
}

/// Mixin for custom keyboard panels to communicate with input
mixin KeyboardCustomPanelMixin<T> {
  /// Notifier to sync keyboard output with input field
  ValueNotifier<T> get notifier;

  /// Update the notifier value
  void updateValue(T value) {
    notifier.value = value;
  }
}

/// Custom input widget that displays keyboard overlay when focused
class GujaratiCustomInput extends StatefulWidget {
  final FocusNode focusNode;
  final TextEditingController controller;
  final String? hintText;
  final TextStyle? style;
  final TextStyle? hintStyle;
  final int? maxLines;
  final bool expands;

  const GujaratiCustomInput({
    super.key,
    required this.focusNode,
    required this.controller,
    this.hintText,
    this.style,
    this.hintStyle,
    this.maxLines,
    this.expands = false,
  });

  @override
  State<GujaratiCustomInput> createState() => _GujaratiCustomInputState();
}

class _GujaratiCustomInputState extends State<GujaratiCustomInput> {
  /// Builds a text input that requests focus and disables native keyboard.
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        if (!widget.focusNode.hasFocus) {
          widget.focusNode.requestFocus();
        }
      },
      child: TextField(
        controller: widget.controller,
        focusNode: widget.focusNode,
        readOnly: false,
        showCursor: true,
        keyboardType: TextInputType.none, // Prevent native keyboard
        cursorColor: const Color(0xFF0A84FF),
        maxLines: widget.maxLines,
        expands: widget.expands,
        textAlignVertical: TextAlignVertical.top,
        style:
            widget.style ??
            const TextStyle(color: Colors.white, fontSize: 18, height: 1.6),
        decoration: InputDecoration(
          hintText: widget.hintText ?? 'અહીં ટાઈપ કરો...',
          hintStyle:
              widget.hintStyle ??
              TextStyle(
                color: Colors.white.withValues(alpha: 0.3),
                fontSize: 18,
              ),
          border: InputBorder.none,
          contentPadding: EdgeInsets.zero,
        ),
      ),
    );
  }
}
