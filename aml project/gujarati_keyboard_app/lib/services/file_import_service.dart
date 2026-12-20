// Gujarati Keyboard App - File Import Service
// =============================================
// Allows users to import text as additional training data
// to improve the offline prediction engine.
// Works on all platforms (web, desktop, mobile).

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as path;
import 'database_service.dart';
import 'sync_service.dart';
import 'file_reader_native.dart'
    if (dart.library.html) 'file_reader_web.dart'
    as file_reader;

class FileImportResult {
  final int wordsImported;
  final int bigramsLearned;
  final String fileName;
  final bool success;
  final String? error;
  final int totalChunks;
  final bool wasChunked;

  FileImportResult({
    required this.wordsImported,
    required this.bigramsLearned,
    required this.fileName,
    this.success = true,
    this.error,
    this.totalChunks = 1,
    this.wasChunked = false,
  });
}

class FileImportProgress {
  final String fileName;
  final double progress;
  final int processedBytes;
  final int totalBytes;
  final int completedChunks;
  final int totalChunks;
  final bool isChunked;
  final int currentChunkIndex;
  final String currentChunkFileName;
  final double currentChunkProgress;
  final List<String> chunkFileNames;

  const FileImportProgress({
    required this.fileName,
    required this.progress,
    required this.processedBytes,
    required this.totalBytes,
    required this.completedChunks,
    required this.totalChunks,
    required this.isChunked,
    required this.currentChunkIndex,
    required this.currentChunkFileName,
    required this.currentChunkProgress,
    required this.chunkFileNames,
  });

  int get percent => (progress * 100).clamp(0, 100).round();

  String get statusText {
    if (isChunked) {
      return 'ભાગ $completedChunks / $totalChunks';
    }
    return 'ઇમ્પોર્ટ ચાલી રહ્યું છે';
  }
}

typedef ImportProgressCallback = void Function(FileImportProgress progress);

String _sanitizeGujaratiTextIsolate(String text) {
  final buffer = StringBuffer();
  var lastWasSpace = false;
  for (final rune in text.runes) {
    if ((rune >= 0x0A80 && rune <= 0x0AFF) || // Gujarati Unicode block
        (rune >= 0x0AE6 && rune <= 0x0AEF) || // Gujarati digits
        rune == 0x0964 || // Devanagari danda ।
        rune == 0x002C || // ,
        rune == 0x002E || // .
        rune == 0x003F || // ?
        rune == 0x0021) {
      buffer.writeCharCode(rune);
      lastWasSpace = false;
    } else if (rune == 0x20 || rune == 0x0A || rune == 0x0D || rune == 0x09) {
      if (!lastWasSpace) {
        buffer.write(' ');
        lastWasSpace = true;
      }
    }
  }
  return buffer.toString().trim();
}

class _PreparedImportChunk {
  final String fileName;
  final String text;
  final int byteSize;
  final int chunkIndex;

  const _PreparedImportChunk({
    required this.fileName,
    required this.text,
    required this.byteSize,
    required this.chunkIndex,
  });
}

class FileImportService {
  static const int maxTxtFileSizeBytes = 50 * 1024 * 1024;
  static const int chunkSizeBytes = 5 * 1024 * 1024;

  final SyncService _syncService;
  final DatabaseService _dbService;

  FileImportService(this._syncService, this._dbService);

