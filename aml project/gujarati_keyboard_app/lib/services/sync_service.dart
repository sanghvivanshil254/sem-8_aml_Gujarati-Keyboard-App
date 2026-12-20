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

bool _hasGujaratiChar(String word) {
  for (final code in word.runes) {
    if (code >= 0x0A80 && code <= 0x0AFF) return true;
  }
  return false;
}

({int wordCount, Map<String, int> frequencies}) _buildTrainingFrequencyMap(
  String text,
) {
  final words = text
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty && _hasGujaratiChar(w))
      .toList(growable: false);
  final frequencies = <String, int>{};
  for (int i = 0; i < words.length; i++) {
    frequencies.update('_tdw_${words[i]}', (c) => c + 1, ifAbsent: () => 1);
    if (i < words.length - 1) {
      final bigramKey =
          '${OfflinePredictionEngine.trainingBigramPrefix}${words[i]}_${words[i + 1]}';
      frequencies.update(bigramKey, (c) => c + 1, ifAbsent: () => 1);
    }
  }
  return (wordCount: words.length, frequencies: frequencies);
}

class SyncService {
  final DatabaseService _dbService;
  final OfflinePredictionEngine _offlineEngine;
  final OfflinePredictionService _mlService;
  final PredictionCache _cache = PredictionCache(maxSize: 256);
  Future<void>? _mlInitFuture;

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

    // 2. Warm up TFLite BiLSTM lazily and include completions for partial words.
    if (!_mlService.isReady) {
      unawaited(_ensureMlInitialized());
    }

    final merged = <PredictionSuggestion>[];
    final seen = <String>{};
    if (_mlService.isReady && !text.endsWith(' ')) {
      try {
        final mlResults = await _mlService.predict(
          text,
          numSuggestions: numSuggestions,
        );
        for (final s in mlResults) {
          if (seen.add(s.word)) merged.add(s);
        }
      } catch (e) {
        debugPrint('ML prediction failed: $e');
      }
    }

    for (final w in offlineWords) {
      if (seen.add(w)) {
        merged.add(PredictionSuggestion(word: w, confidence: 0.5));
      }
    }

    final results = merged.take(numSuggestions).toList();
    if (results.isNotEmpty) {
      _cache.put(cacheKey, results, ttlSeconds: 300);
    }
    return results;
  }

  Future<void> _ensureMlInitialized() {
    if (_mlService.isReady) {
      return Future.value();
    }
    if (_mlInitFuture != null) {
      return _mlInitFuture!;
    }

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

  void clearCache() => _cache.clear();

  /// Import text and learn words from it in a single DB transaction.
  Future<int> importTextForLearning(String text) async {
    final words = text
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty && _hasGujaratiChar(w))
        .toList();
    if (words.isEmpty) return 0;

    final frequencies = <String, int>{};
    for (int i = 0; i < words.length; i++) {
      frequencies.update(words[i], (c) => c + 1, ifAbsent: () => 1);
      if (i < words.length - 1) {
        final bigramKey = '_bg_${words[i]}_${words[i + 1]}';
        frequencies.update(bigramKey, (c) => c + 1, ifAbsent: () => 1);
      }
    }
    await _dbService.incrementFrequencyKeys(frequencies);
    _cache.clear();

    debugPrint('Imported ${words.length} words from text');
    return words.length;
  }

  /// Import saved training text using isolated prefixes so it can be rebuilt.
  Future<int> importTrainingTextForLearning(String text) async {
    final parsed = text.length > 50000
        ? await compute(_buildTrainingFrequencyMap, text)
        : _buildTrainingFrequencyMap(text);

    if (parsed.wordCount == 0) {
      return 0;
    }

    await _dbService.incrementFrequencyKeys(parsed.frequencies);
    _cache.clear();

    debugPrint('Imported ${parsed.wordCount} training words from saved text');
    return parsed.wordCount;
  }

  void dispose() {
    _debounceTimer?.cancel();
    _cache.clear();
    if (!_mlService.isReady) {
      _mlInitFuture = null;
    }
  }
}
