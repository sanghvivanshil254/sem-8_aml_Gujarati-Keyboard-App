// Gujarati Keyboard App - History Screen
// ========================================
// Shows typing history, frequent words, and editable imported training data.

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/keyboard_provider.dart';
import '../services/database_service.dart';
import '../services/training_file_picker_service.dart';

class _TrainingImportChunkItem {
  final TrainingImportEntry entry;
  final int chunkIndex;
  final int totalChunks;
  final bool isChunked;

  const _TrainingImportChunkItem({
    required this.entry,
    required this.chunkIndex,
    required this.totalChunks,
    required this.isChunked,
  });

  int get sizeBytes => utf8.encode(entry.cleanedText).length;

  String get label => isChunked ? 'ભાગ $chunkIndex/$totalChunks' : 'સિંગલ ચંક';
}

class _TrainingImportGroup {
  final String sourceFileName;
  final List<_TrainingImportChunkItem> chunks;

  const _TrainingImportGroup({
    required this.sourceFileName,
    required this.chunks,
  });

  bool get isChunked =>
      chunks.length > 1 || chunks.any((chunk) => chunk.isChunked);

  int get totalChunks => chunks.length;

  int get totalWords =>
      chunks.fold(0, (sum, chunk) => sum + chunk.entry.wordsImported);

  int get totalBigrams =>
      chunks.fold(0, (sum, chunk) => sum + chunk.entry.bigramsLearned);

  int get totalBytes => chunks.fold(0, (sum, chunk) => sum + chunk.sizeBytes);

