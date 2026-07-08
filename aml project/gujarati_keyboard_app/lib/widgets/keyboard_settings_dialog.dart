// Gujarati Keyboard App - Keyboard Settings Dialog
// ==================================================
// Bottom sheet with toggle options, a suggestion-count slider (3–6),
// an action toolbar toggle, and a link to the API settings screen.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/keyboard_provider.dart';
import '../screens/keyboard_setup_screen.dart';

bool _isSettingsSheetOpen = false;
bool _isSetupActionInProgress = false;
const MethodChannel _setupChannel = MethodChannel(
  'com.gujarati.keyboard/setup',
);

class KeyboardSettingsDialog extends StatelessWidget {
  const KeyboardSettingsDialog({super.key});

  Future<bool> _isKeyboardAlreadyDefault() async {
    try {
      return await _setupChannel.invokeMethod<bool>('isKeyboardActive') ??
          false;
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<KeyboardProvider>(
      builder: (context, provider, _) {
        final maxSheetHeight = MediaQuery.of(context).size.height * 0.92;
        return Container(
          decoration: const BoxDecoration(
            color: Color(0xFF2C2C2E),
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxSheetHeight),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Handle bar
                    Container(
                      margin: const EdgeInsets.only(top: 12, bottom: 8),
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFF8E8E93),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),

                    // Title row
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 8,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'કીબોર્ડ સેટિંગ્સ',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.close,
                              color: Color(0xFF8E8E93),
                            ),
                            onPressed: () => Navigator.pop(context),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                          ),
                        ],
                      ),
                    ),

                    const Divider(color: Color(0xFF48484A), height: 1),

                    // ─── Toggle switches ─────────────────────────────
                    _buildToggle(
                      icon: Icons.lightbulb_outline,
                      title: 'સજેશન બાર',
                      subtitle: 'AI શબ્દ સૂચનો',
                      value: provider.showSuggestionBar,
                      onChanged: (_) => provider.toggleSuggestionBar(),
                    ),

                    _buildToggle(
                      icon: Icons.copy_outlined,
                      title: 'ઍક્શન ટૂલબાર',
                      subtitle: 'Clipboard, Copy, Cut, Select All',
                      value: provider.showActionToolbar,
                      onChanged: (_) => provider.toggleActionToolbar(),
                    ),

                    _buildToggle(
                      icon: Icons.dialpad,
                      title: 'નંબર પંક્તિ',
                      subtitle: 'ઉપર નંબર સ્ટ્રિપ',
                      value: provider.showNumberRow,
                      onChanged: (_) => provider.toggleNumberRow(),
                    ),

                    _buildToggle(
                      icon: Icons.keyboard_arrow_up,
                      title: 'એરો કીઝ',
                      subtitle: 'કર્સર નેવિગેશન',
                      value: provider.showArrowKeys,
                      onChanged: (_) => provider.toggleArrowKeys(),
                    ),

                    const Divider(color: Color(0xFF48484A), height: 1),

                    // ─── Suggestion count slider ──────────────────────
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.format_list_numbered,
                                color: Color(0xFF0A84FF),
                                size: 22,
                              ),
                              const SizedBox(width: 14),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'સૂચન સંખ્યા',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  Text(
                                    'સ્ક્રીન ઉપર ${provider.numSuggestions} સૂચનો',
                                    style: const TextStyle(
                                      color: Color(0xFF8E8E93),
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFF0A84FF,
                                  ).withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${provider.numSuggestions}',
                                  style: const TextStyle(
                                    color: Color(0xFF0A84FF),
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              activeTrackColor: const Color(0xFF0A84FF),
                              inactiveTrackColor: const Color(0xFF48484A),
                              thumbColor: const Color(0xFF0A84FF),
                              overlayColor: const Color(
                                0xFF0A84FF,
                              ).withValues(alpha: 0.2),
                              trackHeight: 3.0,
                              tickMarkShape: const RoundSliderTickMarkShape(
                                tickMarkRadius: 2.5,
                              ),
                              activeTickMarkColor: Colors.white,
                              inactiveTickMarkColor: const Color(0xFF8E8E93),
                              showValueIndicator: ShowValueIndicator.onDrag,
                              valueIndicatorColor: const Color(0xFF0A84FF),
                              valueIndicatorTextStyle: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                              ),
                            ),
                            child: Slider(
                              value: provider.numSuggestions.toDouble(),
                              min: 3,
                              max: 6,
                              divisions: 3,
                              label: '${provider.numSuggestions} સૂચનો',
                              onChanged: (v) =>
                                  provider.setNumSuggestions(v.round()),
                            ),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: const [
                              Text(
                                '3 (ઝડપી)',
                                style: TextStyle(
                                  color: Color(0xFF8E8E93),
                                  fontSize: 11,
                                ),
                              ),
                              Text(
                                '6 (વ્યાપક)',
                                style: TextStyle(
                                  color: Color(0xFF8E8E93),
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const Divider(color: Color(0xFF48484A), height: 1),

                    // ─── Default Keyboard Setup ─────────────────────
                    ListTile(
                      leading: const Icon(
                        Icons.keyboard_alt_outlined,
                        color: Color(0xFF0A84FF),
                        size: 24,
                      ),
                      title: const Text(
                        'ડિફૉલ્ટ કીબોર્ડ સેટ કરો',
                        style: TextStyle(color: Colors.white, fontSize: 16),
                      ),
                      subtitle: const Text(
                        'Android માં ગુજરાતી કીબોર્ડ default બનાવો',
                        style: TextStyle(
                          color: Color(0xFF8E8E93),
                          fontSize: 13,
                        ),
                      ),
                      trailing: const Icon(
                        Icons.arrow_forward_ios,
                        color: Color(0xFF8E8E93),
                        size: 16,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                      ),
                      onTap: () async {
                        if (_isSetupActionInProgress) return;
                        _isSetupActionInProgress = true;

                        try {
                          // Never launch app setup route from IME overlay window.
                          if (provider.imeMode) {
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'ડિફૉલ્ટ કીબોર્ડ સેટઅપ માટે એપ ખોલો',
                                ),
                                duration: Duration(milliseconds: 1400),
                              ),
                            );
                            return;
                          }

                          final alreadyDefault =
                              await _isKeyboardAlreadyDefault();
                          if (!context.mounted) return;

                          if (alreadyDefault) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'ગુજરાતી કીબોર્ડ પહેલેથી default છે',
                                ),
                                duration: Duration(milliseconds: 1200),
                              ),
                            );
                            return;
                          }

                          final navigator = Navigator.of(
                            context,
                            rootNavigator: true,
                          );
                          navigator.pop();
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (!navigator.mounted) return;
                            navigator.push(
                              MaterialPageRoute(
                                builder: (_) => const KeyboardSetupScreen(),
                              ),
                            );
                          });
                        } finally {
                          _isSetupActionInProgress = false;
                        }
                      },
                    ),

                    const Divider(color: Color(0xFF48484A), height: 1),

                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildToggle({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return SwitchListTile(
      secondary: Icon(icon, color: const Color(0xFF0A84FF), size: 24),
      title: Text(
        title,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 16,
          fontWeight: FontWeight.w500,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(color: Color(0xFF8E8E93), fontSize: 13),
      ),
      value: value,
      onChanged: onChanged,
      activeThumbColor: const Color(0xFF0A84FF),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
    );
  }
}

/// Show keyboard settings bottom sheet.
void showKeyboardSettings(BuildContext context) {
  if (_isSettingsSheetOpen || !context.mounted) {
    return;
  }

  _isSettingsSheetOpen = true;
  final provider = context.read<KeyboardProvider>();
  provider.setImeModalTouchBlocking(true);

  showModalBottomSheet(
    context: context,
    useRootNavigator: true,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    isDismissible: false,
    enableDrag: false,
    barrierColor: const Color(0x99000000),
    builder: (_) => const KeyboardSettingsDialog(),
  ).whenComplete(() {
    _isSettingsSheetOpen = false;
    provider.setImeModalTouchBlocking(false);
  });
}
