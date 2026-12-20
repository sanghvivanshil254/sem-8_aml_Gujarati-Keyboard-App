// Gujarati Keyboard App - Keyboard State Provider
// =================================================
// Manages keyboard state, text input, predictions (online+offline),
// active consonant for matra row, clipboard, and numSuggestions.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';

import '../models/prediction_suggestion.dart';
import '../keyboard/keyboard_metrics.dart';
import '../services/database_service.dart';
import '../services/offline_prediction_engine.dart';
import '../services/offline_prediction_service.dart';
import '../services/sync_service.dart';
import '../services/file_import_service.dart';

class ImportChunkViewState {
  final int index;
  final String fileName;
  final double progress;
  final String status;
  final bool isActive;
  final bool isCompleted;

  const ImportChunkViewState({
    required this.index,
    required this.fileName,
    required this.progress,
    required this.status,
    required this.isActive,
    required this.isCompleted,
  });

  int get percent => (progress * 100).clamp(0, 100).round();

  ImportChunkViewState copyWith({
    double? progress,
    String? status,
    bool? isActive,
    bool? isCompleted,
  }) {
    return ImportChunkViewState(
      index: index,
      fileName: fileName,
      progress: progress ?? this.progress,
      status: status ?? this.status,
      isActive: isActive ?? this.isActive,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }
}

class KeyboardProvider extends ChangeNotifier {
  final DatabaseService _dbService;
  final OfflinePredictionEngine _offlineEngine;
  final OfflinePredictionService _mlService;
  late final SyncService _syncService;
  late final FileImportService _fileImportService;

  // IME mode: sends keystrokes to native InputMethodService via MethodChannel
  final bool imeMode;
  final bool enablePredictions;
  double _imePanelHeightDp;
  static const _imeChannel = MethodChannel('com.gujarati.keyboard/ime');
  String _imeContextText = '';

  // Lifecycle guard – prevents notifyListeners() after dispose()
  bool _disposed = false;

  // Monotonic counter to cancel stale async prediction callbacks
  int _fetchSerial = 0;

  // Text state
  final TextEditingController textController = TextEditingController();
  String _currentText = '';

  // Suggestions
  List<PredictionSuggestion> _suggestions = [];
  bool _isLoadingSuggestions = false;
  int _numSuggestions = 3; // 3–6, controlled by settings slider

  // Keyboard state
  bool _showNumbers = false;
  int _symbolPage = 0;
  bool _showClipboardPanel = false;
  bool _showEmojiPanel = false;
  String? _activeConsonant;

  // Keyboard UI settings
  bool _showSuggestionBar = true; // ON by default
  bool _showNumberRow = true;
  bool _showArrowKeys = false;
  bool _showActionToolbar =
      true; // clipboard/copy/paste row below suggestion bar

  // Import state
  bool _isImporting = false;
  String? _lastImportMessage;
  double _importProgress = 0;
  String? _importProgressFileName;
  String? _importProgressStatus;
  int _importCompletedChunks = 0;
  int _importTotalChunks = 0;
  bool _importIsChunked = false;
  List<ImportChunkViewState> _importChunks = const [];

  // Clipboard state (last pasted/copied text preview)
  String? _lastClipboardText;

  KeyboardProvider({
    DatabaseService? dbService,
    this.imeMode = false,
    bool? enablePredictions,
    double imePanelHeightDp = KeyboardMetrics.imeDefaultPortraitDp,
  }) : _dbService = dbService ?? DatabaseService(),
       _offlineEngine = OfflinePredictionEngine(null),
       _mlService = OfflinePredictionService(),
       _imePanelHeightDp = imePanelHeightDp,
       enablePredictions = enablePredictions ?? !imeMode {
    _offlineEngine.setDatabase(_dbService);

    _syncService = SyncService(
      dbService: _dbService,
      offlineEngine: _offlineEngine,
      mlService: _mlService,
    );

    _fileImportService = FileImportService(_syncService, _dbService);

    if (!imeMode) {
      textController.addListener(_onTextChanged);
    } else {
      _imeChannel.setMethodCallHandler(_handleIMEMethod);
      unawaited(
        _imeChannel
            .invokeMethod('setImeMetrics', {
              'portraitDefaultDp': KeyboardMetrics.imeDefaultPortraitDp,
              'landscapeDefaultDp': KeyboardMetrics.imeDefaultLandscapeDp,
              'portraitMinDp': KeyboardMetrics.imePortraitNativeMinDp,
              'landscapeMinDp': KeyboardMetrics.imeLandscapeNativeMinDp,
              'portraitMaxRatio': KeyboardMetrics.imePortraitNativeMaxRatio,
              'landscapeMaxRatio': KeyboardMetrics.imeLandscapeNativeMaxRatio,
            })
            .catchError((_) {}),
      );
    }

    if (this.enablePredictions) {
      _initializeConnection();
    } else {
      _showSuggestionBar = false;
      _isLoadingSuggestions = false;
    }
  }