  /// Import a text file from the given path.
  /// On web this always fails gracefully since file paths aren't accessible.
  Future<FileImportResult> importFromFile(
    String filePath, {
    ImportProgressCallback? onProgress,
  }) async {
    final fileName = path.basename(filePath);

    // On web, direct file system access is not available
    if (kIsWeb) {
      return FileImportResult(
        wordsImported: 0,
        bigramsLearned: 0,
        fileName: fileName,
        success: false,
        error: 'વેબ પર ફાઈલ પાથ ઍક્સેસ ઉપલબ્ધ નથી – ટેક્સ્ટ પેસ્ટ કરો',
      );
    }

    // On non-web platforms, read the file content
    try {
      final size = await file_reader.getFileSize(filePath);
      final validationError = validateTxtFile(
        fileName: fileName,
        fileSizeBytes: size,
      );
      if (validationError != null) {
        return FileImportResult(
          wordsImported: 0,
          bigramsLearned: 0,
          fileName: fileName,
          success: false,
          error: validationError,
        );
      }

      final lineStream = await file_reader.openTextLineStream(filePath);
      if (lineStream != null) {
        return await _importFromLineStream(
          lineStream,
          fileName: fileName,
          totalFileBytes: size ?? 0,
          onProgress: onProgress,
        );
      }

      final bytes = await _readFileBytes(filePath);
      if (bytes == null) {
        return FileImportResult(
          wordsImported: 0,
          bigramsLearned: 0,
          fileName: fileName,
          success: false,
          error: 'ફાઈલ મળી નથી / વાંચી શકાઈ નથી',
        );
      }
      return await importFromBytes(bytes, fileName, onProgress);
    } catch (e) {
      debugPrint('File import error: $e');
      return FileImportResult(
        wordsImported: 0,
        bigramsLearned: 0,
        fileName: fileName,
        success: false,
        error: 'ફાઈલ વાંચવામાં ભૂલ: $e',
      );
    }
  }

  Future<FileImportResult> importFromBytes(
    Uint8List bytes,
    String fileName, [
    ImportProgressCallback? onProgress,
  ]) async {
    final validationError = validateTxtFile(
      fileName: fileName,
      fileSizeBytes: bytes.length,
    );
    if (validationError != null) {
      return FileImportResult(
        wordsImported: 0,
        bigramsLearned: 0,
        fileName: fileName,
        success: false,
        error: validationError,
      );
    }

    try {
      final content = _decodeTextBytes(bytes);
      return await importFromText(content, fileName, onProgress);
    } catch (e) {
      return FileImportResult(
        wordsImported: 0,
        bigramsLearned: 0,
        fileName: fileName,
        success: false,
        error: 'ફાઈલ વાંચવામાં ભૂલ: $e',
      );
    }
  }

  Future<FileImportResult> _importFromLineStream(
    Stream<String> lineStream, {
    required String fileName,
    required int totalFileBytes,
    ImportProgressCallback? onProgress,
  }) async {
    final buffer = StringBuffer();
    var chunkBytes = 0;
    var processedBytes = 0;
    var chunkIndex = 0;
    var totalWords = 0;
    var totalBigrams = 0;
    final chunkFileNames = <String>[];

    Future<void> flushChunk() async {
      final chunkText = buffer.toString().trim();
      buffer.clear();
      final bytesInChunk = chunkBytes;
      chunkBytes = 0;
      if (chunkText.isEmpty) return;

      chunkIndex++;
      final ext = path.extension(fileName);
      final stem = ext.isEmpty
          ? fileName
          : fileName.substring(0, fileName.length - ext.length);
      final chunkName = '$stem (ભાગ $chunkIndex)$ext';
      chunkFileNames.add(chunkName);
      final wordCount = await _syncService.importTrainingTextForLearning(
        chunkText,
      );
      final words = chunkText
          .split(RegExp(r'\s+'))
          .where((w) => w.isNotEmpty)
          .length;
      final bigramCount = words > 1 ? words - 1 : 0;

      try {
        await saveTrainingData(
          chunkText,
          chunkName,
          wordsImported: wordCount,
          bigramsLearned: bigramCount,
        );
      } catch (e) {
        debugPrint('Could not save streamed training chunk: $e');
      }

      totalWords += wordCount;
      totalBigrams += bigramCount;
      processedBytes += bytesInChunk;

      final progress = totalFileBytes > 0
          ? (processedBytes / totalFileBytes).clamp(0.0, 1.0)
          : 1.0;
      onProgress?.call(
        FileImportProgress(
          fileName: fileName,
          progress: progress,
          processedBytes: processedBytes,
          totalBytes: totalFileBytes,
          completedChunks: chunkIndex,
          totalChunks: chunkIndex,
          isChunked: chunkIndex > 1,
          currentChunkIndex: chunkIndex,
          currentChunkFileName: chunkName,
          currentChunkProgress: 1,
          chunkFileNames: List<String>.unmodifiable(chunkFileNames),
        ),
      );
    }

    await for (final line in lineStream) {
      final cleanedLine = _sanitizeGujaratiTextIsolate(line);
      if (cleanedLine.isEmpty) continue;
      final lineBytes = utf8.encode(cleanedLine).length + 1;
      if (chunkBytes > 0 && chunkBytes + lineBytes > chunkSizeBytes) {
        await flushChunk();
      }
      if (buffer.isNotEmpty) buffer.write(' ');
      buffer.write(cleanedLine);
      chunkBytes += lineBytes;
    }
    await flushChunk();

    if (totalWords == 0) {
      return FileImportResult(
        wordsImported: 0,
        bigramsLearned: 0,
        fileName: fileName,
        success: false,
        error: 'કોઈ ગુજરાતી ટેક્સ્ટ મળ્યો નથી',
      );
    }

    return FileImportResult(
      wordsImported: totalWords,
      bigramsLearned: totalBigrams,
      fileName: fileName,
      totalChunks: chunkIndex,
      wasChunked: chunkIndex > 1,
    );
  }

