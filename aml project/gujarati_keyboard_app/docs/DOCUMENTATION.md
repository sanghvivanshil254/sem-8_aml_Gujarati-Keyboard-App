# Technical Documentation — ગુજરાતી કીબોર્ડ (Gujarati Keyboard App)

Detailed, screenshotted documentation covering architecture, database schema, IME bridge contract, prediction pipeline, streaming imports, and recent fixes.

> Back to overview: [`README.md`](../README.md)

---

## 1. Visual Walkthrough

| Empty Editor | Gujarati Keyboard (Number Row) | Arrow Keys Enabled |
|---|---|---|
| ![Empty Editor](../screenshots/01_editor_empty.png) | ![Gujarati Keyboard](../screenshots/02_editor_keyboard.png) | ![Arrow Keys](../screenshots/03_keyboard_arrow_keys.png) |

| Emoji & GIF Panel | Clipboard Manager | Keyboard Settings |
|---|---|---|
| ![Emoji Panel](../screenshots/04_emoji_panel.png) | ![Clipboard Panel](../screenshots/05_clipboard_panel.png) | ![Settings Sheet](../screenshots/06_settings_sheet.png) |

| History (Toggle OFF) | History (Toggle ON) | Words Tab (Toggle ON) |
|---|---|---|
| ![History OFF](../screenshots/07_history_tab.png) | ![History ON](../screenshots/07b_history_training_on.png) | ![Words Tab](../screenshots/10_words_tab.png) |

| Training Data (7 Chunks, 1.97M Words) | Symbols Page 1/3 (Chrome) | System-Wide IME (Chrome) |
|---|---|---|
| ![Training Data](../screenshots/11_training_data_tab.png) | ![Symbols Page 1](../screenshots/09_symbols_page1.png) | ![IME Chrome](../screenshots/08_ime_chrome.png) |

---

## 2. Prediction Pipeline

```mermaid
flowchart TD
  A["Input Text"] --> B{"Empty?"}
  B -- Yes --> C["Common Gujarati Words"]
  B -- No --> D{"LRU Cache Hit?"}
  D -- Yes --> E["Return Cached Suggestions"]
  D -- No --> F["OfflinePredictionEngine (N-gram + Learned Bigrams)"]
  D -- No --> G{"ML Ready & Partial Word?"}
  G -- Yes --> H["OfflinePredictionService (flutter_litert BiLSTM)"]
  G -- No --> I["Lazy Init BiLSTM in Background"]
  F --> J["Merge & Deduplicate (max 3-6)"]
  H --> J
  J --> K["Store in PredictionCache (TTL 300s)"]
```

- **N-gram Engine (`lib/services/offline_prediction_engine.dart`)**: Queries user-learned bigrams (`_bg_<w1>_<w2>`), imported training bigrams (`_tdbg_<w1>_<w2>`), built-in bigram corpus, and common words. Uses exact `.substring(prefix.length)` stripping to avoid prefix collision bugs.
- **On-Device BiLSTM (`lib/services/offline_prediction_service.dart`)**: Powered by `flutter_litert` (`assets/model/gujarati_bilstm.tflite`, 717.5 KB, 40-char input window, 58-char vocab). Uses single-pass argmax scanning when `topK == 1` and enables XNNPACK only on ARM/ARM64 ABIs.
- **Cache Invalidation (`lib/services/sync_service.dart`)**: `PredictionCache.clear()` is called whenever new text or training imports are learned, deleted, or rebuilt.

---

## 3. SQLite Schema (`gujarati_keyboard.db`, v4)

Configured with `PRAGMA journal_mode=WAL` and `PRAGMA busy_timeout=3000` so the main app and IME `FlutterEngine` can write concurrently without `SQLITE_BUSY`.

| Table | Key Columns | Notes |
|---|---|---|
| `typing_history` | `id`, `text`, `prediction`, `timestamp` | Written on suggestion acceptance (both in-app and IME) |
| `word_frequency` | `id`, `word` (`UNIQUE`), `frequency`, `last_used` | Atomic `ON CONFLICT` upsert; internal `_bg_`, `_tdw_`, `_tdbg_` keys excluded from `getTopWords()` and `getWordsWithPrefix()` by default |
| `preferences` | `key` (`PK`), `value` | Persists `num_suggestions`, `show_suggestion_bar`, `show_number_row`, `show_arrow_keys`, `show_action_toolbar`, `include_training_in_history` |
| `clipboard_history` | `id`, `text`, `is_pinned`, `timestamp` | Atomic dedupe transaction; prunes unpinned rows past 100 |
| `training_imports` | `id`, `file_name`, `cleaned_text`, `words_imported`, `bigrams_learned`, `imported_at` | Rebuilds stream per ID via `getTrainingImportIds()` to keep memory bounded |

