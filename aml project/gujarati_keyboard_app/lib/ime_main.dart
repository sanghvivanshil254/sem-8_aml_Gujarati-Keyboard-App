// Gujarati Keyboard App – IME Entry Point
// ==========================================
// Separate Dart entry point used by the Android InputMethodService.
// Renders ONLY the keyboard + suggestion bar (no text editor, no nav).
// This function is invoked directly by GujaratiIMEService via DartExecutor.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'keyboard/keyboard_metrics.dart';
import 'providers/keyboard_provider.dart';
import 'widgets/gujarati_keyboard.dart';

// @pragma is REQUIRED so the AOT compiler keeps this symbol in the snapshot.
/// IME entrypoint used by Android InputMethodService FlutterEngine.
@pragma('vm:entry-point')
void imeMain() {
  try {
    WidgetsFlutterBinding.ensureInitialized();

    FlutterError.onError = (details) {
      debugPrint('IME Flutter error: ${details.exceptionAsString()}');
    };

    runApp(
      ChangeNotifierProvider(
        create: (_) {
          return KeyboardProvider(
            imeMode: true,
            enablePredictions: true,
            imePanelHeightDp: KeyboardMetrics
                .imeDefaultPortraitDp, // must match KEYBOARD_HEIGHT_DP_PORTRAIT in GujaratiIMEService.kt
          );
        },
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          // Transparent theme for overlay rendering
          theme: ThemeData(
            brightness: Brightness.dark,
            scaffoldBackgroundColor: Colors.transparent,
            canvasColor: Colors.transparent,
            useMaterial3: true,
          ),
          home: const IMEKeyboardView(),
        ),
      ),
    );
  } catch (e, stack) {
    debugPrint('IME initialization failed: $e\n$stack');
  }
}

/// Minimal widget that shows only the keyboard (used inside the IME window).
/// This widget fills the entire IME container and aligns the keyboard to the bottom.
class IMEKeyboardView extends StatefulWidget {
  const IMEKeyboardView({super.key});

  @override
  State<IMEKeyboardView> createState() => _IMEKeyboardViewState();
}

class _IMEKeyboardViewState extends State<IMEKeyboardView> {
  double _lastRequestedHeight = 0;

  double _computePortraitPanelHeight(KeyboardProvider provider) {
    // Fixed key height — no feedback loop through imePanelHeightDp.
    final rows = provider.showNumbers
        ? KeyboardMetrics.portraitSymbolRows
        : KeyboardMetrics.portraitMainRows;
    const desiredKeyHeight = KeyboardMetrics.portraitFixedKeyHeight;

    final suggestionsH = provider.showSuggestionBar
        ? KeyboardMetrics.suggestionBarHeight
        : 0.0;
    final toolbarH = provider.showActionToolbar
        ? KeyboardMetrics.toolbarHeight
        : 0.0;
    final arrowsH = provider.showArrowKeys
        ? KeyboardMetrics.arrowRowHeightPortrait
        : 0.0;

    final keyRowsH = rows * desiredKeyHeight;
    final keyRowsPad = rows * KeyboardMetrics.rowOuterPadPortrait;
    final keyRowsGap = (rows - 1.0) * KeyboardMetrics.rowInnerGapPortrait;

    final estimated =
        keyRowsH + keyRowsPad + keyRowsGap + suggestionsH + toolbarH + arrowsH;
    return estimated.clamp(
      KeyboardMetrics.portraitPanelMinDp,
      KeyboardMetrics.portraitPanelMaxDp,
    );
  }

  double _computeTargetHeight({
    required KeyboardProvider provider,
    required bool isLandscape,
    required double viewportHeight,
    required double bottomGap,
  }) {
    if (isLandscape) {
      // Fixed landscape target — viewportHeight inside the IME is the window
      // itself, NOT the screen, so viewport-ratio is self-limiting.
      return KeyboardMetrics.landscapeFixedTargetDp;
    }

    // Portrait uses fixed key height estimation (no feedback loop).
    return _computePortraitPanelHeight(provider);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<KeyboardProvider>();

    return LayoutBuilder(
      builder: (context, constraints) {
        final mediaQuery = MediaQuery.of(context);
        final isLandscape = mediaQuery.orientation == Orientation.landscape;
        final viewportHeight = mediaQuery.size.height;
        final safeBottom = mediaQuery.viewPadding.bottom;
        final gestureBottom = mediaQuery.systemGestureInsets.bottom;
        final insetBottom = safeBottom > gestureBottom
            ? safeBottom
            : gestureBottom;
        final baseBottomGap = isLandscape ? 8.0 : 14.0;
        // In portrait, some OEM builds report large nav bar insets; do not
        // over-clamp or the system bar can visually overlap the keyboard.
        final bottomGap = insetBottom > baseBottomGap
            ? insetBottom
            : baseBottomGap;

        final targetHeight = _computeTargetHeight(
          provider: provider,
          isLandscape: isLandscape,
          viewportHeight: viewportHeight,
          bottomGap: bottomGap,
        );

        if ((targetHeight - _lastRequestedHeight).abs() > 2) {
          _lastRequestedHeight = targetHeight;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              provider.requestImeHeight(targetHeight);
            }
          });
        }

        final minPreferredHeight = isLandscape
            ? KeyboardMetrics.imeLandscapePreferredMinDp
            : KeyboardMetrics.imePortraitPreferredMinDp;
        final maxPreferredHeight = isLandscape
            ? KeyboardMetrics.imeLandscapePreferredMaxDp
            : KeyboardMetrics.portraitPanelMaxDp;
        final boundedTargetHeight = targetHeight
            .clamp(minPreferredHeight, maxPreferredHeight)
            .toDouble();

        final minKeyboardHeight = isLandscape
            ? KeyboardMetrics.imeLandscapeKeyboardBodyMinDp
            : KeyboardMetrics.imePortraitKeyboardBodyMinDp;
        final availableHeight = constraints.maxHeight > 0
            ? constraints.maxHeight.toDouble()
            : boundedTargetHeight;
        final panelHeight = boundedTargetHeight.clamp(
          minKeyboardHeight,
          availableHeight,
        );

        final keyboardHeight = (panelHeight - bottomGap)
            .clamp(minKeyboardHeight, panelHeight)
            .toDouble();

        return SizedBox.expand(
          child: Material(
            color: Colors.transparent,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: SizedBox(
                width: constraints.maxWidth,
                height: panelHeight,
                child: Padding(
                  padding: EdgeInsets.only(bottom: bottomGap),
                  child: SizedBox(
                    width: constraints.maxWidth,
                    height: keyboardHeight,
                    child: const GujaratiKeyboard(),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