  Future<Uint8List?> _readFileBytes(String path) async {
    try {
      return await file_reader.readFileBytes(path);
    } catch (_) {
      return null;
    }
  }

  String? validateTxtFile({
    required String fileName,
    required int? fileSizeBytes,
  }) {
    final normalizedName = fileName.trim();
    if (normalizedName.isEmpty) {
      return 'ફાઈલનું નામ માન્ય નથી';
    }

    if (path.extension(normalizedName).toLowerCase() != '.txt') {
      return 'ફક્ત .txt ફાઈલ ટ્રેનિંગ માટે સપોર્ટેડ છે';
    }

    if (fileSizeBytes == null || fileSizeBytes <= 0) {
      return 'ફાઈલ ખાલી છે અથવા તેનો કદ વાંચી શકાયો નથી';
    }

    if (fileSizeBytes > maxTxtFileSizeBytes) {
      return '50 MB કરતાં નાની .txt ફાઈલ પસંદ કરો';
    }

    return null;
  }

  String _decodeTextBytes(Uint8List bytes) {
    try {
      return utf8.decode(bytes);
    } on FormatException {
      return latin1.decode(bytes, allowInvalid: true);
    }
  }

  /// Import from raw text content.
  Future<FileImportResult> importFromText(
    String text, [
    String fileName = 'text',
    ImportProgressCallback? onProgress,
  ]) async {
    try {
      // Offload large text sanitization so multi-MB files don't stall the UI isolate.
      final cleaned = text.length > 50000
          ? await compute(_sanitizeGujaratiTextIsolate, text)
          : _sanitizeGujaratiTextIsolate(text);
      if (cleaned.isEmpty) {
        return FileImportResult(
          wordsImported: 0,
          bigramsLearned: 0,
          fileName: fileName,
          success: false,
          error: 'કોઈ ગુજરાતી ટેક્સ્ટ મળ્યો નથી',
        );
      }

      final chunks = _prepareChunks(cleaned, fileName);
      final totalBytes = chunks.fold<int>(
        0,
        (sum, chunk) => sum + chunk.byteSize,
      );
      final totalChunks = chunks.length;
      final isChunked = totalChunks > 1;
      final chunkFileNames = chunks
          .map((chunk) => chunk.fileName)
          .toList(growable: false);

      onProgress?.call(
        FileImportProgress(
          fileName: fileName,
          progress: 0,
          processedBytes: 0,
          totalBytes: totalBytes,
          completedChunks: 0,
          totalChunks: totalChunks,
          isChunked: isChunked,
          currentChunkIndex: 1,
          currentChunkFileName: chunkFileNames.first,
          currentChunkProgress: 0,
          chunkFileNames: chunkFileNames,
        ),
      );

      var totalWords = 0;
      var totalBigrams = 0;
      var processedBytes = 0;

      for (var index = 0; index < chunks.length; index++) {
        final chunk = chunks[index];
        final wordCount = await _syncService.importTrainingTextForLearning(
          chunk.text,
        );

        final words = chunk.text
            .split(RegExp(r'\s+'))
            .where((w) => w.isNotEmpty)
            .toList();
        final bigramCount = words.length > 1 ? words.length - 1 : 0;

        try {
          await saveTrainingData(
            chunk.text,
            chunk.fileName,
            wordsImported: wordCount,
            bigramsLearned: bigramCount,
          );
        } catch (e) {
          debugPrint('Could not save training file chunk: $e');
        }

        totalWords += wordCount;
        totalBigrams += bigramCount;
        processedBytes += chunk.byteSize;

        onProgress?.call(
          FileImportProgress(
            fileName: fileName,
            progress: totalBytes == 0 ? 1 : processedBytes / totalBytes,
            processedBytes: processedBytes,
            totalBytes: totalBytes,
            completedChunks: index + 1,
            totalChunks: totalChunks,
            isChunked: isChunked,
            currentChunkIndex: chunk.chunkIndex,
            currentChunkFileName: chunk.fileName,
            currentChunkProgress: 1,
            chunkFileNames: chunkFileNames,
          ),
        );
      }

      return FileImportResult(
        wordsImported: totalWords,
        bigramsLearned: totalBigrams,
        fileName: fileName,
        totalChunks: totalChunks,
        wasChunked: isChunked,
      );
    } catch (e) {
      return FileImportResult(
        wordsImported: 0,
        bigramsLearned: 0,
        fileName: fileName,
        success: false,
        error: 'ઇમ્પોર્ટ ભૂલ: $e',
      );
    }
  }

