// Gujarati Keyboard App - Simplified Testing Screen
// ====================================================
// Clean interface with overlay-based keyboard that appears when focused.
// Uses OverlayEntry system inspired by flutter_keyboard_actions.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/keyboard_provider.dart';
import '../services/training_file_picker_service.dart';
import '../widgets/import_progress_card.dart';
import '../widgets/keyboard_overlay_controller.dart';

class TextEditorScreen extends StatefulWidget {
  const TextEditorScreen({super.key});

  @override
  State<TextEditorScreen> createState() => _TextEditorScreenState();
}

class _TextEditorScreenState extends State<TextEditorScreen> {
  final FocusNode _focusNode = FocusNode();
  final TrainingFilePickerService _trainingFilePickerService =
      TrainingFilePickerService();

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      resizeToAvoidBottomInset:
          false, // Important! Let overlay handle positioning
      appBar: AppBar(
        title: const Text(
          'ગુજરાતી કીબોર્ડ',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
        ),
        centerTitle: true,
        backgroundColor: const Color(0xFF1C1C1E),
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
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

              return PopupMenuButton<_ImportAction>(
                icon: const Icon(Icons.upload_file_outlined, size: 22),
                tooltip: 'ટ્રેનિંગ ડેટા ઇમ્પોર્ટ કરો',
                onSelected: (action) =>
                    _handleImportAction(context, provider, action),
                itemBuilder: (context) => const [
                  PopupMenuItem<_ImportAction>(
                    value: _ImportAction.editorText,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.notes_outlined),
                      title: Text('એડિટરનો ટેક્સ્ટ ઇમ્પોર્ટ કરો'),
                    ),
                  ),
                  PopupMenuItem<_ImportAction>(
                    value: _ImportAction.txtFile,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.description_outlined),
                      title: Text('TXT ફાઈલ ઇમ્પોર્ટ કરો'),
                    ),
                  ),
                ],
              );
            },
          ),
          Consumer<KeyboardProvider>(
            builder: (context, provider, _) {
              return IconButton(
                icon: const Icon(Icons.delete_outline, size: 22),
                onPressed: provider.clearText,
                tooltip: 'ટેક્સ્ટ ભૂંસો',
              );
            },
          ),
        ],
      ),
      body: KeyboardOverlay(
        config: KeyboardOverlayConfig(
          focusNode: _focusNode,
          keyboardBarColor: const Color(0xFF1C1C1E),
        ),
        child: SafeArea(bottom: false, child: _buildTestingArea()),
      ),
    );
  }

  Future<void> _handleImportAction(
    BuildContext context,
    KeyboardProvider provider,
    _ImportAction action,
  ) async {
    switch (action) {
      case _ImportAction.editorText:
        await _importEditorText(context, provider);
      case _ImportAction.txtFile:
        await pickAndImportTxtFile(
          context,
          provider,
          _trainingFilePickerService,
        );
    }
  }

  Widget _buildTestingArea() {
    return Consumer<KeyboardProvider>(
      builder: (context, provider, _) {
        return Column(
          children: [
            if (provider.isImporting)
              ImportProgressCard(provider: provider, maxVisibleChunks: 4),
            Expanded(
              child: Container(
                color: const Color(0xFF000000),
                padding: const EdgeInsets.all(16),
                child: GujaratiCustomInput(
                  focusNode: _focusNode,
                  controller: provider.textController,
                  hintText: 'અહીં ટાઈપ કરો...',
                  maxLines: null,
                  expands: true,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    height: 1.6,
                  ),
                  hintStyle: TextStyle(
                    color: Colors.white.withValues(alpha: 0.3),
                    fontSize: 18,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _importEditorText(
    BuildContext context,
    KeyboardProvider provider,
  ) async {
    final text = provider.textController.text;
    if (text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('પહેલા એડિટરમાં ટેક્સ્ટ પેસ્ટ કરો')),
      );
      return;
    }

    final now = DateTime.now();
    final stamp =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} '
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final result = await provider.importText(text, 'Editor Import $stamp');
    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.success
              ? '${result.wordsImported} ગુજરાતી શબ્દો ટ્રેનિંગમાં ઉમેરાયા'
              : (result.error ?? 'ઇમ્પોર્ટ નિષ્ફળ'),
        ),
      ),
    );
  }
}

enum _ImportAction { editorText, txtFile }
