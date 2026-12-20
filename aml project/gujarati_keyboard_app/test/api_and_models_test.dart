// Proof tests for DatabaseService, SyncService, KeyboardProvider, and models.

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:gujarati_keyboard_app/models/prediction_suggestion.dart';
import 'package:gujarati_keyboard_app/providers/keyboard_provider.dart';
import 'package:gujarati_keyboard_app/services/database_service.dart';
import 'package:gujarati_keyboard_app/services/offline_prediction_engine.dart';
import 'package:gujarati_keyboard_app/services/offline_prediction_service.dart';
import 'package:gujarati_keyboard_app/services/sync_service.dart';

class _FakeMlService extends OfflinePredictionService {
  int calls = 0;

  @override
  bool get isReady => true;

  @override
  Future<void> initialize() async {}

  @override
  Future<List<PredictionSuggestion>> predict(
    String text, {
    int numSuggestions = 3,
  }) async {
    calls++;
    return [PredictionSuggestion(word: 'ગુજરાતી_ML', confidence: 0.9)];
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
  });

  group('DatabaseService bug fixes', () {
    late DatabaseService db;

    setUp(() {
      db = DatabaseService(
        factory: databaseFactoryFfi,
        dbPath: inMemoryDatabasePath,
      );
    });

    tearDown(() => db.close());

    test('incrementFrequencyKey upserts without duplicates', () async {
      await db.incrementFrequencyKey('નમસ્તે');
      await db.incrementFrequencyKey('નમસ્તે');
      final top = await db.getTopWords(limit: 10);
      expect(top.length, 1);
      expect(top.first.word, 'નમસ્તે');
      expect(top.first.frequency, 2);
    });

    test('getTopWords and getWordsWithPrefix exclude internal keys', () async {
      await db.incrementFrequencyKeys({
        'ગુજરાત': 5,
        '_bg_ગુજરાત_રાજ્ય': 10,
        '_tdw_ગુજરાતી': 10,
        '_tdbg_ગુજરાત_શહેર': 10,
      });

      final top = await db.getTopWords(limit: 10);
      expect(top.map((w) => w.word).toList(), ['ગુજરાત']);

      final prefix = await db.getWordsWithPrefix('ગુ', limit: 10);
      expect(prefix.map((w) => w.word).toList(), ['ગુજરાત']);

      final engine = OfflinePredictionEngine(db);
      final bigrams = await engine.getLearnedBigrams('ગુજરાત', limit: 5);
      expect(bigrams, containsAll(['શહેર', 'રાજ્ય']));
    });

    test('saveClipboardEntry prunes unpinned rows past limit while keeping pinned',
        () async {
      final pinnedId = await db.saveClipboardEntry('pinned item');
      await db.togglePinClipboardEntry(pinnedId, true);

      for (int i = 0; i < DatabaseService.maxClipboardUnpinnedEntries + 15; i++) {
        await db.saveClipboardEntry('item_$i');
      }

      final all = await db.getClipboardHistory(limit: 200);
      expect(all.any((e) => e.text == 'pinned item' && e.isPinned), isTrue);
      expect(
        all.where((e) => !e.isPinned).length,
        DatabaseService.maxClipboardUnpinnedEntries,
      );
    });
  });

  group('SyncService TFLite reachability & cache invalidation', () {
    test('uses ML predictions for partial words and clears cache on import',
        () async {
      final db = DatabaseService(
        factory: databaseFactoryFfi,
        dbPath: inMemoryDatabasePath,
      );
      final engine = OfflinePredictionEngine(db);
      final ml = _FakeMlService();
      final sync = SyncService(
        dbService: db,
        offlineEngine: engine,
        mlService: ml,
      );

      final first = await sync.getPredictions('ગુ', numSuggestions: 3);
      expect(ml.calls, 1);
      expect(first.first.word, 'ગુજરાતી_ML');

      // Cache hit does not re-invoke ML
      await sync.getPredictions('ગુ', numSuggestions: 3);
      expect(ml.calls, 1);

      // Learning invalidates cache
      await sync.importTextForLearning('ગુજરાતી ભાષા');
      await sync.getPredictions('ગુ', numSuggestions: 3);
      expect(ml.calls, 2);

      sync.dispose();
      await db.close();
    });
  });

  group('KeyboardProvider prefs, selection clamp, and IME bridge', () {
    test('restores false (0) boolean preferences on init', () async {
      final db = DatabaseService(
        factory: databaseFactoryFfi,
        dbPath: inMemoryDatabasePath,
      );
      await db.setPreference('show_number_row', '0');
      await db.setPreference('show_action_toolbar', '0');
      await db.setPreference('show_suggestion_bar', '0');
      await db.setPreference('show_arrow_keys', '1');

      final provider = KeyboardProvider(dbService: db);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(provider.showNumberRow, isFalse);
      expect(provider.showActionToolbar, isFalse);
      expect(provider.showSuggestionBar, isFalse);
      expect(provider.showArrowKeys, isTrue);

      provider.dispose();
      await db.close();
    });

    test('IME deleteWord and acceptSuggestion send batched deleteBackward',
        () async {
      final db = DatabaseService(
        factory: databaseFactoryFfi,
        dbPath: inMemoryDatabasePath,
      );
      final calls = <MethodCall>[];
      const channel = MethodChannel('com.gujarati.keyboard/ime');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            return null;
          });

      final provider = KeyboardProvider(
        dbService: db,
        imeMode: true,
        enablePredictions: false,
      );

      // Seed IME context via channel callback
      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
            channel.name,
            const StandardMethodCodec().encodeMethodCall(
              const MethodCall('updateContext', 'ગુજરાત રા'),
            ),
            (_) {},
          );

      calls.clear();
      provider.acceptSuggestion(PredictionSuggestion(word: 'રાજ્ય'));
      expect(calls[0].method, 'deleteBackward');
      expect(calls[0].arguments, {'count': 2, 'inCodePoints': true});
      expect(calls[1].method, 'insertText');
      expect(calls[1].arguments, {'text': 'રાજ્ય '});

      calls.clear();
      provider.deleteWord();
      expect(calls.length, 1);
      expect(calls[0].method, 'deleteBackward');
      expect(calls[0].arguments, {
        'count': 6,
        'inCodePoints': true,
      }); // 'રાજ્ય' (5) + trailing space (1)
      expect(provider.currentText, 'ગુજરાત ');

      // Let fire-and-forget DB writes (recordWordUsage, saveHistory, recordBigram) finish before closing DB.
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final history = await db.getRecentHistory(limit: 5);
      expect(history.map((h) => h.text), contains('રાજ્ય'));

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      provider.dispose();
      await db.close();
    });
  });

  group('Model round-trips', () {
    test('TrainingImportEntry fromMap round-trip', () {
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

    test('TypingHistoryEntry & ClipboardHistoryEntry round-trips', () {
      final entry = TypingHistoryEntry(
        id: 1,
        text: 'ગુજરાતી',
        prediction: 'ભાષા',
      );
      final restored = TypingHistoryEntry.fromMap(entry.toMap());
      expect(restored.text, entry.text);
      expect(restored.prediction, entry.prediction);

      final clip = ClipboardHistoryEntry.fromMap({
        'id': 1,
        'text': 'clipboard content',
        'is_pinned': 1,
        'timestamp': '2024-01-01T00:00:00.000',
      });
      expect(clip.text, 'clipboard content');
      expect(clip.isPinned, isTrue);
    });
  });
}