  List<_PreparedImportChunk> _prepareChunks(
    String cleanedText,
    String fileName,
  ) {
    final cleanedBytes = utf8.encode(cleanedText).length;
    if (cleanedBytes <= chunkSizeBytes) {
      return [
        _PreparedImportChunk(
          fileName: fileName,
          text: cleanedText,
          byteSize: cleanedBytes,
          chunkIndex: 1,
        ),
      ];
    }

    final chunks = <String>[];
    final currentWords = <String>[];
    var currentBytes = 0;

    for (final word in cleanedText.split(RegExp(r'\s+'))) {
      if (word.isEmpty) continue;
      final segments = _splitOversizedToken(word);
      for (final segment in segments) {
        final segmentBytes = utf8.encode(segment).length;
        final separatorBytes = currentWords.isEmpty ? 0 : 1;
        if (currentWords.isNotEmpty &&
            currentBytes + separatorBytes + segmentBytes > chunkSizeBytes) {
          chunks.add(currentWords.join(' '));
          currentWords
            ..clear()
            ..add(segment);
          currentBytes = segmentBytes;
          continue;
        }

        if (separatorBytes == 1) {
          currentBytes += 1;
        }
        currentWords.add(segment);
        currentBytes += segmentBytes;
      }
    }

    if (currentWords.isNotEmpty) {
      chunks.add(currentWords.join(' '));
    }

    return List<_PreparedImportChunk>.generate(chunks.length, (index) {
      final chunkText = chunks[index];
      final totalChunks = chunks.length;
      return _PreparedImportChunk(
        fileName: _chunkFileName(fileName, index + 1, totalChunks),
        text: chunkText,
        byteSize: utf8.encode(chunkText).length,
        chunkIndex: index + 1,
      );
    });
  }

