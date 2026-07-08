// Gujarati Keyboard App - Prediction Suggestion Model
// ====================================================

class PredictionSuggestion {
  final String word;
  final double confidence;

  PredictionSuggestion({required this.word, this.confidence = 0.0});

  factory PredictionSuggestion.fromJson(Map<String, dynamic> json) {
    return PredictionSuggestion(
      word: json['word'] as String,
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Map<String, dynamic> toJson() => {'word': word, 'confidence': confidence};

  @override
  String toString() => 'PredictionSuggestion($word, $confidence)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PredictionSuggestion &&
          runtimeType == other.runtimeType &&
          word == other.word;

  @override
  int get hashCode => word.hashCode;
}
