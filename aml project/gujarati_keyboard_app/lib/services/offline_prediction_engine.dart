// Gujarati Keyboard App - Offline Prediction Engine
// ==================================================
// N-gram based local prediction engine that works completely
// offline using the SQLite database word frequencies and
// a built-in Gujarati word corpus.

import 'database_service.dart';

class OfflinePredictionEngine {
  static const String trainingBigramPrefix = '_tdbg_';
  DatabaseService? _dbService;

  /// Allow late assignment of the database so the provider can
  /// pass the SAME instance it uses everywhere else.
  void setDatabase(DatabaseService db) {
    _dbService = db;
  }

  // Built-in Gujarati word corpus for baseline predictions.
  // Organized by context (last word -> likely next words).
  static const Map<String, List<String>> _bigramMap = {
    'ગુજરાત': ['ભારતનું', 'રાજ્ય', 'છે', 'માં', 'ની', 'નું'],
    'ગુજરાતી': ['ભાષા', 'લોકો', 'સાહિત્ય', 'સંસ્કૃતિ', 'ખાણીપીણી'],
    'ગુજરાતની': ['રાજધાની', 'સંસ્કૃતિ', 'ભાષા', 'આર્થિક'],
    'ગુજરાતનું': ['આર્થિક', 'મહત્વનું', 'ભવિષ્ય', 'બીજું'],
    'ગુજરાતમાં': ['ઘણા', 'ખૂબ', 'ઉદ્યોગો', 'શિક્ષણ', 'વેપાર'],
    'ભારતનું': ['એક', 'મહત્વનું', 'રાજ્ય', 'પ્રથમ'],
    'ભારતની': ['સૌથી', 'શ્રેષ્ઠ', 'સ્વતંત્રતા'],
    'રાજધાની': ['ગાંધીનગર', 'છે', 'માનવામાં'],
    'અમદાવાદ': ['ગુજરાતનું', 'સૌથી', 'છે', 'ભારતની'],
    'ખૂબ': ['સુંદર', 'મહત્વનું', 'સારું', 'મજબૂત', 'લોકપ્રિય', 'વિકસિત'],
    'સૌથી': ['મોટું', 'સુંદર', 'લોકપ્રિય', 'મહત્વનું'],
    'ઘણા': ['મંદિરો', 'ઐતિહાસિક', 'સારા', 'કાર્યક્રમો'],
    'છે': ['જે', 'અને', 'તે', 'આ'],
    'અને': ['તે', 'ઉદ્યમી', 'મધુર', 'વાણિજ્ય'],
    'એક': ['મહત્વનું', 'છે', 'સારું'],
    'મહાત્મા': ['ગાંધી', 'ગાંધીએ'],
    'સરદાર': ['વલ્લભભાઈ', 'પટેલ'],
    'ભાષા': ['છે', 'ગુજરાતની', 'બોલે', 'ખૂબ', 'શીખવી'],
    'મંદિર': ['છે', 'ગુજરાતનું'],
    'નવરાત્રી': ['ગુજરાતનો', 'સૌથી'],
    'દિવાળી': ['ગુજરાતમાં', 'પછી'],
    'શહેર': ['છે', 'અમદાવાદ'],
    'લોકો': ['ખૂબ', 'બોલે', 'વસે'],
    'આજે': ['હવામાન', 'ખૂબ', 'બજાર'],
    'પ્રસિદ્ધ': ['મંદિર', 'છે', 'ઉત્સવ', 'વાનગી'],
    'વિશ્વનું': ['સૌથી'],
    'ટેકનોલોજી': ['ક્ષેત્રે', 'માં'],
    'આ': ['ગુજરાતી', 'વાક્ય', 'છે'],
    'તે': ['ખૂબ', 'છે', 'પણ'],
    'જે': ['કરોડો', 'પશ્ચિમ', 'ખૂબ'],
    'ના': ['લોકો', 'મહાન'],
    'માં': ['આવેલું', 'આવેલા', 'ખૂબ'],
    'ની': ['રાજધાની', 'સંસ્કૃતિ', 'ભાષા'],
    'નું': ['મહત્વનું', 'આર્થિક', 'ભવિષ્ય'],
  };

  // Common Gujarati words (unigram fallback), sorted by typical frequency.
  static const List<String> _commonWords = [
    'છે',
    'અને',
    'ના',
    'માં',
    'ની',
    'નું',
    'થી',
    'કે',
    'પણ',
    'તે',
    'આ',
    'એક',
    'ખૂબ',
    'ગુજરાત',
    'ભારત',
    'મોટું',
    'સારું',
    'નવું',
    'ગુજરાતી',
    'ભાષા',
    'લોકો',
    'શહેર',
    'રાજ્ય',
    'વિકાસ',
    'શિક્ષણ',
    'સંસ્કૃતિ',
    'પ્રસિદ્ધ',
    'મહત્વનું',
    'સુંદર',
    'પરંપરાગત',
    'ઉત્પાદન',
    'ઉદ્યોગ',
    'તહેવાર',
    'ધાર્મિક',
    'ઐતિહાસિક',
    'રાજધાની',
    'અમદાવાદ',
    'ગાંધીનગર',
    'સુરત',
    'રાજકોટ',
    'મજબૂત',
    'વિકસિત',
    'લોકપ્રિય',
    'ભવિષ્ય',
    'ઉજ્જવળ',
    'સમૃદ્ધ',
    'પ્રાચીન',
    'જરૂરી',
    'ઉપલબ્ધ',
    'આનંદદાયક',
    'હવામાન',
    'વરસાદ',
    'ગરમી',
    'ઠંડો',
    'પ્રકૃતિ',
    'ફળો',
    'કેરી',
    'સંગીત',
    'નૃત્ય',
    'ગરબા',
  ];

