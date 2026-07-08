import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../keyboard/keyboard_metrics.dart';
import '../keyboard/virtual_keyboard.dart';

import '../keyboard/gujarati_layout.dart';
import '../providers/keyboard_provider.dart';
import 'arrow_keys.dart';
import 'clipboard_panel.dart';
import 'emoji_gif_panel.dart';
import 'keyboard_settings_dialog.dart';
import 'suggestion_bar.dart';
import 'trackpad_spacebar.dart';

const double _kToolbarH = KeyboardMetrics.toolbarHeight;
const double _kToolbarHCompact = KeyboardMetrics.toolbarHeightCompact;
const double _kLandscapeAccessoryH = KeyboardMetrics.landscapeAccessoryHeight;
const double _kKeyboardAreaRatio = KeyboardMetrics.keyboardAreaRatio;

// ── Theme palette ──────────────────────────────────────────
const Color _kBgColor = Color(0xFF1B1B1D);
const Color _kCharKeyBg = Color(0xFF4A4A4E);
const Color _kFuncKeyBg = Color(0xFF2C2C2E);
const Color _kActiveNavBg = Color(0xFF636366);
const Color _kReturnBg = Color(0xFF0A84FF);
const Color _kSpaceBg = Color(0xFF636366);

const String _kSettingsKey = '⚙';
const String _kPunctKey = '!?';
const String _kEmojiKey = '😊';
const String _kSymbolsKey = '123';
const String _kGujaratiKey = 'અ';
const String _kSymRoute1 = '{&=';
const String _kSymRoute2 = '€¥\$';
const String _kSymRoute3 = '૧૨૩';
const String _kClipboardKey = '📋';
const String _kHideKeyboardKey = '⌨↓';

class GujaratiKeyboard extends StatelessWidget {
  const GujaratiKeyboard({super.key});