  /// Restore saved settings.
  Future<void> _initializeConnection() async {
    try {
      // Restore numSuggestions
      final savedNum = await _dbService.getPreference('num_suggestions');
      if (savedNum != null) {
        final n = int.tryParse(savedNum);
        if (n != null && n >= 3 && n <= 6) _numSuggestions = n;
      }

      // Restore UI settings
      final savedSuggBar = await _dbService.getPreference(
        'show_suggestion_bar',
      );
      if (savedSuggBar != null) _showSuggestionBar = savedSuggBar == '1';

      final savedNumRow = await _dbService.getPreference('show_number_row');
      if (savedNumRow != null) _showNumberRow = savedNumRow == '1';

      final savedArrows = await _dbService.getPreference('show_arrow_keys');
      if (savedArrows != null) _showArrowKeys = savedArrows == '1';

      final savedToolbar = await _dbService.getPreference(
        'show_action_toolbar',
      );
      if (savedToolbar != null) _showActionToolbar = savedToolbar == '1';

      notifyListeners();
    } catch (e) {
      debugPrint('Settings restore error: $e');
    }
  }

  // ─── Getters ────────────────────────────────────────────────

  String get currentText => imeMode ? _imeContextText : _currentText;
  List<PredictionSuggestion> get suggestions => _suggestions;
  bool get isLoadingSuggestions => _isLoadingSuggestions;
  bool get showNumbers => _showNumbers;
  int get symbolPage => _symbolPage;
  bool get showClipboardPanel => _showClipboardPanel;
  bool get showEmojiPanel => _showEmojiPanel;
  String? get activeConsonant => _activeConsonant;
  bool get isImporting => _isImporting;
  String? get lastImportMessage => _lastImportMessage;
  double get importProgress => _importProgress;
  int get importProgressPercent =>
      (_importProgress * 100).clamp(0, 100).round();
  String? get importProgressFileName => _importProgressFileName;
  String? get importProgressStatus => _importProgressStatus;
  int get importCompletedChunks => _importCompletedChunks;
  int get importTotalChunks => _importTotalChunks;
  bool get importIsChunked => _importIsChunked;
  List<ImportChunkViewState> get importChunks => _importChunks;
  SyncService get syncService => _syncService;
  FileImportService get fileImportService => _fileImportService;
  DatabaseService get dbService => _dbService;

  int get numSuggestions => _numSuggestions;
  String? get lastClipboardText => _lastClipboardText;

  // Keyboard UI settings getters
  bool get showSuggestionBar => _showSuggestionBar;
  bool get showNumberRow => _showNumberRow;
  bool get showArrowKeys => _showArrowKeys;
  bool get showActionToolbar => _showActionToolbar;
  double get imePanelHeightDp => _imePanelHeightDp;