  DateTime get importedAt => chunks
      .map((chunk) => chunk.entry.importedAt)
      .reduce((latest, current) => current.isAfter(latest) ? current : latest);
}

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen>
    with SingleTickerProviderStateMixin {
  late final DatabaseService _dbService;
  late TabController _tabController;
  final TrainingFilePickerService _trainingFilePickerService =
      TrainingFilePickerService();
  bool _initialized = false;
  KeyboardProvider? _provider;
  int _lastCompletedChunks = 0;

  List<TypingHistoryEntry> _history = [];
  List<WordFrequency> _topWords = [];
  List<TrainingImportEntry> _trainingImports = [];
  final Map<String, bool> _expandedTrainingGroups = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this)
      ..addListener(() {
        if (mounted) setState(() {});
      });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      final provider = Provider.of<KeyboardProvider>(context, listen: false);
      _provider = provider;
      _dbService = provider.dbService;
      provider.addListener(_onProviderChanged);
      _loadData(provider);
    }
  }

  void _onProviderChanged() {
    final provider = _provider;
    if (provider == null || !mounted) return;

    // Reload training imports when a new chunk is completed
    final currentCompleted = provider.importCompletedChunks;
    if (currentCompleted > _lastCompletedChunks) {
      _lastCompletedChunks = currentCompleted;
      _reloadTrainingImports(provider);
    }

    // Reset tracker when import finishes
    if (!provider.isImporting && _lastCompletedChunks > 0) {
      _lastCompletedChunks = 0;
    }
  }

  Future<void> _reloadTrainingImports(KeyboardProvider provider) async {
    try {
      final trainingImports = await provider.fileImportService
          .listTrainingImports();
      if (mounted) {
        setState(() {
          _trainingImports = trainingImports;
        });
      }
    } catch (e) {
      debugPrint('Realtime list load error: $e');
    }
  }

  Future<void> _loadData([KeyboardProvider? provider]) async {
    if (mounted) {
      setState(() => _isLoading = true);
    }
    provider ??= Provider.of<KeyboardProvider>(context, listen: false);
    final fileImportSvc = provider.fileImportService;
    final history = await _dbService.getRecentHistory(limit: 60);
    final topWords = await _dbService.getTopWords(limit: 20);
    List<TrainingImportEntry> trainingImports = [];
    try {
      trainingImports = await fileImportSvc.listTrainingImports();
    } catch (e) {
      debugPrint('Initial list load error: $e');
    }
    if (mounted) {
      setState(() {
        _history = history;
        _topWords = topWords;
        _trainingImports = trainingImports;
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _provider?.removeListener(_onProviderChanged);
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      appBar: AppBar(
        title: const Text(
          'ઇતિહાસ',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
        ),
        centerTitle: true,
        backgroundColor: const Color(0xFF1C1C1E),
        foregroundColor: Colors.white,
        actions: [
          if (_tabController.index == 2)
            Consumer<KeyboardProvider>(
              builder: (context, provider, _) {
                if (provider.isImporting) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 14),
                    child: Center(
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  );
                }

                return IconButton(
                  icon: const Icon(Icons.upload_file_outlined),
                  tooltip: 'TXT ફાઈલ ઇમ્પોર્ટ કરો',
                  onPressed: () => _pickAndImportTxtFile(provider),
                );
              },
            ),
          IconButton(
            icon: const Icon(Icons.delete_sweep_outlined),
            onPressed: _handleClearAction,
            tooltip: _tabController.index == 2
                ? 'ટ્રેનિંગ ડેટા સાફ કરો'
                : 'ઇતિહાસ સાફ કરો',
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: const Color(0xFF0A84FF),
          labelColor: const Color(0xFF0A84FF),
          unselectedLabelColor: const Color(0xFF8E8E93),
          tabs: const [
            Tab(text: 'ઇતિહાસ'),
            Tab(text: 'શબ્દો'),
            Tab(text: 'ટ્રેનિંગ ડેટા'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF0A84FF)),
            )
          : TabBarView(
              controller: _tabController,
              children: [
                _buildHistoryTab(),
                _buildFrequentWordsTab(),
                _buildTrainingDataTab(),
              ],
            ),
    );
  }

  Widget _buildHistoryTab() {
    if (_history.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.history, size: 64, color: Color(0xFF3A3A3C)),
            SizedBox(height: 16),
            Text(
              'કોઈ ઇતિહાસ નથી',
              style: TextStyle(color: Color(0xFF8E8E93), fontSize: 18),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _history.length,
      separatorBuilder: (_, _) =>
          const Divider(color: Color(0xFF2C2C2E), height: 1),
      itemBuilder: (context, index) {
        final entry = _history[index];
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(vertical: 4),
          title: Text(
            entry.text,
            style: const TextStyle(color: Colors.white, fontSize: 16),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            _formatDate(entry.timestamp),
            style: const TextStyle(color: Color(0xFF8E8E93), fontSize: 12),
          ),
          trailing: entry.prediction != null
              ? Chip(
                  label: Text(
                    entry.prediction!,
                    style: const TextStyle(fontSize: 12),
                  ),
                  backgroundColor: const Color(0xFF2C2C2E),
                  labelStyle: const TextStyle(color: Color(0xFF0A84FF)),
                )
              : null,
        );
      },
    );
  }

  Widget _buildFrequentWordsTab() {
    if (_topWords.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.text_fields, size: 64, color: Color(0xFF3A3A3C)),
            SizedBox(height: 16),
            Text(
              'કોઈ શબ્દો રેકોર્ડ થયા નથી',
              style: TextStyle(color: Color(0xFF8E8E93), fontSize: 18),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _topWords.length,
      itemBuilder: (context, index) {
        final wf = _topWords[index];
        final maxFreq = _topWords.first.frequency;
        final ratio = wf.frequency / maxFreq;

        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              SizedBox(
                width: 32,
                child: Text(
                  '${index + 1}.',
                  style: const TextStyle(
                    color: Color(0xFF8E8E93),
                    fontSize: 14,
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      wf.word,
                      style: const TextStyle(color: Colors.white, fontSize: 18),
                    ),
                    const SizedBox(height: 4),
                    LinearProgressIndicator(
                      value: ratio,
                      backgroundColor: const Color(0xFF2C2C2E),
                      color: const Color(0xFF0A84FF),
                      minHeight: 4,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '${wf.frequency}x',
                style: const TextStyle(color: Color(0xFF8E8E93), fontSize: 14),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTrainingDataTab() {
    final provider = Provider.of<KeyboardProvider>(context);
    final trainingGroups = _groupTrainingImports(_trainingImports);
    if (_trainingImports.isEmpty) {
      return Column(
        children: [
          if (provider.isImporting) _buildImportProgress(provider),
          Expanded(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.school_outlined,
                    size: 64,
                    color: Color(0xFF3A3A3C),
                  ),
                  SizedBox(height: 16),
                  Text(
                    'કોઈ ટ્રેનિંગ ડેટા નથી',
                    style: TextStyle(color: Color(0xFF8E8E93), fontSize: 18),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'એડિટર સ્ક્રીન પર અપલોડ બટનથી ટેક્સ્ટ ઇમ્પોર્ટ કરો',
                    style: TextStyle(color: Color(0xFF636366), fontSize: 14),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: provider.isImporting
                        ? null
                        : () => _pickAndImportTxtFile(provider),
                    icon: const Icon(Icons.description_outlined),
                    label: const Text('TXT ફાઈલ ઇમ્પોર્ટ કરો'),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        if (provider.isImporting) _buildImportProgress(provider),
        Expanded(
          child: RefreshIndicator(
            color: const Color(0xFF0A84FF),
            onRefresh: _loadData,
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: trainingGroups.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final group = trainingGroups[index];
                return Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF1C1C1E),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFF2C2C2E)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              group.isChunked
                                  ? Icons.folder_copy_outlined
                                  : Icons.description_outlined,
                              color: Color(0xFF0A84FF),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                group.sourceFileName,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _buildMetaChip(
                              '${group.totalChunks} ચંક${group.totalChunks > 1 ? '્સ' : ''}',
                            ),
                            _buildMetaChip(_formatBytes(group.totalBytes)),
                            if (group.isChunked)
                              _buildMetaChip('દરેક ચંક 5 MB અથવા ઓછો'),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '${group.totalWords} શબ્દો · ${group.totalBigrams} બાઈગ્રામ · ${_formatDate(group.importedAt)}',
                          style: const TextStyle(
                            color: Color(0xFF8E8E93),
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ..._buildChunkList(group),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMetaChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF111113),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFF2C2C2E)),
      ),
      child: Text(
        label,
        style: const TextStyle(color: Color(0xFFAEAEB2), fontSize: 12),
      ),
    );
  }

  List<Widget> _buildChunkList(_TrainingImportGroup group) {
    final isExpanded = _expandedTrainingGroups[group.sourceFileName] ?? false;
    final visibleChunks = isExpanded || group.chunks.length <= 3
        ? group.chunks
        : group.chunks.take(3).toList(growable: false);

    return [
      ...visibleChunks.map(_buildTrainingChunkCard),
      if (group.chunks.length > 3)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () {
                setState(() {
                  _expandedTrainingGroups[group.sourceFileName] = !isExpanded;
                });
              },
              icon: Icon(
                isExpanded ? Icons.expand_less : Icons.expand_more,
                size: 18,
              ),
              label: Text(
                isExpanded
                    ? 'ઓછા ચંક્સ જુઓ'
                    : 'બધા ${group.chunks.length} ચંક્સ જુઓ',
              ),
            ),
          ),
        ),
    ];
  }

  Widget _buildTrainingChunkCard(_TrainingImportChunkItem chunk) {
    final preview = _previewText(chunk.entry.cleanedText);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF111113),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF2C2C2E)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  chunk.isChunked
                      ? '${chunk.label} · ${chunk.entry.fileName}'
                      : chunk.entry.fileName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                _formatBytes(chunk.sizeBytes),
                style: const TextStyle(color: Color(0xFF8E8E93), fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${chunk.entry.wordsImported} શબ્દો · ${chunk.entry.bigramsLearned} બાઈગ્રામ',
            style: const TextStyle(color: Color(0xFF8E8E93), fontSize: 12),
          ),
          const SizedBox(height: 10),
          Text(
            preview,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 14,
              height: 1.4,
            ),
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => _showTrainingEntry(chunk.entry),
                icon: const Icon(Icons.visibility_outlined, size: 18),
                label: const Text('જુઓ'),
              ),
              OutlinedButton.icon(
                onPressed: () => _editTrainingEntry(chunk.entry),
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('સંપાદિત કરો'),
              ),
              OutlinedButton.icon(
                onPressed: () => _deleteTrainingEntry(chunk.entry),
                icon: const Icon(Icons.delete_outline, size: 18),
                label: const Text('કાઢી નાખો'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFFF453A),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<_TrainingImportGroup> _groupTrainingImports(
    List<TrainingImportEntry> imports,
  ) {
    final grouped = <String, List<_TrainingImportChunkItem>>{};

    for (final entry in imports) {
      final parsed = _parseTrainingChunkName(entry.fileName);
      final groupKey = parsed.sourceFileName;
      grouped.putIfAbsent(groupKey, () => []);
      grouped[groupKey]!.add(
        _TrainingImportChunkItem(
          entry: entry,
          chunkIndex: parsed.chunkIndex,
          totalChunks: parsed.totalChunks,
          isChunked: parsed.isChunked,
        ),
      );
    }

    final groups =
        grouped.entries
            .map((entry) {
              final chunks = [...entry.value]
                ..sort(
                  (left, right) => left.chunkIndex.compareTo(right.chunkIndex),
                );
              return _TrainingImportGroup(
                sourceFileName: entry.key,
                chunks: chunks,
              );
            })
            .toList(growable: false)
          ..sort((left, right) => right.importedAt.compareTo(left.importedAt));

    return groups;
  }

  ({String sourceFileName, int chunkIndex, int totalChunks, bool isChunked})
  _parseTrainingChunkName(String fileName) {
    final match = RegExp(
      r'^(.*) \(ભાગ (\d+)/(\d+)\)(\.[^.]+)?$',
    ).firstMatch(fileName);
    if (match == null) {
      return (
        sourceFileName: fileName,
        chunkIndex: 1,
        totalChunks: 1,
        isChunked: false,
      );
    }

    final stem = (match.group(1) ?? '').trim();
    final extension = match.group(4) ?? '';
    return (
      sourceFileName: '$stem$extension',
      chunkIndex: int.tryParse(match.group(2) ?? '1') ?? 1,
      totalChunks: int.tryParse(match.group(3) ?? '1') ?? 1,
      isChunked: true,
    );
  }

  Widget _buildImportProgress(KeyboardProvider provider) {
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
                ? '${provider.importProgressStatus ?? ''} · 5 MB ચંક્સ'
                : (provider.importProgressStatus ?? 'ઇમ્પોર્ટ ચાલી રહ્યું છે'),
            style: const TextStyle(color: Color(0xFF8E8E93), fontSize: 12),
          ),
          if (provider.importChunks.isNotEmpty) ...[
            const SizedBox(height: 12),
            ...provider.importChunks.map(_buildChunkTile),
          ],
        ],
      ),
    );
  }

  Widget _buildChunkTile(ImportChunkViewState chunk) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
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
                '${chunk.percent}%',
                style: const TextStyle(color: Color(0xFF8E8E93), fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: chunk.progress,
              minHeight: 8,
              backgroundColor: const Color(0xFF2C2C2E),
              color: chunk.isCompleted
                  ? const Color(0xFF34C759)
                  : const Color(0xFF0A84FF),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            chunk.status,
            style: const TextStyle(color: Color(0xFF8E8E93), fontSize: 12),
          ),
        ],
      ),
    );
  }

  String _previewText(String text) {
    final cleaned = text.trim();
    if (cleaned.isEmpty) {
      return 'જૂના ઇમ્પોર્ટ માટે સંગ્રહિત ટેક્સ્ટ ઉપલબ્ધ નથી.';
    }
    return cleaned;
  }

  Future<void> _showTrainingEntry(TrainingImportEntry entry) async {
    if (entry.id == null) return;
    final provider = Provider.of<KeyboardProvider>(context, listen: false);

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: CircularProgressIndicator(color: Color(0xFF0A84FF)),
      ),
    );

    String fullText = '';
    try {
      fullText = await provider.fileImportService.getTrainingImportText(
        entry.id!,
      );
    } catch (e) {
      fullText =
          'ટેક્સ્ટ લોડ કરવામાં ભૂલ: $e\n\n(મોટી ફાઈલના કારણે Android મેમરી લિમિટ આવી શકે છે)';
    }

    if (!mounted) return;
    Navigator.pop(context); // close loader

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1C1C1E),
        title: Text(
          entry.fileName,
          style: const TextStyle(color: Colors.white),
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: SelectableText(
              fullText.trim().isEmpty
                  ? 'આ એન્ટ્રી માટે સંગ્રહિત ટેક્સ્ટ ઉપલબ્ધ નથી.'
                  : fullText,
              style: const TextStyle(color: Colors.white70, height: 1.45),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('બંધ કરો'),
          ),
        ],
      ),
    );
  }

  Future<void> _editTrainingEntry(TrainingImportEntry entry) async {
    if (entry.id == null) return;
    final provider = Provider.of<KeyboardProvider>(context, listen: false);

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: CircularProgressIndicator(color: Color(0xFF0A84FF)),
      ),
    );

    String fullText = '';
    try {
      fullText = await provider.fileImportService.getTrainingImportText(
        entry.id!,
      );
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context); // close loader
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ટેક્સ્ટ લોડ ન થઈ શક્યો: ખૂબ મોટો ડેટા')),
      );
      return;
    }

    if (!mounted) return;
    Navigator.pop(context); // close loader

    final nameController = TextEditingController(text: entry.fileName);
    final textController = TextEditingController(text: fullText);

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1C1C1E),
        title: const Text(
          'ટ્રેનિંગ ડેટા સંપાદિત કરો',
          style: TextStyle(color: Colors.white),
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'નામ',
                  labelStyle: TextStyle(color: Color(0xFF8E8E93)),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: textController,
                maxLines: 10,
                minLines: 6,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'ટ્રેનિંગ ટેક્સ્ટ',
                  alignLabelWithHint: true,
                  labelStyle: TextStyle(color: Color(0xFF8E8E93)),
                  hintText: 'ગુજરાતી ટેક્સ્ટ અહીં રાખો',
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'સેવ કરતી વખતે અન્ય ભાષાના શબ્દો આપમેળે દૂર થશે.',
                style: TextStyle(color: Color(0xFF8E8E93), fontSize: 12),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('રદ કરો'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('સેવ કરો'),
          ),
        ],
      ),
    );

    if (saved != true || entry.id == null) {
      nameController.dispose();
      textController.dispose();
      return;
    }

    final result = await provider.fileImportService.updateTrainingImport(
      id: entry.id!,
      fileName: nameController.text.trim().isEmpty
          ? entry.fileName
          : nameController.text.trim(),
      text: textController.text,
    );
    nameController.dispose();
    textController.dispose();

    if (!mounted) return;
    await _loadData(provider);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.success
              ? 'ટ્રેનિંગ ડેટા અપડેટ થયું'
              : (result.error ?? 'અપડેટ નિષ્ફળ'),
        ),
      ),
    );
  }

  Future<void> _deleteTrainingEntry(TrainingImportEntry entry) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2C2C2E),
        title: const Text(
          'ટ્રેનિંગ ડેટા કાઢી નાખો?',
          style: TextStyle(color: Colors.white),
        ),
        content: Text(
          '"${entry.fileName}" કાઢી નાખ્યા પછી તેનું ટ્રેનિંગ ફરીથી બનાવવામાં આવશે.',
          style: const TextStyle(color: Color(0xFF8E8E93)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('રદ કરો'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'કાઢી નાખો',
              style: TextStyle(color: Color(0xFFFF453A)),
            ),
          ),
        ],
      ),
    );

    if (confirm != true || entry.id == null) return;
    if (!mounted) return;
    final provider = Provider.of<KeyboardProvider>(context, listen: false);
    await provider.fileImportService.deleteTrainingImport(entry.id!);
    if (!mounted) return;
    await _loadData(provider);
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('ટ્રેનિંગ ડેટા કાઢી નાખ્યું')));
  }

  Future<void> _handleClearAction() async {
    if (_tabController.index == 2) {
      await _clearTrainingData();
      return;
    }
    await _clearHistory();
  }

  Future<void> _clearHistory() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2C2C2E),
        title: const Text(
          'ઇતિહાસ સાફ કરો?',
          style: TextStyle(color: Colors.white),
        ),
        content: const Text(
          'શું તમે બધો ટાઈપિંગ ઇતિહાસ કાઢી નાખવા માંગો છો?',
          style: TextStyle(color: Color(0xFF8E8E93)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('રદ કરો'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'સાફ કરો',
              style: TextStyle(color: Color(0xFFFF453A)),
            ),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await _dbService.clearHistory();
      await _loadData();
    }
  }

  Future<void> _clearTrainingData() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2C2C2E),
        title: const Text(
          'ટ્રેનિંગ ડેટા સાફ કરો?',
          style: TextStyle(color: Colors.white),
        ),
        content: const Text(
          'બધા સંગ્રહિત ટ્રેનિંગ ટેક્સ્ટ અને તેના પરથી શીખેલા ઇમ્પોર્ટેડ શબ્દો કાઢી નાખવામાં આવશે.',
          style: TextStyle(color: Color(0xFF8E8E93)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('રદ કરો'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'સાફ કરો',
              style: TextStyle(color: Color(0xFFFF453A)),
            ),
          ),
        ],
      ),
    );

    if (confirm == true) {
      if (!mounted) return;
      final provider = Provider.of<KeyboardProvider>(context, listen: false);
      await provider.fileImportService.clearTrainingImports();
      await _loadData(provider);
    }
  }

  Future<void> _pickAndImportTxtFile(KeyboardProvider provider) async {
    final picked = await _trainingFilePickerService.pickTxtFile();
    if (picked == null || !mounted) return;

    final validationError = provider.fileImportService.validateTxtFile(
      fileName: picked.fileName,
      fileSizeBytes: picked.sizeBytes,
    );
    if (validationError != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(validationError)));
      return;
    }

    final result = kIsWeb || picked.path == null
        ? await provider.importTxtBytes(
            picked.bytes ?? Uint8List(0),
            picked.fileName,
          )
        : await provider.importFile(picked.path!);

    if (!mounted) return;
    await _loadData(provider);
    if (!mounted) return;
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
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
  }

  String _formatBytes(int bytes) {
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    if (bytes >= 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '$bytes B';
  }
}
