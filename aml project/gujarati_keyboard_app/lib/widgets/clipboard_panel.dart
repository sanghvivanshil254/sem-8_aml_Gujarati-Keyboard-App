import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../providers/keyboard_provider.dart';
import '../services/database_service.dart';

// ── Theme (matches gujarati_keyboard.dart palette) ─────────
const Color _kBgColor = Color(0xFF1B1B1D);
const Color _kCardBg = Color(0xFF2C2C2E);
const Color _kCardBorder = Color(0xFF3A3A3C);
const Color _kAccent = Color(0xFF0A84FF);
const Color _kPinColor = Color(0xFFFF9F0A);
const Color _kDeleteColor = Color(0xFFFF453A);
const Color _kTextPrimary = Colors.white;
const Color _kTextSecondary = Color(0xFF8E8E93);
const Color _kToolbarBg = Color(0xFF2C2C2E);

/// SwiftKey-style clipboard history panel shown inside the keyboard area.
///
/// Loads history from [DatabaseService], renders cards with tap-to-paste,
/// pin/unpin and delete support.  Fully replaces the VirtualKeyboard when
/// the clipboard panel is active.
class ClipboardPanel extends StatefulWidget {
  final KeyboardProvider provider;
  final double height;

  const ClipboardPanel({
    super.key,
    required this.provider,
    required this.height,
  });

  @override
  State<ClipboardPanel> createState() => _ClipboardPanelState();
}

class _ClipboardPanelState extends State<ClipboardPanel> {
  List<ClipboardHistoryEntry> _entries = [];
  bool _isLoading = true;
  bool _isReloading = false;
  String? _lastClipboardSnapshot;

  KeyboardProvider get _provider => widget.provider;
  DatabaseService get _db => _provider.dbService;

  @override
  void initState() {
    super.initState();
    _lastClipboardSnapshot = _provider.lastClipboardText;
    _loadHistory();
    // Listen for provider changes (e.g. new copy/paste) to refresh list
    _provider.addListener(_onProviderChanged);
  }

  @override
  void dispose() {
    _provider.removeListener(_onProviderChanged);
    super.dispose();
  }