  Future<void> requestImeHeight(double heightDp) async {
    if (!imeMode) return;
    try {
      await _imeChannel.invokeMethod('setRequestedHeight', {
        'heightDp': heightDp,
      });
      // Also update locally to avoid waiting for native callback
      if (_imePanelHeightDp != heightDp) {
        _imePanelHeightDp = heightDp;
        if (!_disposed) notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> setImeModalTouchBlocking(bool enabled) async {
    if (!imeMode) return;
    try {
      await _imeChannel.invokeMethod('setModalTouchBlocking', {
        'enabled': enabled,
      });
    } catch (_) {}
  }

  // ─── IME MethodChannel Handler ──────────────────────────────

  Future<dynamic> _handleIMEMethod(MethodCall call) async {
    switch (call.method) {
      case 'updateContext':
        _imeContextText = call.arguments as String? ?? '';
        _fetchSuggestions();
        break;
      case 'clipboardChanged':
        final text = call.arguments as String? ?? '';
        if (text.isNotEmpty && text != _lastClipboardText) {
          _lastClipboardText = text;
          unawaited(_saveClipboardHistory(text));
          notifyListeners();
        }
        break;
      case 'setImePanelHeightDp':
        final args = call.arguments;
        if (args is Map) {
          final raw = args['heightDp'];
          final parsed = raw is num ? raw.toDouble() : null;
          if (parsed != null &&
              parsed >= KeyboardMetrics.imeSyncMinDp &&
              parsed <= KeyboardMetrics.imeSyncMaxDp) {
            _imePanelHeightDp = parsed;
            notifyListeners();
          }
        }
        break;
    }
  }

  // ─── Text Handling ──────────────────────────────────────────

  void _onTextChanged() {
    _currentText = textController.text;
    // Single notify + fetch (fetch will notify again when results arrive)
    _fetchSuggestions();
  }

  void insertCharacter(String char) {
    if (imeMode) {
      _imeChannel.invokeMethod('insertText', {'text': char});
      _imeContextText += char;
      _fetchSuggestions();
      // Skip redundant notifyListeners — _fetchSuggestions handles it
      return;
    }

    final selection = textController.selection;
    final text = textController.text;

    if (selection.isValid) {
      final newText = text.replaceRange(selection.start, selection.end, char);
      textController.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(
          offset: selection.start + char.length,
        ),
      );
    } else {
      textController.text = text + char;
      textController.selection = TextSelection.collapsed(
        offset: textController.text.length,
      );
    }
  }

  void deleteCharacter() {
    if (imeMode) {
      if (_imeContextText.isNotEmpty) {
        final lastGrapheme = _imeContextText.characters.last;
        _imeChannel.invokeMethod('deleteBackward', {
          'count': lastGrapheme.runes.length,
          'inCodePoints': true,
        });
        _imeContextText = _imeContextText.characters.skipLast(1).toString();
      } else {
        _imeChannel.invokeMethod('deleteBackward', {
          'count': 1,
          'inCodePoints': true,
        });
      }
      _fetchSuggestions();
      return;
    }

    final selection = textController.selection;
    final text = textController.text;

    if (selection.isValid && selection.start > 0) {
      if (selection.start != selection.end) {
        final newText = text.replaceRange(selection.start, selection.end, '');
        textController.value = TextEditingValue(
          text: newText,
          selection: TextSelection.collapsed(offset: selection.start),
        );
      } else {
        final previousBoundary = text
            .substring(0, selection.start)
            .characters
            .skipLast(1)
            .toString()
            .length;
        final newText = text.replaceRange(
          previousBoundary,
          selection.start,
          '',
        );
        textController.value = TextEditingValue(
          text: newText,
          selection: TextSelection.collapsed(offset: previousBoundary),
        );
      }
    }
    _fetchSuggestions();
  }

  void deleteWord() {
    if (imeMode) {
      final text = _imeContextText;
      if (text.isEmpty) return;

      final trimmedRight = text.trimRight();
      if (trimmedRight.isEmpty) {
        _imeChannel.invokeMethod('deleteBackward', {
          'count': text.runes.length,
          'inCodePoints': true,
        });
        _imeContextText = '';
        _fetchSuggestions();
        return;
      }

      // Find start of the last non-whitespace token before trailing spaces.
      int wordStart = trimmedRight.length;
      while (wordStart > 0 && !RegExp(r'\s').hasMatch(trimmedRight[wordStart - 1])) {
        wordStart--;
      }
      final deleteCodePoints = text.substring(wordStart).runes.length;
      if (deleteCodePoints <= 0) return;

      _imeChannel.invokeMethod('deleteBackward', {
        'count': deleteCodePoints,
        'inCodePoints': true,
      });
      _imeContextText = text.substring(0, wordStart);
      _fetchSuggestions();
      return;
    }

    final selection = textController.selection;
    final text = textController.text;

    if (selection.isValid && selection.start > 0) {
      if (selection.start != selection.end) {
        deleteCharacter();
      } else {
        int wordStart = selection.start;
        // Skip trailing spaces
        while (wordStart > 0 &&
            (text[wordStart - 1] == ' ' || text[wordStart - 1] == '\n')) {
          wordStart--;
        }
        // Find beginning of word
        while (wordStart > 0 &&
            text[wordStart - 1] != ' ' &&
            text[wordStart - 1] != '\n') {
          wordStart--;
        }

        final newText = text.replaceRange(wordStart, selection.start, '');
        textController.value = TextEditingValue(
          text: newText,
          selection: TextSelection.collapsed(offset: wordStart),
        );
      }
    }
    _fetchSuggestions();
  }

  void insertSpace() {
    if (imeMode) {
      _imeChannel.invokeMethod('insertText', {'text': ' '});
      _recordLastWord(_imeContextText);
      _imeContextText += ' ';
      _activeConsonant = null;
      _fetchSuggestions();
      notifyListeners();
      return;
    }
    insertCharacter(' ');
    _recordLastWord(textController.text);
    _activeConsonant = null;
    notifyListeners();
  }

  /// Requests the IME service to dismiss the keyboard.
  /// In non-IME (in-app) mode this is a no-op.
  void hideKeyboard() {
    if (!imeMode) {
      FocusManager.instance.primaryFocus?.unfocus();
      return;
    }
    _imeChannel.invokeMethod('hideKeyboard');
  }

  void insertNewline() {
    if (imeMode) {
      _imeChannel.invokeMethod('insertText', {'text': '\n'});
      _recordLastWord(_imeContextText);
      _imeContextText += '\n';
      _activeConsonant = null;
      notifyListeners();
      return;
    }
    insertCharacter('\n');
    _recordLastWord(textController.text);
    _activeConsonant = null;
    notifyListeners();
  }

  void acceptSuggestion(PredictionSuggestion suggestion) {
    if (imeMode) {
      _acceptSuggestionIME(suggestion);
      return;
    }
    final text = textController.text;
    final selection = textController.selection;

    final rawStart = selection.isValid
        ? selection.start.clamp(0, text.length)
        : text.length;
    final rawEnd = selection.isValid
        ? selection.end.clamp(rawStart, text.length)
        : text.length;

    int wordStart = rawStart;
    while (wordStart > 0 &&
        text[wordStart - 1] != ' ' &&
        text[wordStart - 1] != '\n') {
      wordStart--;
    }

    final before = text.substring(0, wordStart);
    final after = text.substring(rawEnd);
    final newText = '$before${suggestion.word} $after';

    textController.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(
        offset: wordStart + suggestion.word.length + 1,
      ),
    );

    _dbService.recordWordUsage(suggestion.word);
    _dbService.saveHistory(
      TypingHistoryEntry(text: suggestion.word, prediction: suggestion.word),
    );

    final prevWords = before.trim().split(RegExp(r'\s+'));
    if (prevWords.isNotEmpty && prevWords.last.isNotEmpty) {
      _offlineEngine.recordBigram(prevWords.last, suggestion.word);
    }

    _activeConsonant = null;
    notifyListeners();
  }

  void _acceptSuggestionIME(PredictionSuggestion suggestion) {
    final trailingEmpty =
        _imeContextText.isEmpty || RegExp(r'\s$').hasMatch(_imeContextText);
    final words = _imeContextText.trimRight().split(RegExp(r'\s+'));
    final lastWord = (!trailingEmpty && words.isNotEmpty) ? words.last : '';

    if (lastWord.isNotEmpty) {
      _imeChannel.invokeMethod('deleteBackward', {
        'count': lastWord.runes.length,
        'inCodePoints': true,
      });
    }
    _imeChannel.invokeMethod('insertText', {'text': '${suggestion.word} '});

    final prefix = _imeContextText.substring(
      0,
      _imeContextText.length - lastWord.length,
    );
    _imeContextText = '$prefix${suggestion.word} ';

    _dbService.recordWordUsage(suggestion.word);
    _dbService.saveHistory(
      TypingHistoryEntry(text: suggestion.word, prediction: suggestion.word),
    );
    final prevWords = prefix.trim().split(RegExp(r'\s+'));
    if (prevWords.isNotEmpty && prevWords.last.isNotEmpty) {
      _offlineEngine.recordBigram(prevWords.last, suggestion.word);
    }

    _activeConsonant = null;
    _fetchSuggestions();
    notifyListeners();
  }

  // ─── Clipboard ──────────────────────────────────────────────

  /// Paste from clipboard into the current input.
  Future<void> pasteFromClipboard() async {
    if (imeMode) {
      try {
        final text =
            await _imeChannel.invokeMethod<String>('getClipboard') ?? '';
        if (text.isNotEmpty) {
          _imeChannel.invokeMethod('insertText', {'text': text});
          _imeContextText += text;
          _lastClipboardText = text;
          unawaited(_saveClipboardHistory(text));
          _fetchSuggestions();
          notifyListeners();
        }
      } catch (e) {
        debugPrint('IME clipboard error: $e');
      }
      return;
    }
    // Non-IME mode: use Flutter Clipboard
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      if (data?.text != null && data!.text!.isNotEmpty) {
        insertCharacter(data.text!);
        _lastClipboardText = data.text;
        unawaited(_saveClipboardHistory(data.text!));
      }
    } catch (e) {
      debugPrint('Clipboard paste error: $e');
    }
  }

