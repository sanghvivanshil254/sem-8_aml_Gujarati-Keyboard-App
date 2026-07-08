// Local Virtual Keyboard implementation
// =======================================
// Replaces the external `virtual_keyboard_custom_layout` package
// with a minimal, self-contained widget that does the same thing:
// takes a List<List> key matrix, converts special strings to action
// keys, and renders rows via a builder callback.

import 'package:flutter/material.dart';

// ── Key types & actions ────────────────────────────────────

/// Type for a virtual keyboard key.
enum VirtualKeyboardKeyType { action, string }

/// Actions that can be performed by a virtual keyboard key.
enum VirtualKeyboardKeyAction { backspace, returnKey, shift, space }

/// A single virtual keyboard key, either a character or an action.
class VirtualKeyboardKey {
  String? text;
  String? capsText;
  final VirtualKeyboardKeyType keyType;
  final VirtualKeyboardKeyAction? action;

  VirtualKeyboardKey({
    this.text,
    this.capsText,
    required this.keyType,
    this.action,
  }) {
    if (text == null && action != null) {
      text = action == VirtualKeyboardKeyAction.space
          ? ' '
          : (action == VirtualKeyboardKeyAction.returnKey ? '\n' : '');
    }
    capsText ??= text?.toUpperCase();
  }
}

// ── Key matrix parser ──────────────────────────────────────

/// Converts a raw `List<List>` matrix (strings like `'BACKSPACE'`,
/// `'RETURN'`, `'SPACE'`, `'SHIFT'`, or any character string) into
/// a `List<List<VirtualKeyboardKey>>`.
List<List<VirtualKeyboardKey>> parseKeyMatrix(List<List> raw) {
  return raw.map((row) {
    return row.map<VirtualKeyboardKey>((item) {
      if (item is VirtualKeyboardKeyAction) {
        return VirtualKeyboardKey(
          keyType: VirtualKeyboardKeyType.action,
          action: item,
        );
      }
      final s = item.toString();
      switch (s) {
        case 'BACKSPACE':
          return VirtualKeyboardKey(
            keyType: VirtualKeyboardKeyType.action,
            action: VirtualKeyboardKeyAction.backspace,
          );
        case 'RETURN':
          return VirtualKeyboardKey(
            keyType: VirtualKeyboardKeyType.action,
            action: VirtualKeyboardKeyAction.returnKey,
          );
        case 'SPACE':
          return VirtualKeyboardKey(
            keyType: VirtualKeyboardKeyType.action,
            action: VirtualKeyboardKeyAction.space,
          );
        case 'SHIFT':
          return VirtualKeyboardKey(
            keyType: VirtualKeyboardKeyType.action,
            action: VirtualKeyboardKeyAction.shift,
          );
        default:
          return VirtualKeyboardKey(
            text: s,
            capsText: s.toUpperCase(),
            keyType: VirtualKeyboardKeyType.string,
          );
      }
    }).toList();
  }).toList();
}

// ── Widget ─────────────────────────────────────────────────

/// A simple virtual keyboard widget that takes a raw key matrix and
/// a builder, then renders rows of keys inside a fixed-height box.
///
/// Caches the parsed key matrix to avoid re-parsing on every rebuild
/// when the raw keys haven't changed.
class VirtualKeyboard extends StatefulWidget {
  /// Raw key matrix — each inner list is a row of strings/action names.
  final List<List> keys;

  /// Total keyboard height.
  final double height;

  /// Builder called for every [VirtualKeyboardKey].
  final Widget Function(BuildContext context, VirtualKeyboardKey key) builder;

  /// Background / border color between rows.
  final Color borderColor;

  const VirtualKeyboard({
    super.key,
    required this.keys,
    required this.height,
    required this.builder,
    this.borderColor = Colors.transparent,
  });

  @override
  State<VirtualKeyboard> createState() => _VirtualKeyboardState();
}

class _VirtualKeyboardState extends State<VirtualKeyboard> {
  List<List<VirtualKeyboardKey>>? _cachedParsed;
  List<List>? _lastKeys;

  List<List<VirtualKeyboardKey>> _getParsedRows() {
    // Only re-parse if keys actually changed
    if (_lastKeys != widget.keys || _cachedParsed == null) {
      _cachedParsed = parseKeyMatrix(widget.keys);
      _lastKeys = widget.keys;
    }
    return _cachedParsed!;
  }

  @override
  Widget build(BuildContext context) {
    final parsedRows = _getParsedRows();
    return Container(
      height: widget.height,
      width: MediaQuery.of(context).size.width,
      color: widget.borderColor,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: parsedRows.map((row) {
          return Expanded(
            child: Material(
              color: Colors.transparent,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: row.map((k) => widget.builder(context, k)).toList(),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