  // Vowel matras for consonant+matra combinations
  static const List<String> _matras = [
    '',
    'ા',
    'િ',
    'ી',
    'ુ',
    'ૂ',
    'ે',
    'ૈ',
    'ો',
    'ૌ',
  ];

  // All consonants
  static const List<String> _consonants = [
    'ક',
    'ખ',
    'ગ',
    'ઘ',
    'ચ',
    'છ',
    'જ',
    'ઝ',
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
  ];

  OfflinePredictionEngine(this._dbService);

  /// Get predictions using local data only (fully offline).
  /// Priority: 1) user's own frequent words  2) bigram context  3) common words
  Future<List<String>> predict(String inputText, {int count = 3}) async {
    final text = inputText.trim();
    if (text.isEmpty) return _commonWords.take(count).toList();

    final words = text.split(RegExp(r'\s+'));
    final lastWord = words.last;
    final seen = <String>{};
    final results = <String>[];

    // 1. Check if user is typing a partial word -> prefix match from DB
    if (!text.endsWith(' ') && lastWord.isNotEmpty && _dbService != null) {
      final dbMatches = await _dbService!.getWordsWithPrefix(
        lastWord,
        limit: count + 2,
      );
      for (final wf in dbMatches) {
        if (wf.word.startsWith('_bg_')) continue;
        if (wf.word != lastWord && seen.add(wf.word)) {
          results.add(wf.word);
        }
      }
      // Also check built-in corpus for prefix matches
      for (final w in _commonWords) {
        if (w.startsWith(lastWord) && w != lastWord && seen.add(w)) {
          results.add(w);
        }
      }
      if (results.length >= count) return results.take(count).toList();
    }

    // 2. Bigram: look up last complete word for next-word prediction
    final contextWord = text.endsWith(' ')
        ? lastWord
        : (words.length > 1 ? words[words.length - 2] : '');

    if (contextWord.isNotEmpty) {
      // Check user-learned bigrams from DB first (highest priority)
      final learnedNext = await getLearnedBigrams(contextWord, limit: count);
      for (final w in learnedNext) {
        if (seen.add(w)) results.add(w);
      }

      // Check built-in bigram map
      final bigramSuggestions = _bigramMap[contextWord];
      if (bigramSuggestions != null) {
        for (final w in bigramSuggestions) {
          if (seen.add(w)) results.add(w);
        }
      }

      // Check DB for frequently typed words
      if (_dbService != null) {
        final dbFollowing = await _dbService!.getTopWords(limit: 20);
        final importedFollowing = await _dbService!.getTopImportedWords(
          limit: 20,
        );
        for (final wf in [...importedFollowing, ...dbFollowing]) {
          if (wf.word.startsWith('_bg_')) continue;
          if (seen.add(wf.word)) results.add(wf.word);
          if (results.length >= count * 2) break;
        }
      }
    }

    // 3. Fallback to common words
    for (final w in _commonWords) {
      if (seen.add(w)) results.add(w);
      if (results.length >= count * 2) break;
    }

    return results.take(count).toList();
  }

  /// Generate consonant+matra combinations for the dynamic vowel row.
  static List<String> getConsonantMatraCombinations(String consonant) {
    return _matras.map((m) => '$consonant$m').toList();
  }

  /// Check if a character is a consonant.
  static bool isConsonant(String char) {
    return _consonants.contains(char);
  }

  /// Record a word pair (bigram) from user typing for learning.
  Future<void> recordBigram(String word1, String word2) async {
    if (_dbService == null) return;
    final bigramKey = '_bg_${word1}_$word2';
    await _dbService!.recordWordUsage(bigramKey);
  }

  /// Record an imported training bigram separately from typed bigrams.
  Future<void> recordTrainingBigram(String word1, String word2) async {
    if (_dbService == null) return;
    final bigramKey = '$trainingBigramPrefix${word1}_$word2';
    await _dbService!.incrementFrequencyKey(bigramKey);
  }

  /// Get learned bigram suggestions from user's typing patterns.
  Future<List<String>> getLearnedBigrams(
    String contextWord, {
    int limit = 3,
  }) async {
    if (_dbService == null) return [];
    final typedPrefix = '_bg_${contextWord}_';
    final importedPrefix = '$trainingBigramPrefix${contextWord}_';
    final typedMatches = await _dbService!.getWordsWithPrefix(
      typedPrefix,
      limit: limit,
    );
    final importedMatches = await _dbService!.getWordsWithPrefix(
      importedPrefix,
      limit: limit,
    );

    final results = <String>[];
    final seen = <String>{};
    for (final wf in [...importedMatches, ...typedMatches]) {
      final normalized = wf.word
          .replaceFirst(importedPrefix, '')
          .replaceFirst(typedPrefix, '');
      if (normalized.isNotEmpty && seen.add(normalized)) {
        results.add(normalized);
      }
      if (results.length >= limit) break;
    }
    return results;
  }
}