  Future<void> insertGif(String mediaUrl, {String fallbackText = ''}) async {
    if (mediaUrl.isEmpty) {
      return;
    }

    if (imeMode) {
      try {
        final inserted =
            await _imeChannel.invokeMethod<bool>('insertRichContent', {
              'mediaUrl': mediaUrl,
              'mimeType': 'image/gif',
              'fallbackText': fallbackText,
            }) ??
            false;

        if (!inserted && fallbackText.isNotEmpty) {
          _imeChannel.invokeMethod('insertText', {'text': fallbackText});
          _imeContextText += fallbackText;
          _fetchSuggestions();
          notifyListeners();
        }
      } catch (e) {
        debugPrint('IME rich content error: $e');
        if (fallbackText.isNotEmpty) {
          _imeChannel.invokeMethod('insertText', {'text': fallbackText});
          _imeContextText += fallbackText;
          _fetchSuggestions();
          notifyListeners();
        }
      }
      return;
    }

    insertCharacter(fallbackText.isNotEmpty ? fallbackText : mediaUrl);
  }

  /// Copy currently selected text (or all text) to clipboard.
  Future<void> copyToClipboard() async {
    if (imeMode) {
      try {
        await _imeChannel.invokeMethod('copySelected');
        final copied =
            await _imeChannel.invokeMethod<String>('getClipboard') ?? '';
        if (copied.isNotEmpty) {
          _lastClipboardText = copied;
          unawaited(_saveClipboardHistory(copied));
          notifyListeners();
        }
      } catch (_) {}
      return;
    }
    final sel = textController.selection;
    final text = textController.text;
    final toCopy = (sel.isValid && sel.start != sel.end)
        ? text.substring(sel.start, sel.end)
        : text;
    if (toCopy.isNotEmpty) {
      await Clipboard.setData(ClipboardData(text: toCopy));
      _lastClipboardText = toCopy;
      unawaited(_saveClipboardHistory(toCopy));
      notifyListeners();
    }
  }