  List<String> _splitOversizedToken(String token) {
    final tokenBytes = utf8.encode(token).length;
    if (tokenBytes <= chunkSizeBytes) {
      return [token];
    }

    final parts = <String>[];
    final runes = <int>[];
    var currentBytes = 0;

    for (final rune in token.runes) {
      final char = String.fromCharCode(rune);
      final runeBytes = utf8.encode(char).length;
      if (runes.isNotEmpty && currentBytes + runeBytes > chunkSizeBytes) {
        parts.add(String.fromCharCodes(runes));
        runes
          ..clear()
          ..add(rune);
        currentBytes = runeBytes;
        continue;
      }

      runes.add(rune);
      currentBytes += runeBytes;
    }

    if (runes.isNotEmpty) {
      parts.add(String.fromCharCodes(runes));
    }

    return parts;
  }

  String _chunkFileName(String fileName, int index, int totalChunks) {
    if (totalChunks <= 1) return fileName;
    final extension = path.extension(fileName);
    final stem = extension.isEmpty
        ? fileName
        : fileName.substring(0, fileName.length - extension.length);
    return '$stem (ભાગ $index/$totalChunks)$extension';
  }

  /// Clean text: keep only Gujarati characters, spaces, and basic punctuation.
  String sanitizeGujaratiText(String text) =>
      _sanitizeGujaratiTextIsolate(text);

  /// Save imported text (no-op on web, logged on other platforms).
  Future<void> saveTrainingData(
    String text,
    String fileName, {
    int wordsImported = 0,
    int bigramsLearned = 0,
  }) async {
    await _dbService.saveTrainingImport(
      fileName: fileName,
      cleanedText: text,
      wordsImported: wordsImported,
      bigramsLearned: bigramsLearned,
    );
    debugPrint('Training data "$fileName" recorded in database.');
  }

  /// List saved training data import records from the database.
  Future<List<TrainingImportEntry>> listTrainingImports() async {
    return _dbService.getTrainingImportsPreview(limit: 120, previewChars: 800);
  }

  /// Get the full training text for a specific import by ID.
  Future<String> getTrainingImportText(int id) async {
    final entry = await _dbService.getTrainingImportById(id);
    return entry?.cleanedText ?? '';
  }

  /// Delete a training import record.
  Future<void> deleteTrainingImport(int id) async {
    await _dbService.deleteTrainingImport(id);
    await rebuildImportedLearning();
  }

  /// Clear all training import records.
  Future<void> clearTrainingImports() async {
    await _dbService.clearTrainingImports();
    await _dbService.clearImportedLearningData();
    _syncService.clearCache();
  }

  /// Update an existing saved training data entry and rebuild imported learning.
  Future<FileImportResult> updateTrainingImport({
    required int id,
    required String fileName,
    required String text,
  }) async {
    final cleaned = sanitizeGujaratiText(text);
    if (cleaned.isEmpty) {
      return FileImportResult(
        wordsImported: 0,
        bigramsLearned: 0,
        fileName: fileName,
        success: false,
        error: 'કોઈ ગુજરાતી ટેક્સ્ટ મળ્યો નથી',
      );
    }

    final words = cleaned
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    final bigramCount = words.length > 1 ? words.length - 1 : 0;

    await _dbService.updateTrainingImport(
      id: id,
      fileName: fileName,
      cleanedText: cleaned,
      wordsImported: words.length,
      bigramsLearned: bigramCount,
    );
    await rebuildImportedLearning();

    return FileImportResult(
      wordsImported: words.length,
      bigramsLearned: bigramCount,
      fileName: fileName,
    );
  }

  /// Rebuild imported-learning keys one record at a time to bound peak memory.
  Future<void> rebuildImportedLearning() async {
    await _dbService.clearImportedLearningData();
    final ids = await _dbService.getTrainingImportIds(limit: 1000);
    for (final id in ids) {
      final entry = await _dbService.getTrainingImportById(id);
      if (entry == null || entry.cleanedText.trim().isEmpty) continue;
      await _syncService.importTrainingTextForLearning(entry.cleanedText);
    }
    _syncService.clearCache();
  }
}
