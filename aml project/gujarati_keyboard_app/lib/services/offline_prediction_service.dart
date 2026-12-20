import 'dart:convert';
import 'dart:ffi' show Abi;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_litert/flutter_litert.dart';
import '../models/prediction_suggestion.dart';

class OfflinePredictionService {
  static const int seqLength = 40;
  static const String modelPath = 'assets/model/gujarati_bilstm.tflite';
  static const String tokenizerPath = 'assets/model/tokenizer.json';

  // XNNPACK is fast on physical ARM devices, but unstable on x86_64 emulators.
  // Enable it only on ARM / ARM64 ABIs.
  static bool get _enableXnnpackDelegate {
    if (kIsWeb) return false;
    final abi = Abi.current();
    return abi == Abi.androidArm64 ||
        abi == Abi.androidArm ||
        abi == Abi.iosArm64;
  }

  // Singleton interpreter — created once, reused for lifetime
  Interpreter? _interpreter;
  Map<String, int> _charToIdx = {};
  Map<int, String> _idxToChar = {};
  int _vocabSize = 0;
  bool _isModelLoaded = false;

  // Pre-allocated buffers to avoid GC pressure per inference call
  late List<List<double>> _inputBuffer;
  late List<List<double>> _outputBuffer;

  bool get isReady => _isModelLoaded;

  Future<void> initialize() async {
    if (_isModelLoaded) return; // Singleton: only init once
    try {
      debugPrint('[TFLite] Loading model...');
      final sw = Stopwatch()..start();

      final options = InterpreterOptions()..threads = 2;
      if (_enableXnnpackDelegate) {
        // XNNPACK delegate: faster on supported devices.
        try {
          options.addDelegate(
            XNNPackDelegate(options: XNNPackDelegateOptions(numThreads: 2)),
          );
          debugPrint('[TFLite] XNNPACK delegate enabled');
        } catch (e) {
          debugPrint('[TFLite] XNNPACK unavailable, using default: $e');
        }
      } else {
        debugPrint('[TFLite] Using default CPU interpreter (XNNPACK disabled)');
      }

      _interpreter = await Interpreter.fromAsset(modelPath, options: options);

      final jsonString = await rootBundle.loadString(tokenizerPath);
      final Map<String, dynamic> jsonMap = json.decode(jsonString);

      _charToIdx = Map<String, int>.from(jsonMap['char_to_idx']);
      _idxToChar = (jsonMap['idx_to_char'] as Map<String, dynamic>).map(
        (key, value) => MapEntry(int.parse(key), value as String),
      );
      _vocabSize = jsonMap['vocab_size'] as int;

      // Pre-allocate reusable buffers
      _inputBuffer = List.generate(1, (_) => List.filled(seqLength, 0.0));
      _outputBuffer = List.generate(1, (_) => List.filled(_vocabSize, 0.0));

      _isModelLoaded = true;
      sw.stop();
      debugPrint(
        '[TFLite] Loaded in ${sw.elapsedMilliseconds}ms, vocab=$_vocabSize',
      );

      // Warmup: prime JIT/CPU caches with dummy prediction
      _warmup();
    } catch (e) {
      debugPrint('[TFLite] Init failed: $e');
      _isModelLoaded = false;
    }
  }

  /// Warmup: run a dummy prediction to prime interpreter and CPU caches.
  void _warmup() {
    if (!_isModelLoaded || _interpreter == null) return;
    try {
      for (int i = 0; i < seqLength; i++) {
        _inputBuffer[0][i] = 0.0;
      }
      _interpreter!.run(_inputBuffer, _outputBuffer);
      debugPrint('[TFLite] Warmup done');
    } catch (_) {}
  }

  static final RegExp _allowedCharsRegex = RegExp(
    r'[^\u0A80-\u0AFF\s।,.!?૦-૯0-9]',
  );
  static final RegExp _multiSpaceRegex = RegExp(r'[ \t]+');
  static const Set<String> _specialTokens = {
    '<PAD>',
    '<UNK>',
    '<BOS>',
    '<EOS>',
  };

  /// Clean text similar to Python implementation
  String _cleanText(String text) {
    return text
        .replaceAll(_allowedCharsRegex, '')
        .replaceAll(_multiSpaceRegex, ' ');
  }

