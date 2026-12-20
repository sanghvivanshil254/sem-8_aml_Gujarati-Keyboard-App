// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:gujarati_keyboard_app/main.dart';
import 'package:gujarati_keyboard_app/providers/keyboard_provider.dart';
import 'package:gujarati_keyboard_app/services/database_service.dart';
import 'package:gujarati_keyboard_app/widgets/gujarati_keyboard.dart';

class _NoOpDb extends DatabaseService {
  final Map<String, String> _prefs = {};

  @override
  Future<void> setPreference(String key, String value) async {
    _prefs[key] = value;
  }

  @override
  Future<String?> getPreference(String key) async => _prefs[key];
}

void main() {
  testWidgets('App renders smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const GujaratiKeyboardApp());
    await tester.pumpAndSettle();

    // Verify the app renders with the keyboard tab
    expect(find.text('કીબોર્ડ'), findsWidgets);
    expect(find.text('ઇતિહાસ'), findsWidgets);
  });

  testWidgets('GujaratiKeyboard toggles number row and action toolbar', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final provider = KeyboardProvider(
      dbService: _NoOpDb(),
      enablePredictions: false,
    );
    addTearDown(provider.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: const MaterialApp(
          home: Scaffold(body: SizedBox(height: 500, child: GujaratiKeyboard())),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('1'), findsOneWidget);
    expect(find.byIcon(Icons.settings_outlined), findsOneWidget);

    provider.toggleNumberRow();
    provider.toggleActionToolbar();
    await tester.pump();

    expect(find.text('1'), findsNothing);
    expect(find.byIcon(Icons.settings_outlined), findsNothing);
  });
}