  /// Cut selected text.
  Future<void> cutToClipboard() async {
    if (imeMode) {
      try {
        await _imeChannel.invokeMethod('cutSelected');
        final cut =
            await _imeChannel.invokeMethod<String>('getClipboard') ?? '';
        if (cut.isNotEmpty) {
          _lastClipboardText = cut;
          unawaited(_saveClipboardHistory(cut));
          notifyListeners();
        }
      } catch (_) {}
      return;
    }
    final sel = textController.selection;
    final text = textController.text;
    if (sel.isValid && sel.start != sel.end) {
      final cut = text.substring(sel.start, sel.end);
      await Clipboard.setData(ClipboardData(text: cut));
      _lastClipboardText = cut;
      unawaited(_saveClipboardHistory(cut));
      deleteCharacter(); // removes selection
      notifyListeners();
    }
  }

  Future<void> _saveClipboardHistory(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    try {
      await _dbService.saveClipboardEntry(trimmed);
    } catch (e) {
      debugPrint('Clipboard history save error: $e');
    }
  }

  /// Select all text.
  void selectAll() {
    if (imeMode) {
      _imeChannel.invokeMethod('selectAll');
      return;
    }
    textController.selection = TextSelection(
      baseOffset: 0,
      extentOffset: textController.text.length,
    );
    notifyListeners();
  }

  // ─── Active Consonant ────────────────────────────────────────

  void setActiveConsonant(String consonant) {
    _activeConsonant = consonant;
    notifyListeners();
  }

  void clearActiveConsonant() {
    if (_activeConsonant != null) {
      _activeConsonant = null;
      notifyListeners();
    }
  }

