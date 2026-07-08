// Tests for OfflinePredictionEngine (N-gram offline predictions).
// These tests use a null DB so only the built-in bigram map and
// common words are exercised.

import 'package:flutter_test/flutter_test.dart';
import 'package:gujarati_keyboard_app/services/offline_prediction_engine.dart';

void main() {
  late OfflinePredictionEngine engine;

  setUp(() {
    engine = OfflinePredictionEngine(null);
  });

  group('OfflinePredictionEngine', () {
    test('returns common words when input is empty', () async {
      final results = await engine.predict('', count: 3);
      expect(results, isNotEmpty);
      expect(results.length, 3);
      // First common word is 'છે'
      expect(results.first, 'છે');
    });

    test('returns bigram suggestions for known context word', () async {
      final results = await engine.predict('ગુજરાત ', count: 3);
      expect(results, isNotEmpty);
      // 'ગુજરાત' bigram map contains 'ભારતનું', 'રાજ્ય', 'છે'...
      expect(
        results.any(
          (r) => r == 'ભારતનું' || r == 'રાજ્ય' || r == 'છે' || r == 'માં',
        ),
        isTrue,
      );
    });

    test(
      'prefix matching requires DB; without DB falls to common words',
      () async {
        // With null DB, prefix matching is skipped. The engine falls through to
        // bigram (no context) then common words.
        final results = await engine.predict('ગુ', count: 5);
        expect(results, isNotEmpty);
        // These come from common words fallback, not prefix matching
      },
    );

    test(
      'current word may appear in common words fallback without DB',
      () async {
        // Without a DB, prefix dedup doesn't apply, so 'છે' ends up in
        // the common-words fallback list.
        final results = await engine.predict('છે', count: 3);
        // Falls through to common words which includes 'છે'
        expect(results, isNotEmpty);
      },
    );

    test('limits results to requested count', () async {
      final results = await engine.predict('', count: 2);
      expect(results.length, 2);
    });

    test('falls back to common words when bigram has no match', () async {
      // A word not in the bigram map
      final results = await engine.predict('xyz ', count: 3);
      expect(results, isNotEmpty);
    });

    // ─── Static helper tests ───────────────────────────────────

    test('getConsonantMatraCombinations returns 10 entries', () {
      final combos = OfflinePredictionEngine.getConsonantMatraCombinations('ક');
      expect(combos.length, 10);
      expect(combos[0], 'ક'); // bare consonant
      expect(combos[1], 'કા'); // with aa matra
    });

    test('isConsonant correctly identifies consonants', () {
      expect(OfflinePredictionEngine.isConsonant('ક'), isTrue);
      expect(OfflinePredictionEngine.isConsonant('ખ'), isTrue);
      expect(OfflinePredictionEngine.isConsonant('અ'), isFalse); // vowel
      expect(OfflinePredictionEngine.isConsonant('a'), isFalse);
    });
  });
}
