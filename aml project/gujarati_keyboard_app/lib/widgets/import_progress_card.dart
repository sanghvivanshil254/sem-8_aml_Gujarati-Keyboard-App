import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../providers/keyboard_provider.dart';
import '../services/training_file_picker_service.dart';

/// Shared TXT training-file picker + validation + import snackbar flow.
Future<bool> pickAndImportTxtFile(
  BuildContext context,
  KeyboardProvider provider,
  TrainingFilePickerService picker,
) async {
  final picked = await picker.pickTxtFile();
  if (picked == null || !context.mounted) return false;

  final validationError = provider.fileImportService.validateTxtFile(
    fileName: picked.fileName,
    fileSizeBytes: picked.sizeBytes,
  );
  if (validationError != null) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(validationError)));
    return false;
  }

  final result = kIsWeb || picked.path == null
      ? await provider.importTxtBytes(
          picked.bytes ?? Uint8List(0),
          picked.fileName,
        )
      : await provider.importFile(picked.path!);

  if (!context.mounted) return result.success;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        result.success
            ? result.wasChunked
                  ? '${picked.fileName} ના ${result.totalChunks} ભાગમાંથી ${result.wordsImported} શબ્દો ટ્રેનિંગમાં ઉમેરાયા'
                  : '${picked.fileName} માંથી ${result.wordsImported} શબ્દો ટ્રેનિંગમાં ઉમેરાયા'
            : (result.error ?? 'ઇમ્પોર્ટ નિષ્ફળ'),
      ),
    ),
  );
  return result.success;
}

/// Shared progress card used by both TextEditorScreen and HistoryScreen.
class ImportProgressCard extends StatelessWidget {
  final KeyboardProvider provider;
  final int? maxVisibleChunks;

  const ImportProgressCard({
    super.key,
    required this.provider,
    this.maxVisibleChunks,
  });

  @override
  Widget build(BuildContext context) {
    final chunks = maxVisibleChunks != null
        ? provider.importChunks.take(maxVisibleChunks!)
        : provider.importChunks;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1E),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF2C2C2E)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  provider.importProgressFileName ?? 'TXT ઇમ્પોર્ટ',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '${provider.importProgressPercent}%',
                style: const TextStyle(
                  color: Color(0xFF0A84FF),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: provider.importProgress,
              minHeight: 8,
              backgroundColor: const Color(0xFF2C2C2E),
              color: const Color(0xFF0A84FF),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            provider.importIsChunked
                ? '${provider.importProgressStatus ?? ''} · 5 MB ચંક્સમાં ઇમ્પોર્ટ થઈ રહ્યું છે'
                : (provider.importProgressStatus ?? 'ઇમ્પોર્ટ ચાલી રહ્યું છે'),
            style: const TextStyle(color: Color(0xFF8E8E93), fontSize: 12),
          ),
          if (chunks.isNotEmpty) ...[
            const SizedBox(height: 12),
            ...chunks.map(_buildChunkTile),
          ],
        ],
      ),
    );
  }

  Widget _buildChunkTile(ImportChunkViewState chunk) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: chunk.isActive
            ? const Color(0xFF20243A)
            : const Color(0xFF151518),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: chunk.isCompleted
              ? const Color(0xFF34C759)
              : (chunk.isActive
                    ? const Color(0xFF0A84FF)
                    : const Color(0xFF2C2C2E)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  chunk.fileName,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${chunk.percent}%',
                style: const TextStyle(color: Color(0xFF8E8E93), fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: chunk.progress,
              minHeight: 6,
              backgroundColor: const Color(0xFF2C2C2E),
              color: chunk.isCompleted
                  ? const Color(0xFF34C759)
                  : const Color(0xFF0A84FF),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            chunk.status,
            style: const TextStyle(color: Color(0xFF8E8E93), fontSize: 12),
          ),
        ],
      ),
    );
  }
}
