// Gujarati Keyboard App
// =====================
// A Flutter-based custom Gujarati keyboard application with BiLSTM
// powered next-word prediction, SQLite local history storage,
// trackpad spacebar, and arrow key navigation.
//
// Architecture:
//   lib/
//   ├── main.dart                    – App entry point
//   ├── screens/
//   │   ├── text_editor_screen.dart  – Main text editor UI
//   │   └── history_screen.dart      – Typing history view
//   ├── widgets/
//   │   ├── gujarati_keyboard.dart   – Keyboard assembly
//   │   ├── clipboard_panel.dart     – SwiftKey-style clipboard history panel
//   │   ├── suggestion_bar.dart      – Top suggestion bar
//   │   ├── arrow_keys.dart          – Navigation arrow keys
//   │   └── trackpad_spacebar.dart   – Long-press trackpad space
//   ├── keyboard/
//   │   └── gujarati_layout.dart     – Gujarati character layout
//   ├── providers/
//   │   └── keyboard_provider.dart   – State management
//   └── services/
//       ├── api_service.dart         – REST API communication
//       └── database_service.dart    – SQLite local storage

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'providers/keyboard_provider.dart';
import 'screens/text_editor_screen.dart';
import 'screens/history_screen.dart';
import 'screens/keyboard_setup_screen.dart';
import 'ime_main.dart' as ime_entry;
// Conditional web import – only compiled on web target
import 'db_web_init.dart' if (dart.library.io) 'db_stub_init.dart' as db_init;

@pragma('vm:entry-point')
void imeMain() {
  ime_entry.imeMain();
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // Keep decoded image cache bounded for low-end devices.
  PaintingBinding.instance.imageCache.maximumSize = 80;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 20 << 20;

  // Show user-visible error messages instead of blank screen
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    debugPrint('Flutter error: ${details.exceptionAsString()}');
  };

  // Initialize SQLite for web and desktop platforms.
  if (kIsWeb) {
    db_init.initDatabase();
  } else {
    final platform = defaultTargetPlatform;
    if (platform == TargetPlatform.windows ||
        platform == TargetPlatform.macOS ||
        platform == TargetPlatform.linux) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
    // Android / iOS use the sqflite native plugin directly – no override needed.
  }

  // Allow all orientations for landscape keyboard support
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  // Dark status bar
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFF1C1C1E),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  runApp(const GujaratiKeyboardApp());
}

class GujaratiKeyboardApp extends StatelessWidget {
  const GujaratiKeyboardApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => KeyboardProvider(),
      child: MaterialApp(
        title: 'ગુજરાતી કીબોર્ડ',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          colorSchemeSeed: const Color(0xFF0A84FF),
          scaffoldBackgroundColor: const Color(0xFF000000),
          appBarTheme: const AppBarTheme(
            backgroundColor: Color(0xFF1C1C1E),
            foregroundColor: Colors.white,
            elevation: 0,
          ),
          useMaterial3: true,
        ),
        home: const HomeScreen(),
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;
  bool _isKeyboardEnabled = false;
  bool _isKeyboardActive = false;
  bool _isChecking = true;

  static const _platform = MethodChannel('com.gujarati.keyboard/setup');

  @override
  void initState() {
    super.initState();
    _checkKeyboardStatus();
  }

  Future<void> _checkKeyboardStatus() async {
    if (!mounted) return;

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

  void _openSetupScreen() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const KeyboardSetupScreen()),
    ).then((_) => _checkKeyboardStatus());
  }

  @override
  Widget build(BuildContext context) {
    final showSetupBanner =
        !_isChecking && (!_isKeyboardEnabled || !_isKeyboardActive);

    return Scaffold(
      body: Column(
        children: [
          // Setup banner
          if (showSetupBanner)
            Material(
              color: const Color(0xFFFF9500),
              child: InkWell(
                onTap: _openSetupScreen,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: Row(
                      children: [
                        const Icon(
                          Icons.info_outline,
                          color: Colors.white,
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'કીબોર્ડ સેટઅપ પૂર્ણ કરો',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.arrow_forward_ios,
                          color: Colors.white,
                          size: 16,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          // Main content
          Expanded(child: _buildActiveScreen()),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: const Color(0xFF1C1C1E),
        indicatorColor: const Color(0xFF0A84FF).withValues(alpha: 0.2),
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() => _currentIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.keyboard, color: Color(0xFF8E8E93)),
            selectedIcon: Icon(Icons.keyboard, color: Color(0xFF0A84FF)),
            label: 'કીબોર્ડ',
          ),
          NavigationDestination(
            icon: Icon(Icons.history, color: Color(0xFF8E8E93)),
            selectedIcon: Icon(Icons.history, color: Color(0xFF0A84FF)),
            label: 'ઇતિહાસ',
          ),
        ],
      ),
    );
  }

  Widget _buildActiveScreen() {
    switch (_currentIndex) {
      case 1:
        return const HistoryScreen();
      case 0:
      default:
        return const TextEditorScreen();
    }
  }
}