---

## 4. Android IME Bridge Contract

### Channel: `com.gujarati.keyboard/ime`

| Direction | Method | Arguments / Behavior |
|---|---|---|
| Dart → Kotlin | `setImeMetrics` | Syncs `portraitDefaultDp`, `landscapeDefaultDp`, `portraitMinDp`, `landscapeMinDp`, `portraitMaxRatio`, `landscapeMaxRatio` from `KeyboardMetrics` |
| Dart → Kotlin | `setRequestedHeight` | `{heightDp}` — clamped natively and echoed back via `setImePanelHeightDp` |
| Dart → Kotlin | `insertText` | `{text}` — sends `KEYCODE_ENTER` for `\n`, otherwise `commitText` |
| Dart → Kotlin | `deleteBackward` | `{count, inCodePoints}` — uses `deleteSurroundingTextInCodePoints` when `inCodePoints == true` |
| Dart → Kotlin | `insertRichContent` | Validates `https://` URL + host, enforces 10 MB limit, prunes `ime_shared` cache to 10 newest files |
| Dart → Kotlin | `moveCursorLeft/Right/Up/Down`, `moveCursorByDelta` | Shared `sendKey(keyCode)` helper |
| Kotlin → Dart | `updateContext` | Fired from `onStartInputView` and `onUpdateSelection` when text before cursor changes |
| Kotlin → Dart | `clipboardChanged` | Fired on primary clip changes |
| Kotlin → Dart | `setImePanelHeightDp` | Syncs clamped native panel height back to Dart |

### White Bottom Strip Fix (`lib/ime_main.dart`)
- **Root cause:** `IMEKeyboardView` wrapped `GujaratiKeyboard` in `Padding(padding: EdgeInsets.only(bottom: bottomGap))` with a hardcoded `14.0dp` portrait gap inside a transparent `Material`, exposing the underlying app (Chrome) as a white strip above the Android navigation bar.
- **Fix:** Wrapped the panel in `ColoredBox(color: const Color(0xFF1B1B1D))` matching `_kBgColor`, and dropped the redundant `14.0dp` gap when `insetBottom == 0`. Verified visually in [`08_ime_chrome.png`](../screenshots/08_ime_chrome.png).

---

## 5. Streaming Training Data Import

- **Native (`file_reader_native.dart`)**: `openTextLineStream()` streams lines via `File.openRead().transform(const Utf8Decoder(allowMalformed: true)).transform(const LineSplitter())`, flushing chunks every 5 MB.
- **Chunk Tracking Fix**: `_importFromLineStream()` accumulates all chunk names in `chunkFileNames` (fixes `RangeError: Only valid value is 0: 1` when chunk 2+ flushes), formats names as `<stem> (ભાગ N)<ext>`, and `KeyboardProvider._syncImportChunks()` guards array access. `HistoryScreen` groups them under one card displaying `ભાગ 1/7`, `ભાગ 2/7`, etc.
- **Verified 32 MB Import**: `gujarati_30mb_plus_text.txt` (33,554,589 bytes) imported cleanly across **7 chunks** (**1,966,899 words**, **1,966,892 bigrams**).
- **Large Text Offload**: Text > 50 KB is sanitized and tokenized in a background isolate via `compute()`.
- **Shared UI (`lib/widgets/import_progress_card.dart`)**: `ImportProgressCard` and `pickAndImportTxtFile()` are reused by both `TextEditorScreen` and `HistoryScreen`.
- **Training Visibility Toggle**: Persistent `ટ્રેનિંગ ડેટા બતાવો` (`include_training_in_history`) `SwitchListTile` in `HistoryScreen` shows/hides imported entries in **ઇતિહાસ** and merges `_tdw_` word frequencies into **શબ્દો** without modifying SQLite data.

---

## 6. Verification Status

| Check | Result |
|---|---|
| `flutter analyze` | `No issues found!` |
| `flutter test` | `18` passed (`api_and_models_test.dart`, `offline_prediction_engine_test.dart`, `widget_test.dart`) |
| `python -m py_compile` | Passed for all 5 backend `.py` scripts |
| 32 MB Streaming Import | Verified on `emulator-5554`: 7 chunks, `1,966,899` words, `1,966,892` bigrams |
| Debug APK (`android-x64`) | Built, installed, and verified on `emulator-5554` (zero white strip over Chrome) |
