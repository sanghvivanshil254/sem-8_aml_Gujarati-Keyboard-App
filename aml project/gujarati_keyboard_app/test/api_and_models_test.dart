// Tests for API settings URL validation logic and
// DatabaseService model classes.

import 'package:flutter_test/flutter_test.dart';
import 'package:gujarati_keyboard_app/services/database_service.dart';

/// Extracted URL validation (mirrors _validateLocalUrl in ApiSettingsScreen).
String? validateLocalUrl(String url) {
  final trimmed = url.trim();
  if (trimmed.isEmpty) return 'URL ખાલી ન હોવી જોઈએ';
  final uri = Uri.tryParse(trimmed);
  if (uri == null || !uri.hasScheme || !uri.hasAuthority) {
    return 'http:// અથવા https:// થી શરૂ થવું જોઈએ';
  }
  if (uri.scheme != 'http' && uri.scheme != 'https') {
    return 'http અથવા https scheme જરૂરી';
  }
  return null; // valid
}

void main() {
  group('URL Validation', () {
    test('rejects empty URL', () {
      expect(validateLocalUrl(''), isNotNull);
      expect(validateLocalUrl('   '), isNotNull);
    });

    test('accepts valid http URL', () {
      expect(validateLocalUrl('http://10.0.2.2:8000'), isNull);
    });

    test('accepts valid https URL', () {
      expect(validateLocalUrl('https://example.com'), isNull);
    });

    test('rejects URL without scheme', () {
      expect(validateLocalUrl('10.0.2.2:8000'), isNotNull);
    });

    test('rejects ftp scheme', () {
      expect(validateLocalUrl('ftp://server.com'), isNotNull);
    });

    test('accepts URL with path', () {
      expect(validateLocalUrl('http://192.168.1.5:8000/api'), isNull);
    });
  });

  group('TrainingImportEntry model', () {
    test('fromMap round-trip', () {
      final now = DateTime.now();
      final map = {
        'id': 42,
        'file_name': 'test.txt',
        'words_imported': 100,
        'bigrams_learned': 50,
        'imported_at': now.toIso8601String(),
      };
      final entry = TrainingImportEntry.fromMap(map);
      expect(entry.id, 42);
      expect(entry.fileName, 'test.txt');
      expect(entry.wordsImported, 100);
      expect(entry.bigramsLearned, 50);
      expect(entry.importedAt.toIso8601String(), now.toIso8601String());
    });
  });

  group('TypingHistoryEntry model', () {
    test('toMap and fromMap round-trip', () {
      final entry = TypingHistoryEntry(
        id: 1,
        text: 'ગુજરાતી',
        prediction: 'ભાષા',
      );
      final map = entry.toMap();
      expect(map['text'], 'ગુજરાતી');
      expect(map['prediction'], 'ભાષા');

      final restored = TypingHistoryEntry.fromMap(map);
      expect(restored.text, entry.text);
      expect(restored.prediction, entry.prediction);
    });

    test('default timestamp is assigned', () {
      final entry = TypingHistoryEntry(text: 'test');
      expect(entry.timestamp, isNotNull);
    });
  });

  group('ClipboardHistoryEntry model', () {
    test('fromMap works', () {
      final map = {
        'id': 1,
        'text': 'clipboard content',
        'is_pinned': 1,
        'timestamp': '2024-01-01T00:00:00.000',
      };
      final entry = ClipboardHistoryEntry.fromMap(map);
      expect(entry.text, 'clipboard content');
      expect(entry.isPinned, isTrue);
    });
  });
}
