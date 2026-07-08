// Gujarati Keyboard App - LRU Prediction Cache
// ===============================================
// Thread-safe, size-bounded cache for prediction results.
// Avoids re-running the entire prediction pipeline for
// recently-seen prefixes and contexts.

import 'dart:collection';
import '../models/prediction_suggestion.dart';

/// An LRU (Least Recently Used) cache for prediction results.
///
/// When the cache exceeds [maxSize], the oldest entry is evicted.
/// Lookups promote entries to most-recently-used position.
class PredictionCache {
  final int maxSize;
  final LinkedHashMap<String, _CacheEntry> _map = LinkedHashMap();

  PredictionCache({this.maxSize = 256});

  /// Look up cached predictions for [key].
  /// Returns null on cache miss.
  List<PredictionSuggestion>? get(String key) {
    final entry = _map[key];
    if (entry == null) return null;

    // Check TTL (60 seconds for online, 300 seconds for offline)
    final age = DateTime.now().difference(entry.timestamp);
    if (age.inSeconds > entry.ttlSeconds) {
      _map.remove(key);
      return null;
    }

    // Promote to most-recently-used by re-inserting
    _map.remove(key);
    _map[key] = entry;
    return entry.suggestions;
  }

  /// Store predictions for [key].
  void put(
    String key,
    List<PredictionSuggestion> suggestions, {
    int ttlSeconds = 120,
  }) {
    // Remove existing to update position
    _map.remove(key);

    // Evict oldest if at capacity
    while (_map.length >= maxSize) {
      _map.remove(_map.keys.first);
    }

    _map[key] = _CacheEntry(
      suggestions: suggestions,
      timestamp: DateTime.now(),
      ttlSeconds: ttlSeconds,
    );
  }

  /// Build a normalized cache key from input text.
  /// Uses last 3 words + partial word for efficient lookups.
  static String buildKey(String text) {
    final trimmed = text.trimRight();
    if (trimmed.isEmpty) return '';
    final words = trimmed.split(RegExp(r'\s+'));
    // Use last 3 words for context + current partial word
    final relevantWords = words.length <= 4
        ? words
        : words.sublist(words.length - 4);
    return relevantWords.join(' ');
  }

  /// Clear all cached entries.
  void clear() => _map.clear();

  /// Number of cached entries.
  int get length => _map.length;

  /// Invalidate entries whose key starts with [prefix].
  void invalidatePrefix(String prefix) {
    final keysToRemove = <String>[];
    for (final key in _map.keys) {
      if (key.startsWith(prefix)) keysToRemove.add(key);
    }
    for (final key in keysToRemove) {
      _map.remove(key);
    }
  }
}

class _CacheEntry {
  final List<PredictionSuggestion> suggestions;
  final DateTime timestamp;
  final int ttlSeconds;

  _CacheEntry({
    required this.suggestions,
    required this.timestamp,
    this.ttlSeconds = 120,
  });
}
