// Gujarati Keyboard App - Database Service (SQLite)
// ==================================================
// Stores user typing history locally on the device using SQLite.
// Provides offline data persistence without cloud storage.

import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class TypingHistoryEntry {
  final int? id;
  final String text;
  final String? prediction;
  final DateTime timestamp;

  TypingHistoryEntry({
    this.id,
    required this.text,
    this.prediction,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'text': text,
      'prediction': prediction,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  factory TypingHistoryEntry.fromMap(Map<String, dynamic> map) {
    return TypingHistoryEntry(
      id: map['id'] as int?,
      text: map['text'] as String,
      prediction: map['prediction'] as String?,
      timestamp: DateTime.parse(map['timestamp'] as String),
    );
  }
}

class WordFrequency {
  final String word;
  final int frequency;

  WordFrequency({required this.word, required this.frequency});
}

class ClipboardHistoryEntry {
  final int? id;
  final String text;
  final bool isPinned;
  final DateTime timestamp;

  ClipboardHistoryEntry({
    this.id,
    required this.text,
    this.isPinned = false,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'text': text,
      'is_pinned': isPinned ? 1 : 0,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  factory ClipboardHistoryEntry.fromMap(Map<String, dynamic> map) {
    return ClipboardHistoryEntry(
      id: map['id'] as int?,
      text: map['text'] as String,
      isPinned: (map['is_pinned'] as int?) == 1,
      timestamp: DateTime.parse(map['timestamp'] as String),
    );
  }
}

class TrainingImportEntry {
  final int? id;
  final String fileName;
  final String cleanedText;
  final int wordsImported;
  final int bigramsLearned;
  final DateTime importedAt;

  TrainingImportEntry({
    this.id,
    required this.fileName,
    required this.cleanedText,
    required this.wordsImported,
    required this.bigramsLearned,
    required this.importedAt,
  });

  factory TrainingImportEntry.fromMap(Map<String, dynamic> map) {
    return TrainingImportEntry(
      id: map['id'] as int?,
      fileName: map['file_name'] as String,
      cleanedText: (map['cleaned_text'] as String?) ?? '',
      wordsImported: map['words_imported'] as int,
      bigramsLearned: map['bigrams_learned'] as int,
      importedAt: DateTime.parse(map['imported_at'] as String),
    );
  }
}

class DatabaseService {
  // NOT static – each provider/engine gets its own DB connection to avoid
  // cross-engine sharing (IME engine vs main app engine).
  Database? _database;
  final DatabaseFactory? _factoryOverride;
  final String? _dbPathOverride;
  static const String _dbName = 'gujarati_keyboard.db';
  static const int _dbVersion = 4;
  static const int maxClipboardUnpinnedEntries = 100;

  DatabaseService({DatabaseFactory? factory, String? dbPath})
    : _factoryOverride = factory,
      _dbPathOverride = dbPath;

  /// Get or create the database instance.
  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final factory = _factoryOverride ?? databaseFactory;
    final path =
        _dbPathOverride ?? join(await factory.getDatabasesPath(), _dbName);

    return factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: _dbVersion,
        onConfigure: _onConfigure,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      ),
    );
  }

  Future<void> _onConfigure(Database db) async {
    // WAL + busy_timeout prevent SQLITE_BUSY when main app and IME write concurrently.
    try {
      await db.rawQuery('PRAGMA journal_mode=WAL');
      await db.rawQuery('PRAGMA busy_timeout=3000');
    } catch (_) {}
  }

  Future<bool> _tableExists(Database db, String tableName) async {
    final result = await db.query(
      'sqlite_master',
      columns: ['name'],
      where: 'type = ? AND name = ?',
      whereArgs: ['table', tableName],
      limit: 1,
    );
    return result.isNotEmpty;
  }

  Future<bool> _columnExists(
    Database db,
    String tableName,
    String columnName,
  ) async {
    if (!await _tableExists(db, tableName)) {
      return false;
    }

    final columns = await db.rawQuery('PRAGMA table_info($tableName)');
    return columns.any((column) => column['name'] == columnName);
  }

  Future<void> _ensureClipboardHistorySchema(Database db) async {
    if (!await _tableExists(db, 'clipboard_history')) {
      await db.execute('''
        CREATE TABLE clipboard_history (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          text TEXT NOT NULL,
          is_pinned INTEGER NOT NULL DEFAULT 0,
          timestamp TEXT NOT NULL
        )
      ''');
    } else if (!await _columnExists(db, 'clipboard_history', 'is_pinned')) {
      await db.execute(
        'ALTER TABLE clipboard_history ADD COLUMN is_pinned INTEGER NOT NULL DEFAULT 0',
      );
    }

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_clipboard_timestamp ON clipboard_history(timestamp DESC)',
    );
  }

  Future<void> _ensureTrainingImportsSchema(Database db) async {
    if (!await _tableExists(db, 'training_imports')) {
      await db.execute('''
        CREATE TABLE training_imports (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          file_name TEXT NOT NULL,
          cleaned_text TEXT NOT NULL DEFAULT '',
          words_imported INTEGER NOT NULL DEFAULT 0,
          bigrams_learned INTEGER NOT NULL DEFAULT 0,
          imported_at TEXT NOT NULL
        )
      ''');
    } else if (!await _columnExists(db, 'training_imports', 'cleaned_text')) {
      await db.execute(
        "ALTER TABLE training_imports ADD COLUMN cleaned_text TEXT NOT NULL DEFAULT ''",
      );
    }

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_training_imports_date ON training_imports(imported_at DESC)',
    );
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _ensureClipboardHistorySchema(db);
    }
    if (oldVersion < 4) {
      await _ensureTrainingImportsSchema(db);
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    // Table for typing history
    await db.execute('''
      CREATE TABLE typing_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        text TEXT NOT NULL,
        prediction TEXT,
        timestamp TEXT NOT NULL
      )
    ''');

    // Table for word frequency tracking (for local prediction enhancement)
    await db.execute('''
      CREATE TABLE word_frequency (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        word TEXT NOT NULL UNIQUE,
        frequency INTEGER NOT NULL DEFAULT 1,
        last_used TEXT NOT NULL
      )
    ''');

    // Table for user preferences
    await db.execute('''
      CREATE TABLE preferences (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    // Table for clipboard history
    await db.execute('''
      CREATE TABLE clipboard_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        text TEXT NOT NULL,
        is_pinned INTEGER NOT NULL DEFAULT 0,
        timestamp TEXT NOT NULL
      )
    ''');

    // Table for training data import metadata
    await db.execute('''
      CREATE TABLE training_imports (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        file_name TEXT NOT NULL,
        cleaned_text TEXT NOT NULL DEFAULT '',
        words_imported INTEGER NOT NULL DEFAULT 0,
        bigrams_learned INTEGER NOT NULL DEFAULT 0,
        imported_at TEXT NOT NULL
      )
    ''');

    // Create index for faster word lookups
    await db.execute('CREATE INDEX idx_word_frequency ON word_frequency(word)');
    await db.execute(
      'CREATE INDEX idx_word_freq_count ON word_frequency(frequency DESC)',
    );
    await db.execute(
      'CREATE INDEX idx_clipboard_timestamp ON clipboard_history(timestamp DESC)',
    );
    await db.execute(
      'CREATE INDEX idx_training_imports_date ON training_imports(imported_at DESC)',
    );
  }

  // ─── Typing History ──────────────────────────────────────────

  /// Save a typing history entry.
  Future<int> saveHistory(TypingHistoryEntry entry) async {
    final db = await database;
    return db.insert('typing_history', entry.toMap());
  }

  /// Get recent typing history.
  Future<List<TypingHistoryEntry>> getRecentHistory({int limit = 50}) async {
    final db = await database;
    final maps = await db.query(
      'typing_history',
      orderBy: 'timestamp DESC',
      limit: limit,
    );
    return maps.map((m) => TypingHistoryEntry.fromMap(m)).toList();
  }

  /// Clear all typing history.
  Future<int> clearHistory() async {
    final db = await database;
    return db.delete('typing_history');
  }

  // ─── Word Frequency ──────────────────────────────────────────

  /// Record a word usage (insert or increment frequency).
  Future<void> recordWordUsage(String word) async {
    if (word.trim().isEmpty) return;
    await incrementFrequencyKey(word.trim());
  }

  /// Increment a frequency row for an exact stored key.
  Future<void> incrementFrequencyKey(String key) async {
    final trimmed = key.trim();
    if (trimmed.isEmpty) return;
    final db = await database;
    await db.rawInsert(
      'INSERT INTO word_frequency(word, frequency, last_used) VALUES(?, 1, ?) '
      'ON CONFLICT(word) DO UPDATE SET frequency = frequency + 1, last_used = excluded.last_used',
      [trimmed, DateTime.now().toIso8601String()],
    );
  }

  /// Batch increment exact stored keys in a single transaction.
  Future<void> incrementFrequencyKeys(Map<String, int> frequencies) async {
    if (frequencies.isEmpty) return;
    final db = await database;
    final now = DateTime.now().toIso8601String();

    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final entry in frequencies.entries) {
        final key = entry.key.trim();
        final amount = entry.value;
        if (key.isEmpty || amount <= 0) continue;
        batch.rawInsert(
          'INSERT INTO word_frequency(word, frequency, last_used) VALUES(?, ?, ?) '
          'ON CONFLICT(word) DO UPDATE SET frequency = frequency + excluded.frequency, last_used = excluded.last_used',
          [key, amount, now],
        );
      }
      await batch.commit(noResult: true);
    });
  }

  /// Get top frequent user words (excludes internal `_bg_`/`_tdw_`/`_tdbg_` keys).
  Future<List<WordFrequency>> getTopWords({int limit = 20}) async {
    final db = await database;
    final maps = await db.query(
      'word_frequency',
      where: r"word NOT LIKE '\_%' ESCAPE '\'",
      orderBy: 'frequency DESC',
      limit: limit,
    );
    return maps
        .map(
          (m) => WordFrequency(
            word: m['word'] as String,
            frequency: m['frequency'] as int,
          ),
        )
        .toList();
  }

  /// Get words matching a prefix (for local suggestions).
  Future<List<WordFrequency>> getWordsWithPrefix(
    String prefix, {
    int limit = 5,
    bool excludeInternal = true,
  }) async {
    final trimmed = prefix.trim();
    if (trimmed.isEmpty) return [];
    final db = await database;
    final where = excludeInternal
        ? r"word NOT LIKE '\_%' ESCAPE '\' AND substr(word, 1, ?) = ?"
        : 'substr(word, 1, ?) = ?';
    final maps = await db.query(
      'word_frequency',
      where: where,
      whereArgs: [trimmed.length, trimmed],
      orderBy: 'frequency DESC',
      limit: limit,
    );
    return maps
        .map(
          (m) => WordFrequency(
            word: m['word'] as String,
            frequency: m['frequency'] as int,
          ),
        )
        .toList();
  }

  /// Get imported training words matching a visible Gujarati prefix.
  Future<List<WordFrequency>> getImportedWordsWithPrefix(
    String prefix, {
    int limit = 5,
  }) async {
    if (prefix.trim().isEmpty) return [];
    final db = await database;
    final maps = await db.query(
      'word_frequency',
      where: "substr(word, 1, 5) = '_tdw_' AND substr(word, 6, ?) = ?",
      whereArgs: [prefix.trim().length, prefix.trim()],
      orderBy: 'frequency DESC',
      limit: limit,
    );
    return maps
        .map(
          (m) => WordFrequency(
            word: (m['word'] as String).replaceFirst('_tdw_', ''),
            frequency: m['frequency'] as int,
          ),
        )
        .toList();
  }

  /// Get top imported training words stripped of the internal prefix.
  Future<List<WordFrequency>> getTopImportedWords({int limit = 20}) async {
    final db = await database;
    final maps = await db.query(
      'word_frequency',
      where: "substr(word, 1, 5) = '_tdw_'",
      orderBy: 'frequency DESC',
      limit: limit,
    );
    return maps
        .map(
          (m) => WordFrequency(
            word: (m['word'] as String).replaceFirst('_tdw_', ''),
            frequency: m['frequency'] as int,
          ),
        )
        .toList();
  }

  /// Remove all imported-learning words and bigrams so they can be rebuilt.
  Future<void> clearImportedLearningData() async {
    final db = await database;
    await db.delete(
      'word_frequency',
      where: "substr(word, 1, 5) = '_tdw_' OR substr(word, 1, 6) = '_tdbg_'",
    );
  }

  // ─── Preferences ─────────────────────────────────────────────

  /// Save a preference.
  Future<void> setPreference(String key, String value) async {
    final db = await database;
    await db.insert('preferences', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Get a preference value.
  Future<String?> getPreference(String key) async {
    final db = await database;
    final maps = await db.query(
      'preferences',
      where: 'key = ?',
      whereArgs: [key],
    );
    if (maps.isEmpty) return null;
    return maps.first['value'] as String;
  }

  // ─── Clipboard History ───────────────────────────────────────

  /// Save text to clipboard history atomically and prune old unpinned items.
  Future<int> saveClipboardEntry(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return -1;
    final db = await database;
    final now = DateTime.now().toIso8601String();

    return db.transaction((txn) async {
      final existing = await txn.query(
        'clipboard_history',
        columns: ['id'],
        where: 'text = ?',
        whereArgs: [trimmed],
        limit: 1,
      );

      final int id;
      if (existing.isNotEmpty) {
        id = existing.first['id'] as int;
        await txn.update(
          'clipboard_history',
          {'timestamp': now},
          where: 'id = ?',
          whereArgs: [id],
        );
      } else {
        id = await txn.insert('clipboard_history', {
          'text': trimmed,
          'timestamp': now,
        });
      }

      // Keep unpinned clipboard history bounded.
      await txn.rawDelete(
        'DELETE FROM clipboard_history WHERE is_pinned = 0 AND id NOT IN ('
        'SELECT id FROM clipboard_history WHERE is_pinned = 0 ORDER BY timestamp DESC LIMIT ?'
        ')',
        [maxClipboardUnpinnedEntries],
      );
      return id;
    });
  }

  /// Get clipboard history entries.
  Future<List<ClipboardHistoryEntry>> getClipboardHistory({
    int limit = 50,
  }) async {
    final db = await database;
    // Pinned items first, then by timestamp
    final maps = await db.query(
      'clipboard_history',
      orderBy: 'is_pinned DESC, timestamp DESC',
      limit: limit,
    );
    return maps.map((m) => ClipboardHistoryEntry.fromMap(m)).toList();
  }

  /// Toggle pin status of a clipboard entry.
  Future<void> togglePinClipboardEntry(int id, bool isPinned) async {
    final db = await database;
    await db.update(
      'clipboard_history',
      {'is_pinned': isPinned ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Delete a specific clipboard entry.
  Future<int> deleteClipboardEntry(int id) async {
    final db = await database;
    return db.delete('clipboard_history', where: 'id = ?', whereArgs: [id]);
  }

  /// Clear all clipboard history.
  Future<int> clearClipboardHistory() async {
    final db = await database;
    return db.delete('clipboard_history');
  }

  // ─── Training Imports ────────────────────────────────────────

  /// Record a successful training data import.
  Future<int> saveTrainingImport({
    required String fileName,
    required String cleanedText,
    required int wordsImported,
    required int bigramsLearned,
  }) async {
    final db = await database;
    return db.insert('training_imports', {
      'file_name': fileName,
      'cleaned_text': cleanedText,
      'words_imported': wordsImported,
      'bigrams_learned': bigramsLearned,
      'imported_at': DateTime.now().toIso8601String(),
    });
  }

  /// Update a saved training import entry.
  Future<int> updateTrainingImport({
    required int id,
    required String fileName,
    required String cleanedText,
    required int wordsImported,
    required int bigramsLearned,
  }) async {
    final db = await database;
    return db.update(
      'training_imports',
      {
        'file_name': fileName,
        'cleaned_text': cleanedText,
        'words_imported': wordsImported,
        'bigrams_learned': bigramsLearned,
        'imported_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Get all training import records, newest first.
  Future<List<TrainingImportEntry>> getTrainingImports({
    int limit = 100,
  }) async {
    final db = await database;
    final maps = await db.query(
      'training_imports',
      orderBy: 'imported_at DESC',
      limit: limit,
    );
    return maps.map((m) => TrainingImportEntry.fromMap(m)).toList();
  }

  /// Get training imports with truncated text for lightweight list rendering.
  Future<List<TrainingImportEntry>> getTrainingImportsPreview({
    int limit = 100,
    int previewChars = 800,
  }) async {
    final db = await database;
    final maps = await db.rawQuery(
      'SELECT id, file_name, '
      'substr(cleaned_text, 1, ?) AS cleaned_text, '
      'words_imported, bigrams_learned, imported_at '
      'FROM training_imports '
      'ORDER BY imported_at DESC '
      'LIMIT ?',
      [previewChars, limit],
    );

    return maps.map((m) => TrainingImportEntry.fromMap(m)).toList();
  }

  /// Get all training import IDs, newest first (for streaming rebuilds).
  Future<List<int>> getTrainingImportIds({int limit = 1000}) async {
    final db = await database;
    final maps = await db.query(
      'training_imports',
      columns: ['id'],
      orderBy: 'imported_at DESC',
      limit: limit,
    );
    return maps.map((m) => m['id'] as int).toList(growable: false);
  }

  /// Get a single training import record by ID.
  Future<TrainingImportEntry?> getTrainingImportById(int id) async {
    final db = await database;
    final maps = await db.query(
      'training_imports',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return TrainingImportEntry.fromMap(maps.first);
  }

  /// Delete a specific training import record.
  Future<int> deleteTrainingImport(int id) async {
    final db = await database;
    return db.delete('training_imports', where: 'id = ?', whereArgs: [id]);
  }

  /// Clear all training import records.
  Future<int> clearTrainingImports() async {
    final db = await database;
    return db.delete('training_imports');
  }

  /// Close the database connection.
  Future<void> close() async {
    final db = await database;
    await db.close();
    _database = null;
  }
}