  // ─── Cursor Movement ─────────────────────────────────────────

  void moveCursorLeft() {
    if (imeMode) {
      _imeChannel.invokeMethod('moveCursorLeft');
      return;
    }
    final sel = textController.selection;
    if (sel.isValid && sel.start > 0) {
      textController.selection = TextSelection.collapsed(offset: sel.start - 1);
      clearActiveConsonant();
      notifyListeners();
    }
  }

  void moveCursorRight() {
    if (imeMode) {
      _imeChannel.invokeMethod('moveCursorRight');
      return;
    }
    final sel = textController.selection;
    if (sel.isValid && sel.start < textController.text.length) {
      textController.selection = TextSelection.collapsed(offset: sel.start + 1);
      clearActiveConsonant();
      notifyListeners();
    }
  }

  void moveCursorUp() {
    if (imeMode) {
      _imeChannel.invokeMethod('moveCursorUp');
      return;
    }
    final sel = textController.selection;
    final text = textController.text;
    if (!sel.isValid) return;

    final beforeCursor = text.substring(0, sel.start);
    final lastNewline = beforeCursor.lastIndexOf('\n');
    if (lastNewline == -1) return;

    final colPos = sel.start - lastNewline - 1;
    final prevLineStart = beforeCursor.lastIndexOf('\n', lastNewline - 1) + 1;
    final prevLineLength = lastNewline - prevLineStart;
    final newOffset = prevLineStart + colPos.clamp(0, prevLineLength);

    textController.selection = TextSelection.collapsed(offset: newOffset);
    clearActiveConsonant();
    notifyListeners();
  }

  void moveCursorDown() {
    if (imeMode) {
      _imeChannel.invokeMethod('moveCursorDown');
      return;
    }
    final sel = textController.selection;
    final text = textController.text;
    if (!sel.isValid) return;

    final afterCursor = text.substring(sel.start);
    final nextNewline = afterCursor.indexOf('\n');
    if (nextNewline == -1) return;

    final beforeCursor = text.substring(0, sel.start);
    final currentLineStart = beforeCursor.lastIndexOf('\n') + 1;
    final colPos = sel.start - currentLineStart;

    final nextLineStart = sel.start + nextNewline + 1;
    final restAfterNextLine = text.substring(nextLineStart);
    final nextLineEnd = restAfterNextLine.indexOf('\n');
    final nextLineLength = nextLineEnd == -1
        ? restAfterNextLine.length
        : nextLineEnd;
    final newOffset = nextLineStart + colPos.clamp(0, nextLineLength);

    textController.selection = TextSelection.collapsed(offset: newOffset);
    clearActiveConsonant();
    notifyListeners();
  }

  void moveCursorByDelta(int delta) {
    if (imeMode) {
      _imeChannel.invokeMethod('moveCursorByDelta', {'delta': delta});
      return;
    }
    final sel = textController.selection;
    if (!sel.isValid) return;
    final newOffset = (sel.start + delta).clamp(0, textController.text.length);
    textController.selection = TextSelection.collapsed(offset: newOffset);
    clearActiveConsonant();
    notifyListeners();
  }

  // ─── Keyboard State ──────────────────────────────────────────

  void toggleNumbers() {
    if (_showNumbers) {
      _showNumbers = false;
    } else {
      _showNumbers = true;
      _symbolPage = 0;
    }
    notifyListeners();
  }

  void openGujaratiMain() {
    _showNumbers = false;
    _showClipboardPanel = false;
    _showEmojiPanel = false;
    notifyListeners();
  }

  void openSymbolsPage(int page) {
    _showNumbers = true;
    _symbolPage = page.clamp(0, 2);
    _showClipboardPanel = false;
    _showEmojiPanel = false;
    notifyListeners();
  }

  void toggleClipboardPanel() {
    _showClipboardPanel = !_showClipboardPanel;
    _showEmojiPanel = false;
    notifyListeners();
  }

  void closeClipboardPanel() {
    if (_showClipboardPanel) {
      _showClipboardPanel = false;
      notifyListeners();
    }
  }

  void toggleEmojiPanel() {
    _showEmojiPanel = !_showEmojiPanel;
    _showClipboardPanel = false;
    notifyListeners();
  }

  void closeEmojiPanel() {
    if (_showEmojiPanel) {
      _showEmojiPanel = false;
      notifyListeners();
    }
  }