  void _onProviderChanged() {
    if (!_provider.showClipboardPanel) return;

    final currentClipboard = _provider.lastClipboardText;
    if (currentClipboard == _lastClipboardSnapshot) {
      return;
    }
    _lastClipboardSnapshot = currentClipboard;

    // Reload only when clipboard content actually changes.
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    if (_isReloading) return;
    _isReloading = true;
    try {
      final entries = await _db.getClipboardHistory(limit: 40);
      if (mounted) {
        setState(() {
          _entries = entries;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
      debugPrint('ClipboardPanel: load error $e');
    } finally {
      _isReloading = false;
    }
  }

  Future<void> _pasteEntry(String text) async {
    // Insert the entry text into the editor via provider
    if (_provider.imeMode) {
      try {
        final channel = const MethodChannel('com.gujarati.keyboard/ime');
        await channel.invokeMethod('insertText', {'text': text});
      } catch (e) {
        debugPrint('ClipboardPanel: IME paste error $e');
      }
    } else {
      _provider.insertCharacter(text);
    }
    // Don't close clipboard panel – user must press "<" to close
  }

  Future<void> _togglePin(ClipboardHistoryEntry entry) async {
    final id = entry.id;
    if (id == null) return;
    await _db.togglePinClipboardEntry(id, !entry.isPinned);
    _loadHistory();
  }

  Future<void> _deleteEntry(int id) async {
    await _db.deleteClipboardEntry(id);
    _loadHistory();
  }

  Future<void> _clearAll() async {
    await _db.clearClipboardHistory();
    _loadHistory();
  }

  // ── Build ──────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Container(
      height: widget.height,
      color: _kBgColor,
      child: Column(
        children: [
          _buildToolbar(),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: _kAccent,
                      ),
                    ),
                  )
                : _entries.isEmpty
                ? _buildEmptyState()
                : _buildHistoryList(),
          ),
        ],
      ),
    );
  }

  /// SwiftKey-style toolbar row at top of the panel.
  Widget _buildToolbar() {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: const BoxDecoration(
        color: _kToolbarBg,
        border: Border(bottom: BorderSide(color: _kCardBorder, width: 0.5)),
      ),
      child: Row(
        children: [
          // Close / back arrow
          _toolbarIcon(Icons.arrow_back_ios_new_rounded, () {
            _provider.closeClipboardPanel();
          }),
          const SizedBox(width: 4),
          // Title
          const Text(
            'ક્લિપબોર્ડ',
            style: TextStyle(
              color: _kTextPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
          // Paste from system clipboard
          _toolbarIcon(Icons.content_paste_go_rounded, () async {
            _provider.pasteFromClipboard();
            // Don't close – stay on clipboard panel
          }, tooltip: 'પેસ્ટ'),
          // Edit / select all
          _toolbarIcon(Icons.select_all_rounded, () {
            _provider.selectAll();
          }, tooltip: 'બધું પસંદ'),
          // Clear all
          if (_entries.isNotEmpty)
            _toolbarIcon(
              Icons.delete_sweep_outlined,
              _clearAll,
              tooltip: 'બધું ભૂંસો',
              color: _kDeleteColor,
            ),
        ],
      ),
    );
  }

  Widget _toolbarIcon(
    IconData icon,
    VoidCallback onTap, {
    String? tooltip,
    Color color = _kTextSecondary,
  }) {
    final btn = InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Icon(icon, color: color, size: 20),
      ),
    );
    if (tooltip != null) {
      return Tooltip(message: tooltip, child: btn);
    }
    return btn;
  }

  /// Empty-state placeholder.
  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: const [
          Icon(Icons.content_paste_off_rounded, size: 40, color: _kCardBorder),
          SizedBox(height: 8),
          Text(
            'કોઈ ક્લિપબોર્ડ ઇતિહાસ નથી',
            style: TextStyle(color: _kTextSecondary, fontSize: 13),
          ),
          SizedBox(height: 4),
          Text(
            'કોપી/કટ કરેલ ટેક્સ્ટ અહીં દેખાશે',
            style: TextStyle(color: Color(0xFF636366), fontSize: 11),
          ),
        ],
      ),
    );
  }

  /// Scrollable list of clipboard history cards.
  Widget _buildHistoryList() {
    // Separate pinned from unpinned
    final pinned = _entries.where((e) => e.isPinned).toList();
    final unpinned = _entries.where((e) => !e.isPinned).toList();

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      children: [
        if (pinned.isNotEmpty) ...[
          _sectionHeader('📌 પિન કરેલ'),
          ...pinned.map(_buildCard),
          const SizedBox(height: 4),
        ],
        if (unpinned.isNotEmpty) ...[
          if (pinned.isNotEmpty) _sectionHeader('તાજેતરની'),
          ...unpinned.map(_buildCard),
        ],
      ],
    );
  }

  Widget _sectionHeader(String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 4, top: 2),
      child: Text(
        text,
        style: const TextStyle(
          color: _kTextSecondary,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  /// Individual clipboard entry card – tap to paste, with pin & delete.
  Widget _buildCard(ClipboardHistoryEntry entry) {
    final preview = entry.text.length > 80
        ? '${entry.text.substring(0, 80)}…'
        : entry.text;
    final timeAgo = _formatTimestamp(entry.timestamp);

    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Material(
        color: _kCardBg,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => _pasteEntry(entry.text),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: entry.isPinned
                    ? _kPinColor.withValues(alpha: 0.4)
                    : _kCardBorder,
                width: 0.5,
              ),
            ),
            child: Row(
              children: [
                // Text content (expanded)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        preview,
                        style: const TextStyle(
                          color: _kTextPrimary,
                          fontSize: 13,
                          height: 1.3,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        timeAgo,
                        style: const TextStyle(
                          color: _kTextSecondary,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
                // Pin button
                _cardAction(
                  entry.isPinned
                      ? Icons.push_pin_rounded
                      : Icons.push_pin_outlined,
                  entry.isPinned ? _kPinColor : _kTextSecondary,
                  () => _togglePin(entry),
                ),
                // Delete button
                _cardAction(
                  Icons.close_rounded,
                  _kTextSecondary,
                  () => _deleteEntry(entry.id!),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _cardAction(IconData icon, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Icon(icon, color: color, size: 18),
      ),
    );
  }

  String _formatTimestamp(DateTime timestamp) {
    final now = DateTime.now();
    final diff = now.difference(timestamp);
    if (diff.inMinutes < 1) return 'હમણાંજ';
    if (diff.inHours < 1) return '${diff.inMinutes} મિ. પહેલાં';
    if (diff.inDays < 1) return '${diff.inHours} ક. પહેલાં';
    if (diff.inDays == 1) return 'ગઈકાલે';
    if (diff.inDays < 7) return '${diff.inDays} દિ. પહેલાં';
    return '${timestamp.day}/${timestamp.month}/${timestamp.year}';
  }
}
