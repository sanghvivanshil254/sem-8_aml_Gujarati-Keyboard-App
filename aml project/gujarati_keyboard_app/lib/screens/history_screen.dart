// Gujarati Keyboard App - History Screen
// ========================================
// Shows typing history, frequent words, and editable imported training data.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/keyboard_provider.dart';
import '../services/database_service.dart';
import '../services/training_file_picker_service.dart';
import '../widgets/import_progress_card.dart';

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
  List<WordFrequency> _topImportedWords = [];
  List<TrainingImportEntry> _trainingImports = [];
  final Map<String, bool> _expandedTrainingGroups = {};
  bool _includeTrainingData = false;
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
    final topImportedWords = await _dbService.getTopImportedWords(limit: 20);
    final includePref = await _dbService.getPreference(
      'include_training_in_history',
    );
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
        _topImportedWords = topImportedWords;
        _trainingImports = trainingImports;
        _includeTrainingData = includePref == '1';
        _isLoading = false;
      });
    }
  }

  Future<void> _setIncludeTrainingData(bool value) async {
    setState(() => _includeTrainingData = value);
    await _dbService.setPreference(
      'include_training_in_history',
      value ? '1' : '0',
    );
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
          : Column(
              children: [
                Container(
                  color: const Color(0xFF141416),
                  child: SwitchListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    title: const Text(
                      'ટ્રેનિંગ ડેટા બતાવો',
                      style: TextStyle(color: Colors.white, fontSize: 13),
                    ),
                    subtitle: const Text(
                      'ઇતિહાસ અને શબ્દો બંનેમાં ઉમેરો / દૂર કરો',
                      style: TextStyle(color: Color(0xFF8E8E93), fontSize: 11),
                    ),
                    value: _includeTrainingData,
                    activeThumbColor: const Color(0xFF0A84FF),
                    onChanged: _setIncludeTrainingData,
                  ),
                ),
                const Divider(color: Color(0xFF2C2C2E), height: 1),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _buildHistoryTab(),
                      _buildFrequentWordsTab(),
                      _buildTrainingDataTab(),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildHistoryTab() {
    final items = <TypingHistoryEntry>[
      ..._history,
      if (_includeTrainingData)
        ..._trainingImports.map(
          (t) => TypingHistoryEntry(
            text: '${t.fileName} (${t.wordsImported} શબ્દો)',
            prediction: 'ટ્રેનિંગ',
            timestamp: t.importedAt,
          ),
        ),
    ]..sort((a, b) => b.timestamp.compareTo(a.timestamp));

    if (items.isEmpty) {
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
      itemCount: items.length,
      separatorBuilder: (_, _) =>
          const Divider(color: Color(0xFF2C2C2E), height: 1),
      itemBuilder: (context, index) {
        final entry = items[index];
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
    final mergedMap = <String, int>{};
    for (final wf in _topWords) {
      mergedMap.update(wf.word, (c) => c + wf.frequency, ifAbsent: () => wf.frequency);
    }
    if (_includeTrainingData) {
      for (final wf in _topImportedWords) {
        mergedMap.update(wf.word, (c) => c + wf.frequency, ifAbsent: () => wf.frequency);
      }
    }
    final displayWords = mergedMap.entries
        .map((e) => WordFrequency(word: e.key, frequency: e.value))
        .toList()
      ..sort((a, b) => b.frequency.compareTo(a.frequency));
    final topDisplay = displayWords.take(20).toList(growable: false);

    if (topDisplay.isEmpty) {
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
      itemCount: topDisplay.length,
      itemBuilder: (context, index) {
        final wf = topDisplay[index];
        final maxFreq = topDisplay.first.frequency;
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
    final provider = context.read<KeyboardProvider>();
    final isImporting = context.select<KeyboardProvider, bool>(
      (p) => p.isImporting,
    );
    final trainingGroups = _groupTrainingImports(_trainingImports);
    if (_trainingImports.isEmpty) {
      return Column(
        children: [
          if (isImporting) ImportProgressCard(provider: provider),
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
                    onPressed: isImporting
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
        if (isImporting) ImportProgressCard(provider: provider),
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
      ...visibleChunks.map(
        (chunk) => _buildTrainingChunkCard(chunk, group.totalChunks),
      ),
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

  Widget _buildTrainingChunkCard(
    _TrainingImportChunkItem chunk,
    int groupTotalChunks,
  ) {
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
                      ? 'ભાગ ${chunk.chunkIndex}/$groupTotalChunks · ${chunk.entry.fileName}'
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
      r'^(.*) \(ભાગ (\d+)(?:/(\d+))?\)(\.[^.]+)?$',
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
    final chunkIndex = int.tryParse(match.group(2) ?? '1') ?? 1;
    final totalChunks = int.tryParse(match.group(3) ?? '') ?? chunkIndex;
    return (
      sourceFileName: '$stem$extension',
      chunkIndex: chunkIndex,
      totalChunks: totalChunks,
      isChunked: true,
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
    await pickAndImportTxtFile(context, provider, _trainingFilePickerService);
    if (!mounted) return;
    await _loadData(provider);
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