  // ─── Keyboard UI Settings ────────────────────────────────────

  void toggleSuggestionBar() {
    _showSuggestionBar = !_showSuggestionBar;
    _dbService.setPreference(
      'show_suggestion_bar',
      _showSuggestionBar ? '1' : '0',
    );
    notifyListeners();
  }

  void toggleNumberRow() {
    _showNumberRow = !_showNumberRow;
    _dbService.setPreference('show_number_row', _showNumberRow ? '1' : '0');
    notifyListeners();
  }

  void toggleArrowKeys() {
    _showArrowKeys = !_showArrowKeys;
    _dbService.setPreference('show_arrow_keys', _showArrowKeys ? '1' : '0');
    notifyListeners();
  }

  void toggleActionToolbar() {
    _showActionToolbar = !_showActionToolbar;
    _dbService.setPreference(
      'show_action_toolbar',
      _showActionToolbar ? '1' : '0',
    );
    notifyListeners();
  }

  /// Set the number of suggestions shown (3–6).
  void setNumSuggestions(int count) {
    final clamped = count.clamp(3, 6);
    if (clamped == _numSuggestions) return;
    _numSuggestions = clamped;
    _dbService.setPreference('num_suggestions', clamped.toString());
    notifyListeners();
    _fetchSuggestions();
  }

  // ─── Predictions ─────────────────────────────────────────────

  void _fetchSuggestions() {
    if (!enablePredictions) {
      if (_suggestions.isNotEmpty || _isLoadingSuggestions) {
        _suggestions = [];
        _isLoadingSuggestions = false;
        notifyListeners();
      }
      return;
    }

    final text = imeMode ? _imeContextText : textController.text;
    if (text.isEmpty) {
      if (_suggestions.isNotEmpty) {
        _suggestions = [];
        notifyListeners();
      }
      return;
    }

    // Only notify loading state if not already loading
    if (!_isLoadingSuggestions) {
      _isLoadingSuggestions = true;
      notifyListeners();
    }

    final serial = ++_fetchSerial;
    _syncService.getPredictionsDebounced(text, (results) async {
      // Stale callback: a newer _fetchSuggestions was called
      if (serial != _fetchSerial || _disposed) return;

      final localWords = await _getLocalSuggestions(text);
      if (serial != _fetchSerial || _disposed) return;

      final merged = _mergeSuggestions(results, localWords);

      _suggestions = merged.take(_numSuggestions).toList();
      _isLoadingSuggestions = false;
      notifyListeners();
    }, numSuggestions: _numSuggestions);
  }

  Future<List<PredictionSuggestion>> _getLocalSuggestions(String text) async {
    final words = text.split(RegExp(r'\s+'));
    final lastWord = words.isNotEmpty ? words.last : '';
    if (lastWord.isEmpty) return [];

    final localMatches = await _dbService.getWordsWithPrefix(lastWord);
    final importedMatches = await _dbService.getImportedWordsWithPrefix(
      lastWord,
    );

    final merged = <PredictionSuggestion>[];
    final seen = <String>{};
    for (final wf in [...importedMatches, ...localMatches]) {
      if (!seen.add(wf.word)) continue;
      merged.add(
        PredictionSuggestion(
          word: wf.word,
          confidence: (wf.frequency / 100).clamp(0.0, 1.0),
        ),
      );
    }
    return merged;
  }

  List<PredictionSuggestion> _mergeSuggestions(
    List<PredictionSuggestion> primary,
    List<PredictionSuggestion> secondary,
  ) {
    final seen = <String>{};
    final merged = <PredictionSuggestion>[];
    for (final s in primary) {
      if (seen.add(s.word)) merged.add(s);
    }
    for (final s in secondary) {
      if (seen.add(s.word)) merged.add(s);
    }
    return merged;
  }

  // ─── File Import ─────────────────────────────────────────────

  Future<FileImportResult> importFile(String filePath) async {
    return _runImport((onProgress) {
      return _fileImportService.importFromFile(
        filePath,
        onProgress: onProgress,
      );
    });
  }

  Future<FileImportResult> importText(
    String text, [
    String name = 'text',
  ]) async {
    return _runImport((onProgress) {
      return _fileImportService.importFromText(text, name, onProgress);
    });
  }

  Future<FileImportResult> importTxtBytes(
    Uint8List bytes,
    String fileName,
  ) async {
    return _runImport((onProgress) {
      return _fileImportService.importFromBytes(bytes, fileName, onProgress);
    });
  }

