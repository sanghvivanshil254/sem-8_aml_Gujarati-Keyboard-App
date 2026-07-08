// Gujarati Keyboard App - Offline Sync Service
// =============================================
// Fully offline predictions using n-gram engine + TFLite BiLSTM model.
// No API dependencies - all processing happens on device.

import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/prediction_suggestion.dart';
import 'database_service.dart';
import 'offline_prediction_engine.dart';
import 'offline_prediction_service.dart';
import 'prediction_cache.dart';

class SyncService {
  static const String _trainingWordPrefix = '_tdw_';
  final DatabaseService _dbService;
  final OfflinePredictionEngine _offlineEngine;
  final OfflinePredictionService _mlService;
  final PredictionCache _cache = PredictionCache(maxSize: 256);
  Future<void>? _mlInitFuture;
  bool _mlInitRequested = false;

  SyncService({
    required DatabaseService dbService,
    required OfflinePredictionEngine offlineEngine,
    required OfflinePredictionService mlService,
  }) : _dbService = dbService,
       _offlineEngine = offlineEngine,
       _mlService = mlService;

  /// Get predictions with LRU caching layer.
  /// Cache hit → instant return; miss → pipeline execution + cache store.
  Future<List<PredictionSuggestion>> getPredictions(
    String text, {
    int numSuggestions = 3,
  }) async {
    if (text.trim().isEmpty) {
      final offlineWords = await _offlineEngine.predict(
        '',
        count: numSuggestions,
      );
      return offlineWords
          .map((w) => PredictionSuggestion(word: w, confidence: 0.4))
          .toList();
    }

    // 0. Check LRU cache first (sub-millisecond)
    final cacheKey = PredictionCache.buildKey(text);
    final cached = _cache.get(cacheKey);
    if (cached != null && cached.isNotEmpty) {
      return cached.take(numSuggestions).toList();
    }

    // 1. N-gram engine (fast offline)
    final offlineWords = await _offlineEngine.predict(
      text,
      count: numSuggestions,
    );
    if (offlineWords.isNotEmpty) {
      final results = offlineWords
          .map((w) => PredictionSuggestion(word: w, confidence: 0.5))
          .toList();
      _cache.put(cacheKey, results, ttlSeconds: 300);
      return results;
    }

    // 2. TFLite BiLSTM model as fallback
    if (!_mlService.isReady) {
      // Lazy initialize the model only when n-gram suggestions are insufficient.
      unawaited(_ensureMlInitialized());
    }

    if (_mlService.isReady) {
      try {
        final mlResults = await _mlService.predict(
          text,
          numSuggestions: numSuggestions,
        );
        if (mlResults.isNotEmpty) {
          _cache.put(cacheKey, mlResults, ttlSeconds: 300);
          return mlResults;
        }
      } catch (e) {
        debugPrint('ML prediction failed: $e');
      }
    }

    // 3. Final fallback - return n-gram results or empty
    return offlineWords
        .map((w) => PredictionSuggestion(word: w, confidence: 0.4))
        .toList();
  }

  Future<void> _ensureMlInitialized() {
    if (_mlService.isReady) {
      return Future.value();
    }
    if (_mlInitFuture != null) {
      return _mlInitFuture!;
    }

    _mlInitRequested = true;
    _mlInitFuture = _mlService.initialize().whenComplete(() {
      // Keep this nullable so we can retry if initialization failed.
      if (!_mlService.isReady) {
        _mlInitFuture = null;
      }
    });
    return _mlInitFuture!;
  }

  /// Debounced prediction with short delay (50ms for responsive feel).
  Timer? _debounceTimer;

  void getPredictionsDebounced(
    String text,
    void Function(List<PredictionSuggestion>) onResult, {
    int numSuggestions = 3,
  }) {
    _debounceTimer?.cancel();
    const delay = Duration(milliseconds: 50);

    _debounceTimer = Timer(delay, () async {
      final suggestions = await getPredictions(
        text,
        numSuggestions: numSuggestions,
      );
      onResult(suggestions);
    });
  }

  /// Import text and learn words from it.
  Future<int> importTextForLearning(String text) async {
    final words = text
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty && _isGujaratiWord(w))
        .toList();

    int imported = 0;
    // Record each word
    for (final word in words) {
      await _dbService.recordWordUsage(word);
      imported++;
    }

    // Record bigrams (word pairs)
    for (int i = 0; i < words.length - 1; i++) {
      await _offlineEngine.recordBigram(words[i], words[i + 1]);
    }

    debugPrint('Imported $imported words from text');
    return imported;
  }

  /// Import saved training text using isolated prefixes so it can be rebuilt.
  Future<int> importTrainingTextForLearning(String text) async {
    final words = text
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty && _isGujaratiWord(w))
        .toList();

    if (words.isEmpty) {
      return 0;
    }

    final frequencies = <String, int>{};
    for (final word in words) {
      final key = '$_trainingWordPrefix$word';
      frequencies.update(key, (count) => count + 1, ifAbsent: () => 1);
    }

    for (int index = 0; index < words.length - 1; index++) {
      final bigramKey =
          '${OfflinePredictionEngine.trainingBigramPrefix}${words[index]}_${words[index + 1]}';
      frequencies.update(bigramKey, (count) => count + 1, ifAbsent: () => 1);
    }

    await _dbService.incrementFrequencyKeys(frequencies);

    debugPrint('Imported ${words.length} training words from saved text');
    return words.length;
  }

  bool _isGujaratiWord(String word) {
    if (word.isEmpty) return false;
    // Check if at least one character is in Gujarati Unicode range
    for (final code in word.runes) {
      if (code >= 0x0A80 && code <= 0x0AFF) return true;
    }
    return false;
  }

  void dispose() {
    _debounceTimer?.cancel();
    _cache.clear();
    if (_mlInitRequested && !_mlService.isReady) {
      _mlInitFuture = null;
    }
  }
}
