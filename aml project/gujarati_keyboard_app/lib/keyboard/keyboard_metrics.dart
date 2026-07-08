// Shared keyboard sizing metrics used by IME and in-app keyboard views.
// Keep these values aligned with Android IME defaults in GujaratiIMEService.kt.

class KeyboardMetrics {
  // IME panel defaults (must mirror GujaratiIMEService.kt)
  static const double imeDefaultPortraitDp = 430.0;
  static const double imeDefaultLandscapeDp = 260.0;

  // Sync bounds from native -> Dart
  static const double imeSyncMinDp = 180.0;
  static const double imeSyncMaxDp = 640.0;

  // Native clamp bounds (must mirror GujaratiIMEService.kt)
  static const double imePortraitNativeMinDp = 240.0;
  static const double imeLandscapeNativeMinDp = 150.0;
  static const double imePortraitNativeMaxRatio = 0.68;
  static const double imeLandscapeNativeMaxRatio = 0.62;

  // IME runtime target ratios
  static const double imeLandscapeTargetRatio = 0.60;
  static const double imeLandscapePreferredMinDp = 190.0;
  static const double imeLandscapePreferredMaxDp = 380.0;
  static const double imeLandscapeKeyboardBodyMinDp = 170.0;

  // Fixed target heights (deterministic, no feedback loops)
  // Portrait: rows*keyH + rows*outerPad + (rows-1)*innerGap + suggestions + toolbar + arrows
  // = 6*53 + 6*3.0 + 5*1.2 + 38 + 34 + 36 = 450
  static const double portraitFixedKeyHeight = 53.0;
  static const double landscapeFixedTargetDp = 260.0;

  // Row-coupled portrait panel estimation
  static const double portraitMainRows = 6.0;
  static const double portraitSymbolRows = 5.0;
  static const double portraitDesiredKeyMin = 50.0;
  static const double portraitDesiredKeyMax = 68.0;
  static const double portraitPanelMinDp = 390.0;
  static const double portraitPanelMaxDp = 530.0;
  static const double imePortraitPreferredMinDp = 360.0;
  static const double imePortraitKeyboardBodyMinDp = 305.0;

  // Component heights
  static const double suggestionBarHeight = 38.0;
  static const double suggestionBarHeightCompact = 26.0;
  static const double toolbarHeight = 34.0;
  static const double toolbarHeightCompact = 30.0;
  static const double landscapeAccessoryHeight = 32.0;
  static const double arrowRowHeightPortrait = 36.0;
  static const double arrowRowHeightCompact = 32.0;

  // Key spacing
  static const double keyPadHorizontalPortrait = 2.0;
  static const double keyPadHorizontalCompact = 1.5;
  static const double keyPadVerticalPortrait = 1.5;
  static const double keyPadVerticalCompact = 1.25;
  static const double rowOuterPadPortrait = 3.0;
  static const double rowOuterPadCompact = 3.0;
  static const double rowInnerGapPortrait = 1.2;
  static const double rowInnerGapCompact = 1.0;

  // In-app keyboard fallback ratio
  static const double keyboardAreaRatio = 0.58;
}