  Future<FileImportResult> _runImport(
    Future<FileImportResult> Function(ImportProgressCallback onProgress)
    operation,
  ) async {
    _isImporting = true;
    _lastImportMessage = null;
    _importProgress = 0;
    _importProgressFileName = null;
    _importProgressStatus = 'ઇમ્પોર્ટ શરૂ થઈ રહ્યું છે';
    _importCompletedChunks = 0;
    _importTotalChunks = 0;
    _importIsChunked = false;
    _importChunks = const [];
    notifyListeners();

    final result = await operation(_handleImportProgress);

    _isImporting = false;
    _lastImportMessage = result.success
        ? result.wasChunked
              ? '${result.wordsImported} શબ્દો ${result.totalChunks} ભાગમાં ઇમ્પોર્ટ થયા'
              : '${result.wordsImported} શબ્દો ઇમ્પોર્ટ થયા'
        : result.error ?? 'ઇમ્પોર્ટ નિષ્ફળ';
    _importProgress = result.success ? 1 : 0;
    _importProgressStatus = result.success
        ? 'ઇમ્પોર્ટ પૂર્ણ થયું'
        : result.error ?? 'ઇમ્પોર્ટ નિષ્ફળ';
    notifyListeners();

    _importProgressFileName = null;
    _importProgressStatus = null;
    _importCompletedChunks = 0;
    _importTotalChunks = 0;
    _importIsChunked = false;
    _importProgress = 0;
    _importChunks = const [];
    return result;
  }

  void _handleImportProgress(FileImportProgress progress) {
    if (_disposed) return;
    _importProgress = progress.progress.clamp(0, 1);
    _importProgressFileName = progress.fileName;
    _importProgressStatus = progress.statusText;
    _importCompletedChunks = progress.completedChunks;
    _importTotalChunks = progress.totalChunks;
    _importIsChunked = progress.isChunked;
    _syncImportChunks(progress);
    notifyListeners();
  }

  void _syncImportChunks(FileImportProgress progress) {
    if (_importChunks.length != progress.totalChunks) {
      _importChunks = List<ImportChunkViewState>.generate(
        progress.totalChunks,
        (index) => ImportChunkViewState(
          index: index + 1,
          fileName: index < progress.chunkFileNames.length
              ? progress.chunkFileNames[index]
              : progress.currentChunkFileName,
          progress: 0,
          status: index == 0 ? 'તૈયાર' : 'બાકી',
          isActive: index == 0,
          isCompleted: false,
        ),
      );
    }

    _importChunks = _importChunks
        .map((chunk) {
          if (chunk.index < progress.currentChunkIndex) {
            return chunk.copyWith(
              progress: 1,
              status: 'પૂર્ણ થયું',
              isActive: false,
              isCompleted: true,
            );
          }

          if (chunk.index == progress.currentChunkIndex) {
            final done = progress.currentChunkProgress >= 1;
            return chunk.copyWith(
              progress: progress.currentChunkProgress.clamp(0, 1),
              status: done ? 'પૂર્ણ થયું' : 'ઇમ્પોર્ટ થઈ રહ્યું છે',
              isActive: !done,
              isCompleted: done,
            );
          }

          return chunk.copyWith(
            progress: 0,
            status: 'બાકી',
            isActive: false,
            isCompleted: false,
          );
        })
        .toList(growable: false);
  }

  // ─── Helpers ─────────────────────────────────────────────────

  void _recordLastWord(String rawText) {
    final words = rawText.trimRight().split(RegExp(r'\s+'));
    if (words.isNotEmpty && words.last.isNotEmpty) {
      _dbService.recordWordUsage(words.last);
      if (words.length >= 2) {
        _offlineEngine.recordBigram(words[words.length - 2], words.last);
      }
    }
  }

  void clearText() {
    if (imeMode) {
      _imeContextText = '';
      _suggestions = [];
      _activeConsonant = null;
      notifyListeners();
      return;
    }
    textController.clear();
    _suggestions = [];
    _activeConsonant = null;
    notifyListeners();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _fetchSerial++; // Invalidate any in-flight callbacks
    textController.removeListener(_onTextChanged);
    textController.dispose();

    _syncService.dispose();
    _mlService.dispose();
    super.dispose();
  }
}
