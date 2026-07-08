// Gujarati Keyboard App - Keyboard Setup Screen
// ===============================================
// Guides users through enabling the keyboard in Android system settings
// and selecting it as their active input method.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class KeyboardSetupScreen extends StatefulWidget {
  const KeyboardSetupScreen({super.key});

  @override
  State<KeyboardSetupScreen> createState() => _KeyboardSetupScreenState();
}

class _KeyboardSetupScreenState extends State<KeyboardSetupScreen> {
  bool _isKeyboardEnabled = false;
  bool _isKeyboardActive = false;
  bool _isChecking = false;

  static const _platform = MethodChannel('com.gujarati.keyboard/setup');

  @override
  void initState() {
    super.initState();
    _checkKeyboardStatus();
  }

  Future<void> _checkKeyboardStatus() async {
    if (!mounted) return;
    setState(() => _isChecking = true);

    try {
      final enabled =
          await _platform.invokeMethod<bool>('isKeyboardEnabled') ?? false;
      final active =
          await _platform.invokeMethod<bool>('isKeyboardActive') ?? false;

      if (mounted) {
        setState(() {
          _isKeyboardEnabled = enabled;
          _isKeyboardActive = active;
          _isChecking = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isChecking = false);
      }
      debugPrint('Error checking keyboard status: $e');
    }
  }

  Future<void> _openKeyboardSettings() async {
    try {
      await _platform.invokeMethod('openInputMethodSettings');
      // Wait a bit then check status again
      await Future.delayed(const Duration(milliseconds: 500));
      _checkKeyboardStatus();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  Future<void> _openKeyboardPicker() async {
    try {
      await _platform.invokeMethod('openInputMethodPicker');
      await Future.delayed(const Duration(milliseconds: 500));
      _checkKeyboardStatus();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final allDone = _isKeyboardEnabled && _isKeyboardActive;

    return Scaffold(
      appBar: AppBar(title: const Text('કીબોર્ડ સેટઅપ'), centerTitle: true),
      body: _isChecking
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                // Header
                const Icon(
                  Icons.keyboard_alt_outlined,
                  size: 80,
                  color: Color(0xFF0A84FF),
                ),
                const SizedBox(height: 16),
                const Text(
                  'ગુજરાતી કીબોર્ડ સેટઅપ',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  allDone
                      ? 'તમારું કીબોર્ડ તૈયાર છે! 🎉'
                      : 'કીબોર્ડ ઉપયોગ કરવા માટે નીચેની સૂચનાઓ અનુસરો',
                  style: const TextStyle(
                    fontSize: 16,
                    color: Color(0xFF8E8E93),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),

                // Step 1: Enable keyboard
                _buildSetupCard(
                  stepNumber: '1',
                  title: 'કીબોર્ડ સક્રિય કરો',
                  subtitle: 'Android સેટિંગ્સમાં ગુજરાતી કીબોર્ડ ચાલુ કરો',
                  isDone: _isKeyboardEnabled,
                  buttonText: 'સેટિંગ્સ ખોલો',
                  onPressed: _openKeyboardSettings,
                  instructions: [
                    'Settings → Languages & input → On-screen keyboard',
                    'Manage keyboards → Enable "ગુજરાતી કીબોર્ડ"',
                  ],
                ),

                const SizedBox(height: 16),

                // Step 2: Select keyboard
                _buildSetupCard(
                  stepNumber: '2',
                  title: 'કીબોર્ડ પસંદ કરો',
                  subtitle: 'ગુજરાતી કીબોર્ડને એક્ટિવ કરો',
                  isDone: _isKeyboardActive,
                  buttonText: 'કીબોર્ડ બદલો',
                  onPressed: _isKeyboardEnabled ? _openKeyboardPicker : null,
                  instructions: [
                    'કોઈપણ ટેક્સ્ટ ફીલ્ડમાં ક્લિક કરો',
                    'Keyboard icon tap કરો (bottom right)',
                    '"ગુજરાતી કીબોર્ડ" પસંદ કરો',
                  ],
                ),

                const SizedBox(height: 32),

                // Test section
                if (allDone) ...[
                  const Divider(),
                  const SizedBox(height: 16),
                  const Text(
                    'કીબોર્ડ ટેસ્ટ કરો',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    decoration: InputDecoration(
                      hintText: 'અહીં ટાઈપ કરી જુઓ...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      filled: true,
                      fillColor: const Color(0xFF1C1C1E),
                    ),
                    maxLines: 3,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    '💡 Tip: જો ગુજરાતી કીબોર્ડ ન દેખાય તો, keyboard switch icon (⌨️) tap કરો અને "ગુજરાતી કીબોર્ડ" પસંદ કરો.',
                    style: TextStyle(fontSize: 13, color: Color(0xFF8E8E93)),
                  ),
                  const SizedBox(height: 24),
                ],

                // Refresh button
                OutlinedButton.icon(
                  onPressed: _checkKeyboardStatus,
                  icon: const Icon(Icons.refresh),
                  label: const Text('સ્થિતિ તપાસો'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),

                const SizedBox(height: 16),

                // Continue button
                if (allDone)
                  FilledButton(
                    onPressed: () => Navigator.pop(context),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF0A84FF),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    child: const Text(
                      'એપ ઉપયોગ કરો',
                      style: TextStyle(fontSize: 16),
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _buildSetupCard({
    required String stepNumber,
    required String title,
    required String subtitle,
    required bool isDone,
    required String buttonText,
    required VoidCallback? onPressed,
    required List<String> instructions,
  }) {
    return Card(
      color: const Color(0xFF1C1C1E),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isDone ? const Color(0xFF34C759) : const Color(0xFF3A3A3C),
          width: 2,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header with step number and status
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: isDone
                        ? const Color(0xFF34C759)
                        : const Color(0xFF3A3A3C),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: isDone
                        ? const Icon(Icons.check, color: Colors.white)
                        : Text(
                            stepNumber,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF8E8E93),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            if (!isDone) ...[
              const SizedBox(height: 16),
              // Instructions
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF2C2C2E),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: instructions.map((instruction) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('• ', style: TextStyle(fontSize: 16)),
                          Expanded(
                            child: Text(
                              instruction,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 12),
              // Action button
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: onPressed,
                  icon: const Icon(Icons.settings, size: 20),
                  label: Text(buttonText),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF0A84FF),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
