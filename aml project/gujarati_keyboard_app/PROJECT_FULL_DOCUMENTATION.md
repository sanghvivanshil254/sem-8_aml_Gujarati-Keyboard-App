# ગુજરાતી કીબોર્ડ — Complete Project Documentation

> **Single-source documentation** for architecture, implementation, ML model, keyboard overlay system, Android IME setup, performance audit, and data flow.
>
> Last updated: March 8, 2026

---

## Table of Contents

1. [Introduction](#1-introduction)
2. [Architecture Overview](#2-architecture-overview)
3. [Folder Structure](#3-folder-structure)
4. [Runtime Modes](#4-runtime-modes)
5. [BiLSTM Model — Training, Conversion & On-Device Inference](#5-bilstm-model)
6. [Prediction Pipeline](#6-prediction-pipeline)
7. [State Management](#7-state-management)
8. [Keyboard Overlay System (In-App)](#8-keyboard-overlay-system)
9. [Android IME Setup & Usage](#9-android-ime-setup--usage)
10. [Database Schema & Operations](#10-database-schema--operations)
11. [Dart Data Models](#11-dart-data-models)
12. [Backend API Models (Pydantic)](#12-backend-api-models)
13. [File Inventory & Line Counts](#13-file-inventory--line-counts)
14. [Libraries & Packages](#14-libraries--packages)
15. [Routes & Channels](#15-routes--channels)
16. [Training Data Import Flow](#16-training-data-import-flow)
17. [Performance Audit & Known Bottlenecks](#17-performance-audit--known-bottlenecks)
18. [Getting Started](#18-getting-started)
19. [Deployment](#19-deployment)
20. [API Endpoints](#20-api-endpoints)

---

## 1) Introduction

Gujarati Keyboard App is a Flutter application that provides:

- A **custom Gujarati typing keyboard** inside the app (editor mode) using OverlayEntry.
- A **system-wide Android IME keyboard** via `InputMethodService` (works in WhatsApp, Chrome, etc.).
- **AI-powered next-word suggestions** using a Bidirectional LSTM (BiLSTM) neural network.
- **Offline-first prediction** via on-device TFLite model + N-gram engine + local word frequency learning.
- **Local persistence** for typing history, word frequency, preferences, and clipboard history via SQLite.

The project also contains a **Python backend** (FastAPI + TensorFlow/Keras) for model training, conversion, and optional server-based predictions.

**Primary goals:**
- Gujarati-first typing UX with complete Unicode support (U+0A80–U+0AFF).
- Works with or without network — fully offline capable.
- Learns from local user behavior over time (word frequency, bigram patterns).
- Can be enabled as a system-wide Android keyboard.

---

## 2) Architecture Overview

```
┌─────────────────────────────────────────────────────────────────┐
│                         USER INPUT                               │
│              Physical touch → Flutter gesture system              │
└───────────────────────────┬─────────────────────────────────────┘
                            │
                            ▼
┌─────────────────────────────────────────────────────────────────┐
│                      KEYBOARD UI LAYER                           │
│                                                                   │
│  GujaratiKeyboard (Consumer<KeyboardProvider>)                   │
│    ├── SuggestionBar          ← AI prediction chips              │
│    ├── VirtualKeyboard        ← Key matrix rendering             │
│    ├── TrackpadSpaceBar       ← Long-press cursor trackpad       │
│    ├── ArrowKeys              ← 4-direction cursor nav           │
│    ├── EmojiGifPanel          ← Emoji/GIF picker                 │
│    └── ClipboardPanel         ← SwiftKey-style clipboard         │
│                                                                   │
│  Entry Points:                                                    │
│    main.dart      → In-app overlay keyboard                      │
│    ime_main.dart  → Android IME system keyboard                  │
└───────────────────────────┬─────────────────────────────────────┘
                            │
                            ▼
┌─────────────────────────────────────────────────────────────────┐
│                  STATE MANAGEMENT                                 │
│                  KeyboardProvider (ChangeNotifier)                │
│                                                                   │
│  _fetchSuggestions() → SyncService.getPredictionsDebounced()     │
│  _getLocalSuggestions() → DatabaseService.getWordsWithPrefix()   │
│  _mergeSuggestions() → deduplicate & merge                       │
└───────────────────────────┬─────────────────────────────────────┘
                            │
                            ▼
┌─────────────────────────────────────────────────────────────────┐
│                    PREDICTION LAYER                               │
│                                                                   │
│  Priority Chain (SyncService):                                   │
│  1. LRU Cache (sub-ms)                                           │
│  2. N-gram engine: prefix match + bigram context (SQLite)        │
│  3. TFLite BiLSTM: on-device character-level inference           │
│  4. Common-word fallback                                         │
└───────────────────────────┬─────────────────────────────────────┘
                            │
                            ▼
┌─────────────────────────────────────────────────────────────────┐
│                   SUGGESTION DISPLAY                              │
│                   SuggestionBar widget                            │
│                                                                   │
│  Top 3-6 prediction chips with confidence scores                 │
│  Offline indicator (green bolt icon)                             │
│  Tap to accept → auto-record word usage + bigram                 │
└─────────────────────────────────────────────────────────────────┘
```

---

## 3) Folder Structure

```text
gujarati_keyboard_app/
├─ lib/
│  ├─ main.dart                          # App entry, HomeScreen, bottom nav, setup banner
│  ├─ ime_main.dart                      # IME entrypoint for Android InputMethodService
│  ├─ db_web_init.dart                   # Web SQLite FFI init
│  ├─ db_stub_init.dart                  # No-op stub for non-web platforms
│  │
│  ├─ models/
│  │  └─ prediction_suggestion.dart      # PredictionSuggestion data class (word + confidence)
│  │
│  ├─ keyboard/
│  │  ├─ gujarati_layout.dart            # Gujarati char rows, matras, symbols, digit layout
│  │  ├─ keyboard_metrics.dart           # IME height constants, key sizing, row padding
│  │  └─ virtual_keyboard.dart           # VirtualKeyboardKey data class + key matrix parser
│  │
│  ├─ providers/
│  │  └─ keyboard_provider.dart          # Central ChangeNotifier: text, suggestions, settings, IME channel
│  │
│  ├─ screens/
│  │  ├─ text_editor_screen.dart         # In-app typing surface + overlay keyboard + training import
│  │  ├─ history_screen.dart             # 3 tabs: typing history, top words, training data
│  │  ├─ clipboard_history_screen.dart   # (Unused — clipboard integrated via ClipboardPanel widget)
│  │  └─ keyboard_setup_screen.dart      # Android IME enable/select 2-step guide
│  │
│  ├─ services/
│  │  ├─ sync_service.dart               # Prediction orchestrator: cache → N-gram → TFLite → fallback
│  │  ├─ prediction_cache.dart           # LRU + TTL in-memory prediction cache
│  │  ├─ offline_prediction_engine.dart  # N-gram, prefix, bigram engine (SQLite + built-in map)
│  │  ├─ offline_prediction_service.dart # TFLite BiLSTM on-device inference (greedy extension)
│  │  ├─ database_service.dart           # SQLite schema (5 tables), CRUD, migrations
│  │  ├─ file_import_service.dart        # Training text import pipeline with chunking
│  │  ├─ training_file_picker_service.dart # FilePicker wrapper for .txt files
│  │  ├─ file_reader_native.dart         # dart:io file reading
│  │  └─ file_reader_web.dart            # Web stubs (no file system)
│  │
│  └─ widgets/
│     ├─ gujarati_keyboard.dart          # Main keyboard assembly: rows, actions, modes
│     ├─ suggestion_bar.dart             # Prediction chips + offline indicator
│     ├─ keyboard_overlay_controller.dart# OverlayEntry-based keyboard show/hide for in-app mode
│     ├─ keyboard_settings_dialog.dart   # Settings sheet: toggle bars, num suggestions slider
│     ├─ clipboard_panel.dart            # Pinnable clipboard history (SwiftKey-style)
│     ├─ emoji_gif_panel.dart            # Built-in emoji data (6 categories, ~1200 emojis)
│     ├─ trackpad_spacebar.dart          # Space + long-press cursor movement
│     └─ arrow_keys.dart                 # ← ↑ ↓ → cursor navigation keys
│
├─ android/
│  └─ app/src/main/
│     ├─ AndroidManifest.xml             # Activity + IME service registration + permissions
│     ├─ kotlin/.../MainActivity.kt      # Setup method channel (enable/select/check keyboard)
│     ├─ kotlin/.../GujaratiIMEService.kt# IME host: FlutterEngine, insets, method channel, rich content
│     └─ res/xml/method.xml              # Input method subtype: locale=gu, mode=keyboard
│
├─ assets/model/
│  ├─ gujarati_bilstm.tflite             # On-device BiLSTM model (717.5 KB)
│  └─ tokenizer.json                     # Character↔index mapping (58 vocab)
│
├─ backend/
│  ├─ model.py                           # BiLSTM training script (build + train + save)
│  ├─ dataset.py                         # Gujarati corpus, GujaratiTokenizer, sequence prep
│  ├─ convert_to_tflite.py               # Keras → TFLite conversion with quantization
│  ├─ api_server.py                      # FastAPI REST server (predict + generate + health)
│  ├─ test_api.py                        # API endpoint tests
│  ├─ requirements.txt                   # Python dependencies
│  └─ saved_model/                       # Training outputs (.keras + tokenizer.json)
│
├─ test/
│  ├─ widget_test.dart
│  ├─ api_and_models_test.dart
│  └─ offline_prediction_engine_test.dart
│
└─ pubspec.yaml                          # Flutter config, dependencies, asset registration
```

---

## 4) Runtime Modes

### 4.1 App Mode (In-App Editor)

- **Entry:** `lib/main.dart` → `main()`
- **UI:** HomeScreen with bottom navigation → TextEditorScreen, HistoryScreen
- **Keyboard:** Rendered as OverlayEntry (floating above content, appears on focus)
- **Text input:** Direct `TextEditingController` manipulation

### 4.2 IME Mode (System-Wide Keyboard)

- **Entry:** `lib/ime_main.dart` → `imeMain()` (marked with `@pragma('vm:entry-point')`)
- **Host:** Android `GujaratiIMEService` (extends `InputMethodService`)
- **Engine:** Dedicated `FlutterEngine` with plugins registered
- **UI:** Minimal — keyboard only, no text editor, transparent theme
- **Height:** 430dp portrait / 260dp landscape (configurable, clamped 150–680px)
- **Communication:** MethodChannel `com.gujarati.keyboard/ime`
- **Lifecycle:** `onCreate` → `onCreateInputView` (FlutterView) → `onStartInputView` (resume) → `onFinishInputView` (pause) → `onDestroy`

**IME Data Flow:**
```
User types in any app (WhatsApp, Chrome, etc.)
  → GujaratiIMEService hosts FlutterView
  → Dart imeMain() renders GujaratiKeyboard
  → Key press → KeyboardProvider.insertCharacter()
  → MethodChannel "insertText" → native commitText()
  → Text appears in target app
  → Predictions fetched → SuggestionBar updates
```

---

## 5) BiLSTM Model

### 5.1 Where the Model Lives

| Component | Location | Purpose |
|-----------|----------|---------|
| Training script | `backend/model.py` | Builds, trains, saves BiLSTM model |
| Corpus & tokenizer | `backend/dataset.py` | Gujarati text corpus + `GujaratiTokenizer` |
| TFLite converter | `backend/convert_to_tflite.py` | Converts `.keras` → `.tflite` |
| Trained Keras model | `backend/saved_model/gujarati_bilstm.keras` | Full training output |
| Trained tokenizer | `backend/saved_model/tokenizer.json` | Token mapping output |
| On-device TFLite model | `assets/model/gujarati_bilstm.tflite` | **Bundled in Flutter app** (717.5 KB) |
| On-device tokenizer | `assets/model/tokenizer.json` | **Bundled in Flutter app** (58 chars) |
| Server inference | `backend/api_server.py` | FastAPI prediction with loaded model |
| On-device inference | `lib/services/offline_prediction_service.dart` | `OfflinePredictionService` TFLite runtime |

> **Note:** The `.tflite` file must remain in `assets/model/` because `pubspec.yaml` registers it as a Flutter asset. The `lib/models/` folder contains Dart data classes (not ML model files).

### 5.2 Model Architecture

```
Input: [batch, 40] int32 (sequence of character indices)
  ↓
Embedding(vocab_size=58, dim=64)
  ↓
Bidirectional LSTM(128 units) → 256 output dims
  ↓
Dropout(0.2)
  ↓
Bidirectional LSTM(128 units) → 256 output dims
  ↓
Dropout(0.2)
  ↓
Dense(128, relu)
  ↓
Dense(58, softmax)
  ↓
Output: [batch, 58] float32 (next-character probability distribution)
```

| Parameter | Value |
|-----------|-------|
| Embedding Dim | 64 |
| LSTM Units | 128 per direction (256 bidirectional) |
| Layers | 2 BiLSTM layers |
| Sequence Length | 40 characters |
| Dropout | 0.2 |
| Optimizer | Adam (lr=0.001) |
| Loss | Categorical Cross-Entropy |
| Vocab Size | 58 (Gujarati chars + special tokens) |
| Model Size | 717.5 KB (.tflite) |
| Quantization | DEFAULT (dynamic range) |
| Training Epochs | 5 (with EarlyStopping + ReduceLROnPlateau) |

### 5.3 Tokenizer

Character-level tokenizer (`GujaratiTokenizer` in `backend/dataset.py`):

- **Special tokens:** `<PAD>` (0), `<UNK>` (1), `<BOS>` (2), `<EOS>` (3)
- **Whitespace:** newline (4), space (5)
- **Gujarati characters:** 52 chars covering consonants (ક–હ) and vowel signs/matras (ા–્)
- **Unicode range:** U+0A80–U+0AFF (Gujarati block)
- **Serialization:** JSON with `char_to_idx` and `idx_to_char` dictionaries

### 5.4 Training Pipeline

```
backend/dataset.py: GUJARATI_CORPUS (210+ sentences)
  ↓ clean_gujarati_text() — filter Unicode 0A80-0AFF, normalize whitespace
  ↓ GujaratiTokenizer.fit() — build char→idx vocabulary
  ↓ prepare_sequences() — overlapping [40-char, next-char] pairs
  ↓
backend/model.py: build_bilstm_model(vocab_size=58)
  ↓ train() — 5 epochs, batch=64, callbacks
  ↓ Save → saved_model/gujarati_bilstm.keras + tokenizer.json
  ↓
backend/convert_to_tflite.py:
  ↓ TFLiteConverter.from_concrete_functions()
  ↓ DEFAULT optimization, TFLITE_BUILTINS only
  ↓ Save → gujarati_bilstm.tflite (717.5 KB)
  ↓ Copy to assets/model/ for Flutter bundling
```

### 5.5 On-Device Inference (Flutter)

**File:** `lib/services/offline_prediction_service.dart` — `OfflinePredictionService`

**Initialization:**
- Lazy load on first prediction request
- Loads `.tflite` model + `tokenizer.json` from Flutter assets
- 2 CPU threads, XNNPACK disabled (emulator stability)

**Greedy Extension Algorithm:**
1. Extract trailing partial word from input text
2. Get top-K diverse starting characters from model
3. For each starting char, greedily extend with top-1 predictions
4. Stop at word boundary (non-letter) or maxExtendChars (10)
5. Return top N candidates sorted by probability

**Preprocessing:**
- `_cleanText()` — remove non-Gujarati, normalize spaces
- `_preprocessIntoBuffer()` — tokenize into fixed-size [1, 40] input tensor (zero-copy)
- `_trailingPartialWord()` — extract incomplete word for completion

---

## 6) Prediction Pipeline

```
User types character
  ↓ (debounce 50ms)
  ↓
SyncService.getPredictions(text)
  ↓
  ┌─ 1. LRU Cache ─── hit? → return cached (sub-ms)
  │
  ├─ 2. OfflinePredictionEngine.predict()
  │      ├─ Prefix match from SQLite word_frequency
  │      ├─ Bigram context from _bigramMap + learned bigrams
  │      └─ Common word fallback (~60 words)
  │
  ├─ 3. OfflinePredictionService.predict() [TFLite]
  │      ├─ Character-level BiLSTM inference
  │      └─ Greedy word extension (3 suggestions × ~10 chars)
  │
  └─ 4. Fallback → return N-gram results if available
  ↓
  Store in cache (TTL: 120–300s, LRU bounded)
  ↓
  SuggestionBar renders top 3-6 chips
  ↓
  User taps suggestion → acceptSuggestion()
  → Replace partial word + record frequency + record bigram
```

**Cache Strategy:**
- Key = last 3–4 words of input text (normalized)
- LRU eviction when capacity exceeded
- TTL per entry (120s default, 300s for offline predictions)

---

## 7) State Management

**Package:** Provider (ChangeNotifier)

**Central class:** `KeyboardProvider` (~991 lines)

### Core State Properties
- `_currentText` / `_imeContextText` — text input buffer
- `_suggestions` — predicted word list
- `_showNumbers` / `_gujaratiExtended` — keyboard mode flags
- `_activeConsonant` — for dynamic matra row generation
- `_imePanelHeightDp` — IME window height

### Persisted UI Settings
| Setting | Default | Description |
|---------|---------|-------------|
| `showSuggestionBar` | ON | Show prediction chips above keyboard |
| `showNumberRow` | ON | Show number/symbol row |
| `showArrowKeys` | OFF | Show ← ↑ ↓ → cursor keys |
| `showActionToolbar` | ON | Show clipboard/emoji/settings toolbar |
| `numSuggestions` | 3 | Number of suggestions (3–6) |

### Key Methods
- `insertCharacter()`, `deleteCharacter()`, `deleteWord()`, `insertSpace()`, `insertNewline()`
- `moveCursorLeft/Right/Up/Down()`
- `acceptSuggestion()` — replaces partial word, records frequency + bigram
- `toggleNumbers()`, `toggleGujaratiExtended()`, `openSymbolsPage()`
- `setActiveConsonant()` / `clearActiveConsonant()`
- `_fetchSuggestions()` — debounced prediction via SyncService
- `copyToClipboard()`, `cutToClipboard()`, `pasteFromClipboard()`
- `importFile()`, `importText()`, `importTxtBytes()` — training data import

### IME MethodChannel
- Listens to: `updateContext`, `clipboardChanged`, `setImePanelHeightDp`
- Sends: `insertText`, `deleteBackward`, `moveCursorLeft/Right`, etc.

---

## 8) Keyboard Overlay System

The in-app keyboard uses Flutter's `OverlayEntry` system to render above content — like a native system keyboard.

### How It Works

```
User taps TextField
  → FocusNode.hasFocus = true
  → _onFocusChanged() listener fires
  → _insertOverlay() called
  → OverlayEntry positioned at bottom of screen
  → GujaratiKeyboard renders in overlay (z-index above all content)

User taps outside
  → FocusNode.unfocus()
  → _removeOverlay() called
  → Keyboard disappears
```

### Key Components

**`KeyboardOverlay`** (StatefulWidget + WidgetsBindingObserver):
- Wraps any screen to enable overlay keyboard
- Manages OverlayEntry lifecycle via FocusNode listener
- Responds to `didChangeMetrics()` for repositioning

**`GujaratiCustomInput`** (TextField wrapper):
- Sets `keyboardType: TextInputType.none` to prevent native keyboard
- Attaches FocusNode for overlay triggering

**`KeyboardOverlayConfig`** (data class):
- `focusNode` — required, tracks input focus
- Colors, height customization

### Critical Settings

```dart
// 1. Prevent native keyboard
TextField(keyboardType: TextInputType.none)

// 2. Let overlay handle layout
Scaffold(resizeToAvoidBottomInset: false)

// 3. Clean up focus
@override
void dispose() {
  _focusNode.dispose();
  super.dispose();
}
```

### Visual Architecture

```
Screen not focused:               Screen focused:
┌─────────────────┐              ┌─────────────────┐
│                 │              │   TextField     │
│   TextField     │              │                 │
│   (full height) │              ├═════════════════┤ ← Overlay
│                 │              ║ GujaratiKeyboard║ ← Floats above
│  Tap to focus…  │              ║ (on focus)      ║
└─────────────────┘              └─────────────────┘
```

### Overlay Advantages
- **Screen real estate:** Full screen when not typing (keyboard hidden)
- **Native-like:** Appears/dismisses like system keyboard
- **Flexible:** Works with any TextField, dialogs, bottom sheets
- **Performance:** Overlay renders independently, no layout recalculations

### Overlay Troubleshooting

| Problem | Cause | Fix |
|---------|-------|-----|
| Keyboard doesn't appear | FocusNode not attached | Ensure `TextField(focusNode: _focusNode)` |
| Native keyboard appears | keyboardType wrong | Set `TextInputType.none` |
| Keyboard covers text | Scaffold resizes | Set `resizeToAvoidBottomInset: false` |
| Overlay doesn't remove | Listener leak | Call `_focusNode.dispose()` in dispose |
| Wrong position | Missing metrics observer | Implement `WidgetsBindingObserver.didChangeMetrics()` |

---

## 9) Android IME Setup & Usage

### Understanding the Architecture

The app has **two parts:**
1. **Main App** — the editor/settings you see when launching
2. **IME Service** — the hidden keyboard that appears system-wide

The IME is an `InputMethodService` (like Gboard or SwiftKey) — not a screen overlay.

### First-Time Setup (2 Minutes)

1. **Install & Launch** — `flutter run` or install APK
2. **See orange banner** at top: "કીબોર્ડ સેટઅપ પૂર્ણ કરો" → tap it
3. **Step 1: Enable** — Opens Android Settings → Languages & input → On-screen keyboard → Manage keyboards → Enable "ગુજરાતી કીબોર્ડ"
4. **Step 2: Select** — Opens keyboard picker → Choose "ગુજરાતી કીબોર્ડ"
5. **Test** — Open any app, tap text field, Gujarati keyboard appears!

### Switching Keyboards

- **Keyboard icon** (⌨️) in navigation bar → Select "ગુજરાતી કીબોર્ડ"
- **Notification shade** → "Select input method" → Choose keyboard

### Re-Accessing Setup

Open app → Three-dot menu (⋮) → "કીબોર્ડ સેટઅપ" → Check green checkmarks

### Manual Enable Path
```
Android Settings → System → Languages & input → On-screen keyboard
  → Manage keyboards → Enable "ગુજરાતી કીબોર્ડ"
```

### Troubleshooting

- **Keyboard not showing:** Re-run setup, check both steps have ✓ green checkmarks
- **After install:** Some manufacturers (Samsung, Xiaomi) require device reboot
- **Method channels:** Setup uses `com.gujarati.keyboard/setup` channel:
  - `isKeyboardEnabled()` — checks if in `enabledInputMethodList`
  - `isKeyboardActive()` — checks `Settings.Secure.DEFAULT_INPUT_METHOD`
  - `openInputMethodSettings()` — opens Android settings
  - `openInputMethodPicker()` — shows keyboard switcher

### IME Native Service Details

**File:** `android/.../GujaratiIMEService.kt` (634 lines)

Key responsibilities:
- Creates dedicated `FlutterEngine` with `imeMain` dart entry point
- Computes keyboard insets and touchable region
- Method channel handlers: `insertText`, `deleteBackward`, `moveCursor*`, `getClipboard`, `selectAll`, `copySelected`, `cutSelected`, `insertRichContent`, `hideKeyboard`
- Height management: clamped to 150–680px range
- Rich content support: downloads media (GIF/PNG) via `InputContentInfo`
- Guard band (12–18dp) prevents accidental taps leaking to host app

---

## 10) Database Schema & Operations

**Engine:** SQLite via `sqflite`  
**Database:** `gujarati_keyboard.db`  
**Version:** 2

### Tables

#### typing_history
| Column | Type | Constraints |
|--------|------|-------------|
| id | INTEGER | PK AUTOINCREMENT |
| text | TEXT | NOT NULL |
| prediction | TEXT | |
| timestamp | TEXT | NOT NULL |

#### word_frequency
| Column | Type | Constraints |
|--------|------|-------------|
| id | INTEGER | PK AUTOINCREMENT |
| word | TEXT | UNIQUE NOT NULL |
| frequency | INTEGER | NOT NULL DEFAULT 1 |
| last_used | TEXT | NOT NULL |

#### preferences
| Column | Type | Constraints |
|--------|------|-------------|
| key | TEXT | PRIMARY KEY |
| value | TEXT | NOT NULL |

#### clipboard_history
| Column | Type | Constraints |
|--------|------|-------------|
| id | INTEGER | PK AUTOINCREMENT |
| text | TEXT | NOT NULL |
| is_pinned | INTEGER | NOT NULL DEFAULT 0 |
| timestamp | TEXT | NOT NULL |

#### training_imports
| Column | Type | Constraints |
|--------|------|-------------|
| id | INTEGER | PK AUTOINCREMENT |
| file_name | TEXT | NOT NULL |
| cleaned_text | TEXT | NOT NULL |
| words_imported | INTEGER | |
| bigrams_learned | INTEGER | |
| imported_at | TEXT | NOT NULL |

### Indexes

- `idx_word_frequency` on `word_frequency(word)`
- `idx_word_freq_count` on `word_frequency(frequency DESC)`
- `idx_clipboard_timestamp` on `clipboard_history(timestamp DESC)`

### Migration

- Version 1 → 2: Adds `is_pinned` column to `clipboard_history`

### Key API Methods (DatabaseService)

**Typing history:** `saveHistory()`, `getRecentHistory()`, `clearHistory()`

**Word learning:** `recordWordUsage()`, `incrementFrequencyKey()`, `incrementFrequencyKeys()`, `getTopWords()`, `getWordsWithPrefix()`, `getImportedWordsWithPrefix()`, `getTopImportedWords()`

**Preferences:** `setPreference()`, `getPreference()`

**Clipboard:** `saveClipboardEntry()`, `getClipboardHistory()`, `togglePinClipboardEntry()`, `deleteClipboardEntry()`, `clearClipboardHistory()`

**Training imports:** `saveTrainingImport()`, `updateTrainingImport()`, `getTrainingImports()`, `getTrainingImportsPreview()`, `deleteTrainingImport()`, `clearTrainingImports()`, `clearImportedLearningData()`

### Learning Data Conventions

- User-typed word frequency stored as plain words in `word_frequency`
- User bigrams stored as `_bg_{word1}_{word2}` keys
- Imported training words stored as `_tdw_{word}` (rebuildable prefix)
- Imported training bigrams stored as `_tdbg_{word1}_{word2}`

---

## 11) Dart Data Models

### PredictionSuggestion (`lib/models/prediction_suggestion.dart`)
```dart
class PredictionSuggestion {
  final String word;          // Predicted word
  final double confidence;    // Score 0.0–1.0
}
```
- JSON serialization: `fromJson()`, `toJson()`
- Equality by `word` only

### TypingHistoryEntry (`lib/services/database_service.dart`)
- Fields: `id`, `text`, `prediction`, `timestamp`

### WordFrequency (`lib/services/database_service.dart`)
- Fields: `word`, `frequency`

### ClipboardHistoryEntry (`lib/services/database_service.dart`)
- Fields: `id`, `text`, `isPinned`, `timestamp`

### TrainingImportEntry (`lib/services/database_service.dart`)
- Fields: `id`, `fileName`, `cleanedText`, `wordsImported`, `bigramsLearned`, `importedAt`

### FileImportResult (`lib/services/file_import_service.dart`)
- Fields: `wordsImported`, `bigramsLearned`, `fileName`, `success`, `error`

### FileImportProgress (`lib/services/file_import_service.dart`)
- Fields: `current`, `total`, `phase`, `detail`

---

## 12) Backend API Models

Pydantic models from `backend/api_server.py`:

| Model | Fields | Purpose |
|-------|--------|---------|
| PredictRequest | text, num_suggestions, temperature | Prediction input |
| Suggestion | word, confidence | Single prediction |
| PredictResponse | suggestions[], seed_text | Prediction output |
| GenerateRequest | text, num_chars, temperature | Generation input |
| GenerateResponse | generated_text, seed_text | Generation output |
| HealthResponse | status, model_loaded, vocab_size | Health check |

---

## 13) File Inventory & Line Counts

### Flutter Dart Files

| File | Lines | Purpose |
|------|-------|---------|
| `main.dart` | 237 | App entry + HomeScreen + bottom nav |
| `ime_main.dart` | 173 | IME entry point for Android service |
| `db_stub_init.dart` | 5 | Platform stub |
| `db_web_init.dart` | 6 | Web SQLite init |
| `prediction_suggestion.dart` | 24 | Data model |
| `gujarati_layout.dart` | 243 | Character layout data |
| `keyboard_metrics.dart` | 53 | Sizing constants |
| `virtual_keyboard.dart` | 139 | Key matrix widget |
| `keyboard_provider.dart` | 991 | Central state management |
| `text_editor_screen.dart` | 325 | Editor + overlay + import |
| `history_screen.dart` | 1077 | History / words / training tabs |
| `keyboard_setup_screen.dart` | 309 | Android IME setup guide |
| `database_service.dart` | 588 | SQLite CRUD + schema |
| `sync_service.dart` | 174 | Prediction orchestrator |
| `prediction_cache.dart` | 86 | LRU + TTL cache |
| `offline_prediction_engine.dart` | 280 | N-gram / bigram engine |
| `offline_prediction_service.dart` | 202 | TFLite BiLSTM inference |
| `file_import_service.dart` | 496 | Training text import |
| `training_file_picker_service.dart` | 34 | FilePicker wrapper |
| `file_reader_native.dart` | 30 | dart:io file reading |
| `file_reader_web.dart` | 11 | Web stubs |
| `gujarati_keyboard.dart` | 753 | Keyboard UI assembly |
| `suggestion_bar.dart` | 156 | Prediction chips |
| `keyboard_overlay_controller.dart` | 205 | OverlayEntry management |
| `keyboard_settings_dialog.dart` | 363 | Settings bottom sheet |
| `clipboard_panel.dart` | 350 | Clipboard history panel |
| `emoji_gif_panel.dart` | 2837 | Emoji data + picker |
| `trackpad_spacebar.dart` | 104 | Space + cursor trackpad |
| `arrow_keys.dart` | 96 | Cursor arrow keys |

### Android Native (Kotlin)

| File | Lines | Purpose |
|------|-------|---------|
| `GujaratiIMEService.kt` | 634 | IME host + Flutter engine + insets |
| `MainActivity.kt` | 73 | Setup method channel |

### Python Backend

| File | Lines | Purpose |
|------|-------|---------|
| `model.py` | 169 | BiLSTM training + inference |
| `dataset.py` | 210 | Corpus + tokenizer + sequences |
| `api_server.py` | 231 | FastAPI REST server |
| `convert_to_tflite.py` | 51 | Keras → TFLite conversion |
| `test_api.py` | 44 | API tests |

### ML Assets

| Asset | Size | Details |
|-------|------|---------|
| `gujarati_bilstm.tflite` | 717.5 KB | Quantized BiLSTM model |
| `tokenizer.json` | ~2 KB | 58-char vocabulary mapping |

---

## 14) Libraries & Packages

### Flutter/Dart (pubspec.yaml)

| Package | Version | Usage |
|---------|---------|-------|
| `flutter` | SDK | Core UI framework |
| `provider` | ^6.1.0 | State management via ChangeNotifier |
| `http` | ^1.2.0 | Network calls for prediction APIs |
| `sqflite` | ^2.3.0 | SQLite on mobile |
| `sqflite_common_ffi` | ^2.3.0 | SQLite on desktop |
| `sqflite_common_ffi_web` | ^0.4.0 | SQLite on web |
| `path` | ^1.9.0 | DB path composition |
| `path_provider` | ^2.1.0 | Platform file paths |
| `tflite_flutter` | ^0.12.1 | On-device BiLSTM inference |
| `cached_network_image` | ^3.4.1 | Image caching |
| `file_picker` | ^10.3.2 | Training file selection |
| `cupertino_icons` | ^1.0.8 | iOS-style icons |
| `flutter_lints` | ^6.0.0 | Lint rules (dev) |

### Python Backend (requirements.txt)

| Package | Version | Usage |
|---------|---------|-------|
| `tensorflow` | ≥2.12.0 | BiLSTM training & serving |
| `fastapi` | ≥0.100.0 | REST API framework |
| `uvicorn[standard]` | ≥0.23.0 | ASGI server |
| `numpy` | ≥1.24.0 | Array/probability processing |
| `pydantic` | ≥2.0.0 | Request/response schemas |
| `requests` | ≥2.31.0 | Testing HTTP requests |

---

## 15) Routes & Channels

### Flutter Navigation

Widget-driven navigation (no named route map):
- **HomeScreen** — `IndexedStack` with bottom nav: TextEditorScreen, HistoryScreen
- **KeyboardSetupScreen** — pushed via `MaterialPageRoute` from HomeScreen menu

### Android Method Channels

#### Setup Channel (`MainActivity.kt`)
- **Channel:** `com.gujarati.keyboard/setup`
- `isKeyboardEnabled()` — Check if in enabled input methods
- `isKeyboardActive()` — Check if currently selected
- `openInputMethodSettings()` — Open Android keyboard settings
- `openInputMethodPicker()` — Show keyboard switcher dialog

#### IME Channel (`GujaratiIMEService.kt` ↔ `KeyboardProvider`)
- **Channel:** `com.gujarati.keyboard/ime`
- `insertText` — Commit text to host app (or send Enter key)
- `deleteBackward` / `deleteForward` — Delete surrounding text
- `moveCursorLeft` / `moveCursorRight` / `moveCursorUp` / `moveCursorDown` — DPAD events
- `getClipboard` — Read system clipboard
- `setClipboardText` — Write to clipboard
- `selectAll` / `copySelected` / `cutSelected` — Selection actions
- `insertRichContent` — Download & insert media (GIF/PNG)
- `setRequestedHeight` — Adjust keyboard panel height
- `hideKeyboard` — Dismiss IME
- `updateContext` — Sync text context from host app
- `clipboardChanged` — Notify clipboard updates
- `setImePanelHeightDp` — Native → Dart height sync

### Backend API Routes

| Method | Path | Purpose |
|--------|------|---------|
| GET | `/` | Root info |
| GET | `/health` | Model status + vocab size |
| POST | `/predict` | Next-word suggestions |
| POST | `/generate` | Character-level text generation |

---

## 16) Training Data Import Flow

```
User picks .txt file (FilePicker)
  ↓
FileImportService.importFromFile()
  ↓ Read bytes → decode UTF-8 → validate (.txt, ≤50MB)
  ↓
sanitizeGujaratiText()
  ↓ Keep only Gujarati Unicode + basic punctuation
  ↓ Normalize whitespace
  ↓
_prepareChunks()
  ↓ Split at 5MB boundaries (smart sentence breaks)
  ↓ Name: "fileName (ભાગ 1/3).txt"
  ↓
For each chunk:
  ↓ SyncService.importTrainingTextForLearning()
  │   ↓ Record words with _tdw_ prefix in word_frequency
  │   ↓ Record bigrams with _tdbg_ prefix
  ↓ DatabaseService.saveTrainingImport()
  │   ↓ Store metadata + full text in training_imports table
  ↓ Progress callback to UI
  ↓
Predictions improve from imported data
```

**Rebuilding:** `clearImportedLearningData()` + re-learn from all saved training_imports entries.

---

## 17) Performance Audit & Known Bottlenecks

### Critical — Prediction Pipeline

| Issue | Location | Impact |
|-------|----------|--------|
| UI thread blocking | All DB queries + TFLite inference on main isolate | Jank during typing |
| Redundant notifyListeners() | `keyboard_provider.dart` — 3–5× per keystroke | Excessive rebuilds |
| No Isolate for inference | `offline_prediction_service.dart` | Blocks UI during model calls |

### High — Widget Rebuilds

| Issue | Location | Impact |
|-------|----------|--------|
| Consumer wraps entire keyboard | `gujarati_keyboard.dart` | Any state change rebuilds all ~60 keys |
| parseKeyMatrix() per build | `virtual_keyboard.dart` | Re-parses string arrays every cycle |
| SuggestionBar uses Consumer | `suggestion_bar.dart` | Full rebuild instead of Selector |

### High — APK Size (73.68 MB)

| Cause | Size Impact |
|-------|-------------|
| `tflite_flutter` native .so (all ABIs) | ~60 MB |
| `cached_network_image` dependency tree | Several MB |
| `emoji_gif_panel.dart` (2837 lines embedded) | Code size |
| No split-per-ABI build | All architectures bundled |

### Medium — Memory

| Issue | Impact |
|-------|--------|
| Emoji data (2837 lines const) | Loaded at startup |
| Prediction cache (max 200, no LRU eviction) | Unbounded growth — **fixed with PredictionCache** |
| TFLite model not lazy-loaded | Memory held even when unused |

### Medium — Architecture

| Issue | Location |
|-------|----------|
| God class (991 lines) | `keyboard_provider.dart` — text, predictions, clipboard, import, settings |
| No Repository pattern | Direct DB access from services |

### Optimization Roadmap

**Phase A:** Move predictions to background Isolate, batch notifyListeners(), use Selector

**Phase B:** Singleton TFLite interpreter, XNNPACK delegate, model warmup

**Phase C:** Split-per-ABI builds, R8 shrinking, lazy-load emoji data

**Phase D:** Split KeyboardProvider, Repository pattern, extract PredictionService

---

## 18) Getting Started

### 1. Train the Model (Backend)

```bash
cd backend
pip install -r requirements.txt
python model.py
```

This will:
- Clean the Gujarati text corpus
- Build character-level vocabulary (58 chars)
- Train the BiLSTM model (5 epochs with early stopping)
- Save model to `saved_model/gujarati_bilstm.keras`
- Save tokenizer to `saved_model/tokenizer.json`

### 2. Convert to TFLite (Optional)

```bash
cd backend
python convert_to_tflite.py
```

Copy output to `assets/model/gujarati_bilstm.tflite`.

### 3. Start the API Server (Optional)

```bash
cd backend
python api_server.py
```

Server runs at `http://localhost:8000` with Swagger docs at `/docs`.

### 4. Run the Flutter App

```bash
flutter pub get
flutter run
```

### 5. Enable System-Wide Keyboard (Android)

See [Section 9: Android IME Setup](#9-android-ime-setup--usage) for the 2-minute setup guide.

### 6. Update API URL (if using server)

In `lib/services/api_service.dart`, update `_baseUrl`:
- **Android Emulator:** `http://10.0.2.2:8000`
- **Physical Device:** `http://<your-ip>:8000`
- **Deployed:** `https://your-app.onrender.com`

---

## 19) Deployment

### Render

1. Push `backend/` to a Git repository
2. Create new Web Service on [Render](https://render.com)
3. Build command: `pip install -r requirements.txt && python model.py`
4. Start command: `uvicorn api_server:app --host 0.0.0.0 --port $PORT`

### Railway

1. Push `backend/` to GitHub
2. Deploy on [Railway](https://railway.app) with auto-detection
3. Set `PORT` environment variable

---

## 20) API Endpoints

### POST /predict
```json
// Request
{
  "text": "ગુજરાતની રાજધાની ",
  "num_suggestions": 3,
  "temperature": 0.6
}

// Response
{
  "suggestions": [
    {"word": "ગાંધીનગર", "confidence": 0.82},
    {"word": "છે", "confidence": 0.65},
    {"word": "અમદાવાદ", "confidence": 0.58}
  ],
  "seed_text": "ગુજરાતની રાજધાની "
}
```

### POST /generate
```json
// Request
{
  "text": "ગુજરાત ",
  "num_chars": 50,
  "temperature": 0.7
}

// Response
{
  "generated_text": "ગુજરાત ભારતનું પશ્ચિમ રાજ્ય છે...",
  "seed_text": "ગુજરાત "
}
```

### GET /health
```json
{
  "status": "ok",
  "model_loaded": true,
  "vocab_size": 58
}
```

---

## Tech Stack Summary

| Component | Technology |
|-----------|-----------|
| ML Model | TensorFlow/Keras BiLSTM (char-level) |
| On-Device Inference | TFLite via `tflite_flutter` |
| Tokenizer | Custom character-level (58 chars, Unicode) |
| API Server | FastAPI + Uvicorn |
| Mobile App | Flutter (Dart) |
| State Management | Provider (ChangeNotifier) |
| HTTP Client | Flutter `http` package |
| Local Database | SQLite (`sqflite`) |
| Prediction Cache | LRU + TTL in-memory |
| IME Framework | Android `InputMethodService` + MethodChannel |
| Deployment | Render / Railway (free tier) |