  /// Tokenize into pre-allocated buffer (zero-copy, no allocation).
  void _preprocessIntoBuffer(String text) {
    String cleaned = _cleanText(text);
    if (cleaned.length > seqLength) {
      cleaned = cleaned.substring(cleaned.length - seqLength);
    }
    final unkIdx = (_charToIdx['<UNK>'] ?? 1).toDouble();
    int idx = 0;
    final padCount = seqLength - cleaned.length;
    for (int i = 0; i < padCount; i++) {
      _inputBuffer[0][idx++] = 0.0;
    }
    for (int i = 0; i < cleaned.length; i++) {
      _inputBuffer[0][idx++] = (_charToIdx[cleaned[i]] ?? unkIdx.toInt())
          .toDouble();
    }
  }

  /// Single-pass top-K next characters — ONE interpreter call.
  List<MapEntry<String, double>> _predictNextChars(
    String text, {
    int topK = 5,
  }) {
    if (!_isModelLoaded || _interpreter == null) return [];
    try {
      _preprocessIntoBuffer(text);
      _interpreter!.run(_inputBuffer, _outputBuffer);

      final probs = _outputBuffer[0];
      if (topK == 1) {
        // Single-pass argmax avoids allocating and sorting the full vocab list.
        int bestIdx = -1;
        double bestProb = -1;
        for (int i = 0; i < _vocabSize; i++) {
          final char = _idxToChar[i];
          if (char != null &&
              !_specialTokens.contains(char) &&
              probs[i] > bestProb) {
            bestProb = probs[i];
            bestIdx = i;
          }
        }
        return bestIdx >= 0 ? [MapEntry(_idxToChar[bestIdx]!, bestProb)] : [];
      }

      final indices = List.generate(_vocabSize, (i) => i);
      indices.sort((a, b) => probs[b].compareTo(probs[a]));

      final results = <MapEntry<String, double>>[];
      for (int i = 0; i < indices.length && results.length < topK; i++) {
        final idx = indices[i];
        final char = _idxToChar[idx];
        if (char != null && !_specialTokens.contains(char)) {
          results.add(MapEntry(char, probs[idx]));
        }
      }
      return results;
    } catch (e) {
      debugPrint('[TFLite] predict error: $e');
      return [];
    }
  }

  /// Whether a character is a Gujarati letter (U+0A80–U+0AFF, excluding digits).
  static bool _isGujaratiLetter(String ch) {
    if (ch.isEmpty) return false;
    final c = ch.codeUnitAt(0);
    // 0A80-0AFF minus Gujarati digits 0AE6-0AEF
    return c >= 0x0A80 && c <= 0x0AFF && !(c >= 0x0AE6 && c <= 0x0AEF);
  }

  /// Extract the trailing partial word (Gujarati letters only) from [text].
  static String _trailingPartialWord(String text) {
    int i = text.length;
    while (i > 0 && _isGujaratiLetter(text[i - 1])) {
      i--;
    }
    return text.substring(i);
  }

  /// Greedy word completion — much faster than beam search.
  ///
  /// Instead of beam search (48+ model calls), this generates
  /// completions by sampling top starting characters then greedily
  /// extending each one. Typical: 3 suggestions × ~6 chars = ~18 calls
  /// (vs 48+ before). With prediction caching, most are avoided entirely.
  Future<List<PredictionSuggestion>> predict(
    String text, {
    int numSuggestions = 3,
  }) async {
    if (!_isModelLoaded || _interpreter == null) {
      debugPrint('[TFLite] Model not loaded');
      return [];
    }

    final partial = _trailingPartialWord(text);
    if (partial.isEmpty) return [];

    const int maxExtendChars = 10;
    const double minConfidence = 0.03;
    final finished = <String, double>{};

    // Get diverse starting characters
    final topStarts = _predictNextChars(text, topK: numSuggestions * 3);

    for (final start in topStarts) {
      if (finished.length >= numSuggestions) break;
      if (start.value < minConfidence) continue;

      final ch = start.key;
      if (!_isGujaratiLetter(ch)) continue; // Word boundary, skip

      // Greedily extend this character path
      String currentText = text + ch;
      String suffix = ch;
      double prob = start.value;

      for (int step = 1; step < maxExtendChars; step++) {
        final nextChars = _predictNextChars(currentText, topK: 1);
        if (nextChars.isEmpty) break;

        final next = nextChars.first;
        if (!_isGujaratiLetter(next.key)) break;

        suffix += next.key;
        currentText += next.key;
        prob *= next.value;
      }

      if (suffix.isNotEmpty) {
        final word = partial + suffix;
        if (!finished.containsKey(word) || finished[word]! < prob) {
          finished[word] = prob;
        }
      }
    }

    final sorted = finished.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return sorted
        .take(numSuggestions)
        .map((e) => PredictionSuggestion(word: e.key, confidence: e.value))
        .toList();
  }

  void dispose() {
    _interpreter?.close();
    _interpreter = null;
    _isModelLoaded = false;
  }
}
