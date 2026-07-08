# ગુજરાતી કીબોર્ડ (Gujarati Keyboard App)

A complete Gujarati typing system with a custom Flutter keyboard powered by a **Bidirectional LSTM (BiLSTM)** neural network for next-word prediction. Works as both an in-app editor and a **system-wide Android IME keyboard** (like Gboard).

> **Full documentation:** See [PROJECT_FULL_DOCUMENTATION.md](PROJECT_FULL_DOCUMENTATION.md) for architecture, ML model details, database schema, overlay system, performance audit, and more.

---

## Features

- **Custom Gujarati Keyboard** — vowels, consonants, matras, digits, symbols (Unicode U+0A80–U+0AFF)
- **System-Wide IME** — works in WhatsApp, Chrome, Gmail, any Android app
- **AI Suggestions** — BiLSTM on-device TFLite model + N-gram engine + word frequency learning
- **Fully Offline** — no internet required for predictions
- **Training Data Import** — import .txt files to improve suggestions
- **Trackpad Spacebar** — long-press & drag for cursor movement
- **Arrow Keys** — 4-direction cursor navigation
- **Clipboard Manager** — SwiftKey-style pinnable clipboard history
- **Emoji Panel** — built-in emoji picker (6 categories)
- **SQLite Storage** — typing history, word frequency, preferences, clipboard

---

## Quick Start

### 1. Train the Model
```bash
cd backend
pip install -r requirements.txt
python model.py                    # Trains BiLSTM → saved_model/
python convert_to_tflite.py        # Converts to .tflite → assets/model/
```

### 2. Run the Flutter App
```bash
flutter pub get
flutter run
```

### 3. Enable System-Wide Keyboard (Android)
1. Launch app → tap orange setup banner
2. **Enable:** Android Settings → Languages & input → Manage keyboards → Enable "ગુજરાતી કીબોર્ડ"
3. **Select:** Keyboard picker → Choose "ગુજરાતી કીબોર્ડ"
4. Open any app and type!

### 4. Start API Server (Optional)
```bash
cd backend
python api_server.py               # FastAPI at http://localhost:8000
```

---

## BiLSTM Model

| Parameter | Value |
|-----------|-------|
| Architecture | 2-layer Bidirectional LSTM |
| Input | 40-character sequence (char indices) |
| Output | Next-character probability (58 vocab) |
| Embedding | 64 dim |
| LSTM Units | 128 per direction (256 bidirectional) |
| Model Size | 717.5 KB (.tflite) |
| Training | 5 epochs, Adam (lr=0.001), categorical cross-entropy |

**Model locations:**
- Training code: `backend/model.py` + `backend/dataset.py`
- TFLite conversion: `backend/convert_to_tflite.py`
- On-device model: `assets/model/gujarati_bilstm.tflite`
- On-device tokenizer: `assets/model/tokenizer.json`
- Flutter inference: `lib/services/offline_prediction_service.dart`

---

## Tech Stack

| Component | Technology |
|-----------|-----------|
| ML Model | TensorFlow/Keras BiLSTM → TFLite |
| On-Device Inference | `tflite_flutter` |
| API Server | FastAPI + Uvicorn |
| Mobile App | Flutter (Dart) |
| State Management | Provider |
| Database | SQLite (`sqflite`) |
| IME Framework | Android `InputMethodService` |
| Deployment | Render / Railway |

---

## API Endpoints

| Method | Path | Purpose |
|--------|------|---------|
| GET | `/health` | Model status + vocab size |
| POST | `/predict` | Next-word suggestions (3–10, temperature sampling) |
| POST | `/generate` | Character-level text generation |

---

## Project Structure

```
lib/
├── main.dart / ime_main.dart      # App + IME entry points
├── models/                         # Dart data classes
├── keyboard/                       # Layout, metrics, virtual keyboard
├── providers/                      # KeyboardProvider (state)
├── screens/                        # Editor, history, setup
├── services/                       # Sync, DB, predictions, import
└── widgets/                        # Keyboard UI, suggestions, overlay

backend/
├── model.py / dataset.py          # BiLSTM training + corpus
├── convert_to_tflite.py           # Model conversion
└── api_server.py                  # FastAPI server

assets/model/
├── gujarati_bilstm.tflite         # On-device model (717.5 KB)
└── tokenizer.json                 # Character vocabulary (58 chars)

android/.../
├── GujaratiIMEService.kt          # System-wide IME service
└── MainActivity.kt                # Setup method channel
```
