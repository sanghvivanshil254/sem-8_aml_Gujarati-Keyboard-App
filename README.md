# ગુજરાતી કીબોર્ડ — Gujarati Keyboard App

Offline-first Gujarati typing system built with **Flutter**, **LiteRT / TFLite (`flutter_litert`)**, **SQLite (`WAL`)**, and an **Android `InputMethodService`**, styled with a dark-first keyboard theme (`#000000` / `#1B1B1D` / `#2C2C2E` & accent blue `#0A84FF`). Works both as an in-app testing editor and as a **system-wide Android IME keyboard**.

---

## Table of Contents
1. [Complete Setup & Installation Instructions](#complete-setup--installation-instructions)
2. [Visual App Navigation Guide (Screenshots)](#visual-app-navigation-guide-screenshots)
3. [Feature Map](#feature-map)
4. [Architecture](#architecture)
5. [Running Tests](#running-tests)
6. [Documentation](#documentation)
7. [Project Structure](#project-structure)
8. [Known Limitations](#known-limitations)

---

## Complete Setup & Installation Instructions

### Prerequisites
- **Flutter SDK 3.44+** (`flutter doctor` with Android SDK & emulator or physical device)
- **JDK 17** *(if Android Studio bundles Java 25, Gradle 8.14 rejects it — point Flutter to JDK 17 once)*
- **Python 3.12+** *(only needed if you plan to retrain the BiLSTM model)*

### 1. Configure JDK 17 (if needed)

```powershell
flutter config --jdk-dir="C:\Program Files\Microsoft\jdk-17.0.21.102-hotspot"
```

### 2. Run the Flutter App (Debug)

```powershell
cd "aml project\gujarati_keyboard_app"
flutter pub get
flutter run --dart-define=TENOR_API_KEY=<your_tenor_key>
```

> **Note:** `--dart-define=TENOR_API_KEY=...` is only required for GIF search. Typing, predictions, emojis, clipboard, and training imports all work **100% offline** without any key.

Build a **Debug APK** for an `x86_64` Android emulator:

```powershell
flutter build apk --debug --target-platform android-x64
```

Build a **Release APK** (`arm64-v8a` / `armeabi-v7a` splits + universal fallback):

```powershell
flutter build apk --release
```

### 3. Enable System-Wide Keyboard (Android)
1. Launch the app → tap the orange setup banner (`કીબોર્ડ સેટઅપ પૂર્ણ કરો`).
2. **Enable:** Android Settings → Languages & input → Manage keyboards → turn on **ગુજરાતી કીબોર્ડ**.
3. **Select:** Keyboard picker → choose **ગુજરાતી કીબોર્ડ**.
4. Open any app (Chrome, WhatsApp, Gmail, etc.) and type!

### 4. (Optional) Retrain the BiLSTM Model

```powershell
cd backend
py -3.12 -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
python model.py                 # Trains BiLSTM -> saved_model/
python convert_to_tflite.py     # Converts to .tflite
```

---

## Visual App Navigation Guide (Screenshots)

### In-App Editor & Keyboard Layouts

#### 1. Editor & Gujarati Keyboard
Clean dark editor with live Gujarati overlay keyboard, optional number row (`1`–`0`), dynamic consonant+matra row, suggestion strip, and persistent emoji/clipboard/settings toolbar.

| Main Editor | Gujarati Keyboard (Number Row + Toolbar) |
|---|---|
| ![Main Editor](./aml%20project/gujarati_keyboard_app/screenshots/01_editor_empty.png) | ![Gujarati Keyboard](./aml%20project/gujarati_keyboard_app/screenshots/02_editor_keyboard.png) |

| Keyboard with 4-Way Arrow Keys | Symbols Page 1/3 (Live Suggestions) |
|---|---|
| ![Keyboard Arrow Keys](./aml%20project/gujarati_keyboard_app/screenshots/03_keyboard_arrow_keys.png) | ![Symbols Page 1](./aml%20project/gujarati_keyboard_app/screenshots/09_symbols_page1.png) |

#### 2. Panels & Settings
Built-in emoji picker (with search chips), pinnable SwiftKey-style clipboard history, and live keyboard settings bottom sheet.

| Emoji & GIF Panel | Clipboard Manager |
|---|---|
| ![Emoji Panel](./aml%20project/gujarati_keyboard_app/screenshots/04_emoji_panel.png) | ![Clipboard Panel](./aml%20project/gujarati_keyboard_app/screenshots/05_clipboard_panel.png) |

| Keyboard Settings Sheet | History Tab (Toggle OFF) |
|---|---|
| ![Settings Sheet](./aml%20project/gujarati_keyboard_app/screenshots/06_settings_sheet.png) | ![History Tab OFF](./aml%20project/gujarati_keyboard_app/screenshots/07_history_tab.png) |

#### 3. History, Words & Streaming 32 MB Training Data
Use the persistent **`ટ્રેનિંગ ડેટા બતાવો`** toggle (`include_training_in_history`) to include or hide imported training data in both **ઇતિહાસ** and **શબ્દો** without deleting anything from SQLite. Below shows a real **32 MB** file (`gujarati_30mb_plus_text.txt`) streamed into **7 chunks** (**1,966,899 words**, **1,966,892 bigrams**).

| History Tab (Toggle ON — Training Chips) | Words Tab (Toggle ON — Merged Frequencies) |
|---|---|
| ![History Tab ON](./aml%20project/gujarati_keyboard_app/screenshots/07b_history_training_on.png) | ![Words Tab](./aml%20project/gujarati_keyboard_app/screenshots/10_words_tab.png) |

| Training Data Tab (7 Streamed Chunks) |
|---|
| ![Training Data Tab](./aml%20project/gujarati_keyboard_app/screenshots/11_training_data_tab.png) |

### System-Wide Android IME

#### 4. Typing in External Apps (Chrome)
Dedicated `FlutterEngine` running `imeMain()` inside `GujaratiIMEService`. Renders flush against the Android navigation bar with **no transparent gap or white strip**.

| System-Wide IME over Chrome |
|---|
| ![System-Wide IME over Chrome](./aml%20project/gujarati_keyboard_app/screenshots/08_ime_chrome.png) |

---

## Feature Map

1. **Custom Gujarati Keyboard:** Full Unicode `U+0A80`–`U+0AFF` vowels, consonants, dynamic consonant+matra row, conjuncts, Gujarati/English digits, and 3 symbol pages.
2. **On-Device AI Predictions:** `SyncService` combines fast N-gram/learned-bigram lookup with lazy-initialized **BiLSTM (`flutter_litert`)** completions for partial words, backed by a 256-entry LRU `PredictionCache`.
3. **System-Wide Android IME:** Runs in any Android app with `onUpdateSelection` context sync, code-point-aware deletion (`deleteSurroundingTextInCodePoints`), and runtime-synced height bounds from `KeyboardMetrics`.
4. **Streaming Training Data Import:** Streams `.txt` files up to 50 MB line-by-line in 5 MB chunks via `openTextLineStream()`, offloads >50 KB sanitization/tokenization with `compute()`, groups streamed chunks (`<stem> (ભાગ N)<ext>`) as `ભાગ 1/7`, and rebuilds learning keys one record at a time.
5. **WAL-Enabled SQLite Persistence:** `DatabaseService` enables `PRAGMA journal_mode=WAL` + `busy_timeout=3000`, isolates internal `_bg_`/`_tdw_`/`_tdbg_` keys from user queries, and caps unpinned clipboard history at 100 entries. A persistent **`ટ્રેનિંગ ડેટા બતાવો`** switch in `HistoryScreen` toggles imported training data in/out of **ઇતિહાસ** and **શબ્દો**.
6. **Trackpad Spacebar & Arrow Keys:** Long-press & drag spacebar for cursor scrubbing plus optional 4-direction arrow row.
7. **Emoji, GIF & Clipboard Panels:** Built-in emoji categories/search, Tenor GIF search (via `--dart-define`), and pinnable clipboard manager.

---

## Architecture

```mermaid
flowchart LR
  subgraph Android ["Android Host (Kotlin)"]
    IME["GujaratiIMEService.kt"]
    Setup["MainActivity.kt"]
  end

  subgraph Flutter ["Flutter App & IME (lib/)"]
    UI["Screens & GujaratiKeyboard"] --> Prov["KeyboardProvider"]
    Prov --> Sync["SyncService + PredictionCache"]
    Sync --> NGram["OfflinePredictionEngine"]
    Sync --> ML["OfflinePredictionService (flutter_litert)"]
    Prov --> Imp["FileImportService (streaming)"]
    NGram --> DB[("DatabaseService (SQLite WAL)")]
    Imp --> DB
    Prov --> DB
  end

  IME <-- "MethodChannel: com.gujarati.keyboard/ime" --> Prov
  Setup <-- "MethodChannel: com.gujarati.keyboard/setup" --> UI
```

---

## Running Tests

### Flutter (`flutter analyze` & `flutter test`)

```powershell
cd "aml project\gujarati_keyboard_app"
flutter analyze
flutter test
```
*(Current status: **0 analyzer issues**, **18 passed**)*

### Python Backend Syntax Check

```powershell
cd backend
python -m py_compile api_server.py model.py convert_to_tflite.py dataset.py test_api.py
```

---

## Documentation

- **Detailed Technical Documentation (with screenshots):** [`docs/DOCUMENTATION.md`](./aml%20project/gujarati_keyboard_app/docs/DOCUMENTATION.md)
- **Original Full Architecture Notes:** [`PROJECT_FULL_DOCUMENTATION.md`](./aml%20project/gujarati_keyboard_app/PROJECT_FULL_DOCUMENTATION.md)
- **RNN/BiLSTM Deep Dive:** [`RNN_BILSTM_DEEP_EXPLANATION.txt`](./aml%20project/gujarati_keyboard_app/RNN_BILSTM_DEEP_EXPLANATION.txt)

---

## Project Structure

```text
gujarati_keyboard_app/
├─ android/app/src/main/kotlin/.../
│  ├─ GujaratiIMEService.kt        # System-wide IME, rich-content validation & cache pruning
│  └─ MainActivity.kt              # Setup status & settings MethodChannel
├─ assets/model/
│  ├─ gujarati_bilstm.tflite       # On-device BiLSTM model (717.5 KB)
│  └─ tokenizer.json               # Character vocabulary (58 chars)
├─ backend/
│  ├─ model.py / dataset.py        # BiLSTM training & corpus
│  ├─ convert_to_tflite.py         # TFLite converter
│  ├─ api_server.py                # Optional FastAPI server
│  └─ requirements.txt             # Updated Python floors
├─ docs/
│  └─ DOCUMENTATION.md             # Screenshotted technical documentation
├─ lib/
│  ├─ main.dart / ime_main.dart    # App + IME entry points
│  ├─ keyboard/                    # Layout, metrics, virtual keyboard
│  ├─ models/                      # PredictionSuggestion
│  ├─ providers/                   # KeyboardProvider (state + IME bridge)
│  ├─ screens/                     # TextEditor, History, KeyboardSetup
│  ├─ services/                    # DB, Sync, N-gram, LiteRT, streaming import
│  └─ widgets/                     # Keyboard UI, panels, shared ImportProgressCard
├─ screenshots/                    # Emulator captures (editor, panels, settings, IME)
├─ test/                           # 3 unit/widget test files (18 passing tests)
├─ pubspec.yaml                    # Upgraded deps (flutter_litert, file_picker 13, etc.)
└─ README.md
```

---

## Known Limitations

- **GIF search requires a build-time key:** The hardcoded Tenor API key was removed for security; pass `--dart-define=TENOR_API_KEY=<key>` to enable GIF search.
- **Built-in Kotlin migration warning:** `file_picker` 13 is clean, but `android/app/build.gradle.kts` still emits Flutter's Built-in Kotlin warning until `:app` is migrated.
- **Web target note:** `OfflinePredictionService` checks `Abi.current()` via `dart:ffi` to enable XNNPACK only on ARM/ARM64; targeting web would require a conditional import wrapper.
- **NDK pin for `flutter_litert`:** `android/build.gradle.kts` aligns `flutter_litert` to NDK `28.2.13676358` to match `:app` and avoid downloading a duplicate NDK 27.