  /// Builds the unified in-app Gujarati keyboard shell.
  ///
  /// This widget computes a bounded keyboard area and derives per-key
  /// height from the active row count to avoid vertical overflow.
  @override
  Widget build(BuildContext context) {
    return Consumer<KeyboardProvider>(
      builder: (context, provider, _) {
        final showSymbols = provider.showNumbers;
        final activeConsonant = provider.activeConsonant;

        return LayoutBuilder(
          builder: (ctx, constraints) {
            final mediaQuery = MediaQuery.of(ctx);
            final screenHeight = mediaQuery.size.height;
            final compactLandscape =
                mediaQuery.orientation == Orientation.landscape;
            final maxAvailableH = constraints.maxHeight.isFinite
                ? constraints.maxHeight
                : screenHeight;
            final totalH = provider.imeMode
                ? maxAvailableH // Fill the actual allocated window; parent controls sizing.
                : (constraints.maxHeight.isFinite
                      ? constraints.maxHeight
                      : screenHeight * _kKeyboardAreaRatio);

            final inPanel =
                provider.showClipboardPanel || provider.showEmojiPanel;

            final rows = _buildKeyboardRows(
              provider: provider,
              showSymbols: showSymbols,
              activeConsonant: activeConsonant,
              compactLandscape: compactLandscape,
            );

            return SizedBox(
              height: totalH,
              child: Container(
                color: _kBgColor,
                child: SafeArea(
                  top: false,
                  bottom: false,
                  child: Column(
                    children: [
                      if (compactLandscape && !inPanel)
                        _buildCompactLandscapeHeader(context, provider),
                      if (provider.showSuggestionBar &&
                          !inPanel &&
                          !compactLandscape)
                        const SuggestionBar(),
                      if (!inPanel && !compactLandscape)
                        _buildToolbar(
                          context,
                          provider,
                          compactLandscape: compactLandscape,
                        ),
                      // ── Main content area: always Expanded ──
                      Expanded(
                        child: _buildMainContent(
                          context,
                          provider,
                          rows,
                          showSymbols,
                          compactLandscape,
                        ),
                      ),
                      if (provider.showArrowKeys && !inPanel)
                        ArrowKeys(compact: compactLandscape),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildCompactLandscapeHeader(
    BuildContext context,
    KeyboardProvider provider,
  ) {
    final showSuggestions = provider.showSuggestionBar;
    final showToolbar = provider.showActionToolbar;
    // Arrow keys moved to bottom row
    // final showArrows = provider.showArrowKeys;

    if (!showSuggestions && !showToolbar) {
      return const SizedBox(height: 4);
    }

    return Container(
      height: _kLandscapeAccessoryH,
      padding: const EdgeInsets.fromLTRB(4, 2, 4, 2),
      color: _kBgColor,
      child: Row(
        children: [
          if (showSuggestions)
            const Expanded(child: SuggestionBar(compact: true)),
          if (showSuggestions && showToolbar) const SizedBox(width: 4),
          if (showToolbar)
            _buildToolbar(
              context,
              provider,
              compactLandscape: true,
              inline: true,
            ),
        ],
      ),
    );
  }

  /// Builds the main keyboard / emoji / clipboard area.
  /// Always lives inside an Expanded so it fills exactly the remaining space.
  Widget _buildMainContent(
    BuildContext context,
    KeyboardProvider provider,
    List<List> rows,
    bool showSymbols,
    bool compactLandscape,
  ) {
    if (provider.showEmojiPanel) {
      return LayoutBuilder(
        builder: (ctx, c) =>
            EmojiGifPanel(provider: provider, height: c.maxHeight),
      );
    }

    if (provider.showClipboardPanel) {
      return LayoutBuilder(
        builder: (ctx, c) =>
            ClipboardPanel(provider: provider, height: c.maxHeight),
      );
    }

    // Normal keyboard: use LayoutBuilder to get exact available height
    return LayoutBuilder(
      builder: (ctx, c) {
        final availH = c.maxHeight;
        final rowsCount = rows.length;
        final rowOuterPad =
            rowsCount *
            (compactLandscape
                ? KeyboardMetrics.rowOuterPadCompact
                : KeyboardMetrics.rowOuterPadPortrait);
        final rowInnerGap =
            (rowsCount - 1) *
            (compactLandscape
                ? KeyboardMetrics.rowInnerGapCompact
                : KeyboardMetrics.rowInnerGapPortrait);
        final rawKeyH = rowsCount > 0
            ? (availH - rowOuterPad - rowInnerGap) / rowsCount
            : 0.0;
        final positiveKeyH = rawKeyH < 0 ? 0.0 : rawKeyH;
        final keyH = positiveKeyH;

        return VirtualKeyboard(
          keys: rows,
          height: availH,
          borderColor: _kBgColor,
          builder: (innerCtx, key) => _buildVKKey(
            context,
            key,
            provider,
            keyH,
            showSymbols,
            compactLandscape,
          ),
        );
      },
    );
  }

  // ── Persistent toolbar (emoji / clipboard / settings) ────
  Widget _buildToolbar(
    BuildContext context,
    KeyboardProvider provider, {
    required bool compactLandscape,
    bool inline = false,
  }) {
    return Container(
      height: compactLandscape ? _kToolbarHCompact : _kToolbarH,
      color: _kBgColor,
      padding: EdgeInsets.symmetric(horizontal: compactLandscape ? 4 : 6),
      child: Row(
        mainAxisSize: inline ? MainAxisSize.min : MainAxisSize.max,
        children: [
          _toolbarIcon(
            icon: Icons.emoji_emotions_outlined,
            active: provider.showEmojiPanel,
            onTap: () => provider.toggleEmojiPanel(),
            compactLandscape: compactLandscape,
          ),
          const SizedBox(width: 4),
          _toolbarIcon(
            icon: Icons.content_paste_rounded,
            active: provider.showClipboardPanel,
            onTap: () => provider.toggleClipboardPanel(),
            compactLandscape: compactLandscape,
          ),
          const SizedBox(width: 4),
          _toolbarIcon(
            icon: Icons.settings_outlined,
            active: false,
            onTap: () => showKeyboardSettings(context),
            compactLandscape: compactLandscape,
          ),
          if (!inline) const Spacer(),
        ],
      ),
    );
  }

  Widget _toolbarIcon({
    required IconData icon,
    required bool active,
    required VoidCallback onTap,
    required bool compactLandscape,
  }) {
    return Material(
      color: active ? _kActiveNavBg : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: compactLandscape ? 34 : 40,
          height: compactLandscape ? 26 : 32,
          alignment: Alignment.center,
          child: Icon(
            icon,
            color: Colors.white,
            size: compactLandscape ? 18 : 22,
          ),
        ),
      ),
    );
  }

  /// Returns the full key matrix consumed by VirtualKeyboard.
  ///
  /// In normal mode it returns Gujarati rows + bottom action row.
  /// In symbols mode it returns symbol rows + bottom action row.
  /// In clipboard mode it returns clipboard action rows.
  List<List> _buildKeyboardRows({
    required KeyboardProvider provider,
    required bool showSymbols,
    required String? activeConsonant,
    required bool compactLandscape,
  }) {
    // ── Clipboard panel is rendered separately (ClipboardPanel widget) ──
    // When clipboard is active, the VirtualKeyboard is hidden,
    // so we never reach this method. Guard just in case.
    if (provider.showClipboardPanel) {
      return [
        [_kGujaratiKey, _kSymbolsKey, 'SPACE', 'BACKSPACE', 'RETURN'],
      ];
    }

    // ── Symbols pages ────────────────────────────────────────
    if (showSymbols) {
      final symbolRows = switch (provider.symbolPage) {
        1 => GujaratiLayout.symbolPage2,
        2 => GujaratiLayout.symbolPage3,
        _ => GujaratiLayout.symbolPage1,
      };

      if (compactLandscape) {
        // Merge symbol rows to optimize vertical space in landscape
        // Row 1+2 (20 keys), Row 3+4 (20 keys), Action Row
        return [
          [...symbolRows[0], ...symbolRows[1]],
          [...symbolRows[2], ...symbolRows[3]],
          [
            _kHideKeyboardKey,
            _kGujaratiKey,
            _kSymRoute1,
            _kSymRoute2,
            _kSymRoute3,
            'SPACE',
            'RETURN',
          ],
        ];
      }

      return [
        symbolRows[0],
        symbolRows[1],
        symbolRows[2],
        symbolRows[3],
        [
          _kHideKeyboardKey,
          _kGujaratiKey,
          _kSymRoute1,
          _kSymRoute2,
          _kSymRoute3,
          'SPACE',
          'RETURN',
        ],
      ];
    }

    // ── Gujarati main / extended ─────────────────────────────
    final firstRow = activeConsonant != null
        ? GujaratiLayout.consonantMatraCombinations(activeConsonant)
        : GujaratiLayout.mainRow1;

    if (compactLandscape) {
      // Merge main rows to optimize vertical space in landscape
      // Row 1 (Matra/Vowel - strict "no touch"), Row 2+3, Row 4+5(+Backspace), Action Row
      final mergedRow2 = [
        ...GujaratiLayout.mainRow2,
        ...GujaratiLayout.mainRow3,
      ];
      final mergedRow3 = [
        ...GujaratiLayout.mainRow4,
        ...GujaratiLayout.mainRow5,
        'BACKSPACE',
      ];

      return [
        firstRow,
        mergedRow2,
        mergedRow3,
        [
          _kHideKeyboardKey,
          _kSymbolsKey,
          _kPunctKey,
          ',',
          'SPACE',
          '.',
          'RETURN',
        ],
      ];
    }

    final rows = <List>[
      firstRow,
      GujaratiLayout.mainRow2,
      GujaratiLayout.mainRow3,
      GujaratiLayout.mainRow4,
      [...GujaratiLayout.mainRow5, 'BACKSPACE'],
      [
        _kHideKeyboardKey,
        _kSymbolsKey,
        _kPunctKey,
        ',',
        'SPACE',
        '.',
        'RETURN',
      ],
    ];

    return rows;
  }

  /// Builds a single key cell widget for package key objects.
  Widget _buildVKKey(
    BuildContext context,
    VirtualKeyboardKey key,
    KeyboardProvider provider,
    double keyH,
    bool isSymbolMode,
    bool compactLandscape,
  ) {
    final bgColor = _backgroundForKey(key, provider);

    if (key.keyType == VirtualKeyboardKeyType.action) {
      // Space bar: use TrackpadSpaceBar for hold-and-drag cursor navigation
      if (key.action == VirtualKeyboardKeyAction.space) {
        return Expanded(
          flex: 3,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: compactLandscape ? 1.5 : 2.5,
              vertical: compactLandscape ? 1 : 2,
            ),
            child: TrackpadSpaceBar(keyHeight: keyH),
          ),
        );
      }
      return _keyShell(
        keyH,
        bgColor,
        _actionChild(key, provider, compactLandscape),
        compactLandscape: compactLandscape,
        onTap: () => _handleActionKey(key, provider),
      );
    }

    final label = key.text ?? '';
    return _keyShell(
      keyH,
      bgColor,
      _stringChild(label, isSymbolMode, provider, compactLandscape),
      compactLandscape: compactLandscape,
      onTap: () => _handleStringKey(context, label, provider),
    );
  }

  /// Wraps key content with shared visual shell (padding/material/inkwell).
  Widget _keyShell(
    double keyH,
    Color bgColor,
    Widget child, {
    required VoidCallback onTap,
    required bool compactLandscape,
    int flex = 1,
  }) {
    return Expanded(
      flex: flex,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: compactLandscape
              ? KeyboardMetrics.keyPadHorizontalCompact
              : KeyboardMetrics.keyPadHorizontalPortrait,
          vertical: compactLandscape
              ? KeyboardMetrics.keyPadVerticalCompact
              : KeyboardMetrics.keyPadVerticalPortrait,
        ),
        child: Material(
          color: bgColor,
          borderRadius: BorderRadius.circular(compactLandscape ? 5 : 6),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(compactLandscape ? 5 : 6),
            child: SizedBox(
              height: keyH,
              child: Center(child: child),
            ),
          ),
        ),
      ),
    );
  }

  /// Returns icon/text content for action keys (backspace/return/space).
  Widget _actionChild(
    VirtualKeyboardKey key,
    KeyboardProvider provider,
    bool compactLandscape,
  ) {
    switch (key.action) {
      case VirtualKeyboardKeyAction.backspace:
        return GestureDetector(
          onLongPress: () {
            provider.deleteWord();
            provider.clearActiveConsonant();
          },
          child: Icon(
            Icons.backspace_outlined,
            color: Colors.white,
            size: compactLandscape ? 21 : 22,
          ),
        );
      case VirtualKeyboardKeyAction.returnKey:
        return Icon(
          Icons.keyboard_return,
          color: Colors.white,
          size: compactLandscape ? 23 : 24,
        );
      case VirtualKeyboardKeyAction.space:
        return Text(
          'સ્પેસ',
          style: TextStyle(
            color: Colors.white70,
            fontSize: compactLandscape ? 13 : 14,
            fontWeight: FontWeight.w400,
            letterSpacing: 2,
          ),
        );
      default:
        return const SizedBox.shrink();
    }
  }

  /// Returns text/icon content for normal string keys.
  Widget _stringChild(
    String label,
    bool isSymbolMode,
    KeyboardProvider provider,
    bool compactLandscape,
  ) {
    if (label == _kSettingsKey) {
      return Icon(
        Icons.settings_outlined,
        color: Colors.white,
        size: compactLandscape ? 19 : 20,
      );
    }

    if (label == _kEmojiKey) {
      return Icon(
        Icons.emoji_emotions_outlined,
        color: Colors.white,
        size: compactLandscape ? 19 : 20,
      );
    }

    if (label == _kClipboardKey) {
      return Icon(
        Icons.content_paste_rounded,
        color: provider.showClipboardPanel ? Colors.white : Colors.white70,
        size: compactLandscape ? 19 : 20,
      );
    }

    if (label == _kHideKeyboardKey) {
      return Icon(
        Icons.keyboard_hide_outlined,
        color: Colors.white,
        size: compactLandscape ? 19 : 20,
      );
    }

    if (label == _kSymbolsKey) {
      return const Text(
        '123',
        style: TextStyle(
          color: Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      );
    }

    if (label == _kGujaratiKey) {
      return const Text(
        'અ',
        style: TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
      );
    }

    if (label == _kSymRoute1 || label == _kSymRoute2 || label == _kSymRoute3) {
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          _routeDisplayText(label, provider),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
          textAlign: TextAlign.center,
        ),
      );
    }

    if (label == _kPunctKey) {
      return const Text(
        '!?',
        style: TextStyle(
          color: Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      );
    }

    // Regular character key
    final isActiveMatraRow =
        provider.activeConsonant != null &&
        label.startsWith(provider.activeConsonant!);
    final fs = compactLandscape
        ? (label.length > 2 || isActiveMatraRow
              ? 11.5
              : (label.length > 1 ? 14.0 : (isSymbolMode ? 16.0 : 18.0)))
        : (label.length > 2 || isActiveMatraRow
              ? 13.0
              : (label.length > 1 ? 16.0 : (isSymbolMode ? 19.0 : 22.0)));

    return Text(
      label,
      style: TextStyle(
        color: Colors.white,
        fontSize: fs,
        fontWeight: FontWeight.w500,
      ),
      textAlign: TextAlign.center,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  /// Resolves background color by key type/label semantics.
  Color _backgroundForKey(VirtualKeyboardKey key, KeyboardProvider provider) {
    if (key.keyType == VirtualKeyboardKeyType.action) {
      if (key.action == VirtualKeyboardKeyAction.returnKey) {
        return _kReturnBg;
      }
      if (key.action == VirtualKeyboardKeyAction.space) {
        return _kSpaceBg;
      }
      return _kFuncKeyBg;
    }

    final label = key.text ?? '';

    // Settings, punctuation cycle, hide keyboard -> function key color
    if (label == _kSettingsKey ||
        label == _kPunctKey ||
        label == _kHideKeyboardKey) {
      return _kFuncKeyBg;
    }

    // Emoji key highlights when panel is active
    if (label == _kEmojiKey) {
      return provider.showEmojiPanel ? _kActiveNavBg : _kFuncKeyBg;
    }

    // Clipboard key
    if (label == _kClipboardKey) {
      return provider.showClipboardPanel ? _kActiveNavBg : _kFuncKeyBg;
    }

    // Navigation / route keys -> highlight active, else function color
    if (label == _kSymbolsKey ||
        label == _kGujaratiKey ||
        label == _kSymRoute1 ||
        label == _kSymRoute2 ||
        label == _kSymRoute3) {
      if (label == _kSymbolsKey && provider.showNumbers) {
        return _kActiveNavBg;
      }
      if (label == _kGujaratiKey && !provider.showNumbers) {
        return _kActiveNavBg;
      }
      if (label == _kSymRoute1 &&
          provider.showNumbers &&
          provider.symbolPage == 0) {
        return _kActiveNavBg;
      }
      if (label == _kSymRoute2 &&
          provider.showNumbers &&
          provider.symbolPage == 1) {
        return _kActiveNavBg;
      }
      if (label == _kSymRoute3 &&
          provider.showNumbers &&
          provider.symbolPage == 2) {
        return _kActiveNavBg;
      }
      return _kFuncKeyBg;
    }

    // All regular character keys
    return _kCharKeyBg;
  }

  String _routeDisplayText(String label, KeyboardProvider provider) {
    if (label == _kSymRoute1) return '1/3';
    if (label == _kSymRoute2) return '2/3';
    if (label == _kSymRoute3) return '3/3';
    return label;
  }

  /// Handles action key behavior and provider updates.
  void _handleActionKey(VirtualKeyboardKey key, KeyboardProvider provider) {
    switch (key.action) {
      case VirtualKeyboardKeyAction.backspace:
        provider.deleteCharacter();
        provider.clearActiveConsonant();
        break;
      case VirtualKeyboardKeyAction.returnKey:
        provider.insertNewline();
        provider.clearActiveConsonant();
        break;
      case VirtualKeyboardKeyAction.space:
        provider.insertSpace();
        provider.clearActiveConsonant();
        break;
      default:
        break;
    }
  }

  /// Handles string key behavior, including mode toggles/settings.
  void _handleStringKey(
    BuildContext context,
    String label,
    KeyboardProvider provider,
  ) {
    if (label == _kHideKeyboardKey) {
      provider.hideKeyboard();
      return;
    }

    if (label == _kSettingsKey) {
      showKeyboardSettings(context);
      return;
    }

    if (label == _kSymbolsKey) {
      provider.openSymbolsPage(0);
      provider.clearActiveConsonant();
      return;
    }

    if (label == _kGujaratiKey) {
      provider.openGujaratiMain();
      provider.clearActiveConsonant();
      return;
    }

    if (label == _kSymRoute1) {
      provider.openSymbolsPage(0);
      provider.clearActiveConsonant();
      return;
    }

    if (label == _kSymRoute2) {
      provider.openSymbolsPage(1);
      provider.clearActiveConsonant();
      return;
    }

    if (label == _kSymRoute3) {
      provider.openSymbolsPage(2);
      provider.clearActiveConsonant();
      return;
    }

    if (label == _kEmojiKey) {
      provider.toggleEmojiPanel();
      return;
    }

    if (label == _kClipboardKey) {
      provider.toggleClipboardPanel();
      return;
    }

    if (label == _kPunctKey) {
      _cyclePunctuation(provider);
      return;
    }

    final active = provider.activeConsonant;
    if (active != null && label.startsWith(active)) {
      final matraSuffix = label.substring(active.length);
      if (matraSuffix.isNotEmpty) {
        provider.insertCharacter(matraSuffix);
      }
      provider.clearActiveConsonant();
      return;
    }

    final isConsonant = GujaratiLayout.isConsonant(label);
    provider.insertCharacter(label);
    if (isConsonant) {
      provider.setActiveConsonant(label);
    } else {
      provider.clearActiveConsonant();
    }
  }

  /// Cycles punctuation key between common Gujarati punctuation symbols.
  void _cyclePunctuation(KeyboardProvider provider) {
    const cycle = ['.', ',', '?', '!', '।'];
    final text = provider.currentText;
    final lastChar = text.isNotEmpty ? text[text.length - 1] : '';
    final idx = cycle.indexOf(lastChar);

    if (idx >= 0 && idx < cycle.length - 1) {
      provider.deleteCharacter();
      provider.insertCharacter(cycle[idx + 1]);
    } else {
      provider.insertCharacter('.');
    }
    provider.clearActiveConsonant();
  }
}
