// Gujarati Keyboard App - Gujarati Character Layout
// ===================================================
// Defines Gujarati character sets and keyboard rows.

class GujaratiLayout {
  /// Gujarati main page rows.
  static const List<String> mainRow1 = [
    'અ',
    'આ',
    'ઇ',
    'ઈ',
    'ઉ',
    'ઊ',
    'ઋ',
    'એ',
    'ઐ',
    'ઓ',
    'ઔ',
  ];

  static const List<String> mainRow2 = [
    'ક',
    'ખ',
    'ગ',
    'ઘ',
    'ઙ',
    'ચ',
    'છ',
    'જ',
    'ઝ',
  ];

  static const List<String> mainRow3 = [
    'ઞ',
    'ટ',
    'ઠ',
    'ડ',
    'ઢ',
    'ણ',
    'ત',
    'થ',
    'દ',
    'ધ',
    'ન',
  ];

  static const List<String> mainRow4 = [
    'પ',
    'ફ',
    'બ',
    'ભ',
    'મ',
    'ય',
    'ર',
    'લ',
    'વ',
    'શ',
    'ષ',
  ];

  static const List<String> mainRow5 = ['સ', 'હ', 'ળ', 'ક્ષ', 'ત્ર', 'જ્ઞ'];

  /// Gujarati extended page top row (matras/signs/specials).
  static const List<String> vowelExtendedRow = [
    'ાં',
    'િ',
    'ી',
    'ુ',
    'ૂ',
    'ૃ',
    'ે',
    'ૈ',
    'ો',
    'ૌ',
  ];

  static const List<String> consonantExtRow1 = [
    'ઌ',
    'ૡ',
    'ૠ',
    'ઽ',
    'ૐ',
    'ઃ',
    'ં',
    'ઁ',
    '।',
    '॥',
  ];

  static const List<String> consonantExtRow2 = [
    'ળ',
    'ક્ષ',
    'જ્ઞ',
    'ત્ર',
    'શ્ર',
    'દ્દ',
    'દ્ધ',
    'સ્ત્ર',
    'ક્ર',
    'પ્ર',
  ];

  static const List<String> consonantExtRow3 = [
    '્ર',
    '્ય',
    '્વ',
    '્લ',
    '્ન',
    '્મ',
    '્હ',
    '્ત',
    '્દ',
  ];

  /// All character rows for main layout
  static const List<List<String>> mainLayout = [
    mainRow1,
    mainRow2,
    mainRow3,
    mainRow4,
    mainRow5,
  ];

  /// Number row
  static const List<String> numberRow = [
    '1',
    '2',
    '3',
    '4',
    '5',
    '6',
    '7',
    '8',
    '9',
    '0',
  ];

  /// Bottom action keys (left of space)
  static const List<String> bottomLeftKeys = ['શ', 'સ'];

  /// Bottom action key (right of space)
  static const String bottomRightKey = 'હ';

  // ─── Vowel signs (માત્રા) ─────────────────────────────────

  static const List<String> matras = [
    'ા',
    'િ',
    'ી',
    'ુ',
    'ૂ',
    'ૃ',
    'ે',
    'ૈ',
    'ો',
    'ૌ',
    'ં',
    'ઃ',
  ];

  /// Generate consonant+matra combinations for dynamic vowel row.
  static List<String> consonantMatraCombinations(String consonant) {
    return matras.map((m) => '$consonant$m').toList();
  }

  // ─── Symbols & Punctuation Layout ────────────────────────────

  static const List<List<String>> symbolPage1 = [
    ['1', '2', '3', '4', '5', '6', '7', '8', '9', '0'],
    ['@', '#', '₹', '&', '_', '-', '(', ')', '/', '%'],
    ['*', '"', "'", ':', ';', '!', '?', '+', '=', '{'],
    [',', '.', '\\', '|', '<', '>', '[', ']', '}', 'BACKSPACE'],
  ];

  static const List<List<String>> symbolPage2 = [
    ['1', '2', '3', '4', '5', '6', '7', '8', '9', '0'],
    ['\$', '€', '¥', '¢', '£', '©', '®', '™', '~', '`'],
    ['[', ']', '{', '}', '^', '°', '¿', '¡', '¬', '।'],
    ['=', '+', '×', '÷', '±', '√', '∞', '≈', '॥', 'BACKSPACE'],
  ];

  static const List<List<String>> symbolPage3 = [
    ['૧', '૨', '૩', '૪', '૫', '૬', '૭', '૮', '૯', '૦'],
    ['ૐ', 'ઃ', 'ં', 'ઁ', '@', '#', '₹', '&', '=', '%'],
    ['"', "'", ':', ';', '!', '?', '+', '/', '×', '÷'],
    [',', '.', '\\', '|', '<', '>', '[', ']', '।', 'BACKSPACE'],
  ];

  static const List<String> punctuationKeys = [
    '.',
    ',',
    '?',
    '!',
    ':',
    ';',
    '-',
    '(',
    ')',
    '"',
    '\'',
    '/',
    '@',
    '#',
    '₹',
    '%',
    '+',
    '=',
    '।',
    'ૐ',
  ];

  static const List<String> allConsonants = [
    'ક',
    'ખ',
    'ગ',
    'ઘ',
    'ઙ',
    'ચ',
    'છ',
    'જ',
    'ઝ',
    'ઞ',
    'ટ',
    'ઠ',
    'ડ',
    'ઢ',
    'ણ',
    'ત',
    'થ',
    'દ',
    'ધ',
    'ન',
    'પ',
    'ફ',
    'બ',
    'ભ',
    'મ',
    'ય',
    'ર',
    'લ',
    'વ',
    'શ',
    'ષ',
    'સ',
    'હ',
    'ળ',
    'ક્ષ',
    'જ્ઞ',
    'ત્ર',
    'શ્ર',
  ];

  static bool isConsonant(String char) {
    return allConsonants.contains(char);
  }

  static bool isMatra(String char) {
    if (char.isEmpty) return false;
    final code = char.codeUnitAt(0);
    return code >= 0x0ABE && code <= 0x0ACD;
  }

  static bool isGujaratiChar(String char) {
    if (char.isEmpty) return false;
    final code = char.codeUnitAt(0);
    return code >= 0x0A80 && code <= 0x0AFF;
  }
}
