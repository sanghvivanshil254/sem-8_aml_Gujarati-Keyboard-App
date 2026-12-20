"""
FastAPI Server for Gujarati Text Prediction
============================================
Exposes the trained BiLSTM model through REST API endpoints
with automatic Swagger documentation at /docs.
"""

import os
import numpy as np
from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field
from typing import List, Optional
from contextlib import asynccontextmanager

# TensorFlow is optional – server works with fallback suggestions without it
try:
    import tensorflow as tf
    HAS_TF = True
except ImportError:
    tf = None
    HAS_TF = False
    print("TensorFlow not installed – running in fallback-only mode.")

from dataset import GujaratiTokenizer

# ─── Paths ────────────────────────────────────────────────────────
BASE_DIR = os.path.dirname(os.path.abspath(__file__))
MODEL_DIR = os.path.join(BASE_DIR, "saved_model")
MODEL_PATH = os.path.join(MODEL_DIR, "gujarati_bilstm.keras")
TOKENIZER_PATH = os.path.join(MODEL_DIR, "tokenizer.json")
SEQ_LENGTH = 40

# ─── Global state ─────────────────────────────────────────────────
model = None
tokenizer = None


# ─── Lifespan ─────────────────────────────────────────────────────
@asynccontextmanager
async def lifespan(app: FastAPI):
    """Load model and tokenizer on startup."""
    global model, tokenizer

    if HAS_TF and os.path.exists(MODEL_PATH) and os.path.exists(TOKENIZER_PATH):
        print("Loading trained model...")
        model = tf.keras.models.load_model(MODEL_PATH)
        tokenizer = GujaratiTokenizer()
        tokenizer.load(TOKENIZER_PATH)
        print("Model and tokenizer loaded successfully!")
    else:
        print("WARNING: Model files not found. Run `python model.py` first to train.")
        print(f"  Expected model at: {MODEL_PATH}")
        print(f"  Expected tokenizer at: {TOKENIZER_PATH}")
        # Load a fallback tokenizer for basic functionality
        from dataset import GUJARATI_CORPUS, clean_gujarati_text
        cleaned = clean_gujarati_text(GUJARATI_CORPUS)
        tokenizer = GujaratiTokenizer()
        tokenizer.fit(cleaned)

    yield  # App runs
    print("Shutting down...")


# ─── App ──────────────────────────────────────────────────────────
app = FastAPI(
    title="Gujarati Text Prediction API",
    description="BiLSTM-based Gujarati next-word prediction API for the Gujarati Keyboard App",
    version="1.0.0",
    lifespan=lifespan,
)

# CORS – allow Flutter app to connect without unsafe credentials+wildcard combination
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)


# ─── Request / Response Models ────────────────────────────────────
class PredictRequest(BaseModel):
    text: str = Field(..., description="Current input text (seed for prediction)")
    num_suggestions: int = Field(3, ge=1, le=10, description="Number of suggestions")
    temperature: float = Field(0.6, ge=0.1, le=2.0, description="Sampling temperature")

class Suggestion(BaseModel):
    word: str
    confidence: float = Field(0.0, ge=0.0, le=1.0)

class PredictResponse(BaseModel):
    suggestions: List[Suggestion]
    seed_text: str

class GenerateRequest(BaseModel):
    text: str = Field(..., description="Seed text for generation")
    num_chars: int = Field(50, ge=1, le=500, description="Characters to generate")
    temperature: float = Field(0.7, ge=0.1, le=2.0)

class GenerateResponse(BaseModel):
    generated_text: str
    seed_text: str

class HealthResponse(BaseModel):
    status: str
    model_loaded: bool
    vocab_size: int


# ─── Helper Functions ─────────────────────────────────────────────
# Common Gujarati words for fallback suggestions
COMMON_GUJARATI_WORDS = [
    "છે", "અને", "ના", "માં", "ની", "નું", "થી", "કે", "પણ", "તે",
    "આ", "એક", "ખૂબ", "ગુજરાત", "ભારત", "મોટું", "સારું", "નવું",
    "ગુજરાતી", "ભાષા", "લોકો", "શહેર", "રાજ્ય", "વિકાસ", "શિક્ષણ",
    "સંસ્કૃતિ", "પ્રસિદ્ધ", "મહત્વનું", "સુંદર", "પરંપરાગત",
    "ઉત્પાદન", "ઉદ્યોગ", "તહેવાર", "ધાર્મિક", "ઐતિહાસિક",
    "રાજધાની", "અમદાવાદ", "ગાંધીનગર", "સુરત", "રાજકોટ",
]

def _predict_with_model(seed_text: str, num_suggestions: int = 3,
                         temperature: float = 0.6) -> List[Suggestion]:
    """Generate word suggestions using the loaded BiLSTM model."""
    suggestions = []
    seen_words = set()
    max_attempts = num_suggestions * 5

    for attempt in range(max_attempts):
        if len(suggestions) >= num_suggestions:
            break

        current = seed_text
        word_chars = []
        total_prob = 0.0
        char_count = 0

        for _ in range(30):  # max chars per word
            encoded = tokenizer.encode(current)
            if len(encoded) < SEQ_LENGTH:
                encoded = [0] * (SEQ_LENGTH - len(encoded)) + encoded
            else:
                encoded = encoded[-SEQ_LENGTH:]

            x = np.array([encoded], dtype=np.int32)
            preds = model.predict(x, verbose=0)[0]

            # Numerically stable temperature sampling
            t = temperature + (attempt * 0.05)
            log_preds = np.log(preds + 1e-8) / t
            log_preds -= np.max(log_preds)
            exp_preds = np.exp(log_preds)
            preds_normalized = exp_preds / np.sum(exp_preds)

            next_idx = np.random.choice(len(preds_normalized), p=preds_normalized)
            char_prob = float(preds_normalized[next_idx])
            next_char = tokenizer.idx_to_char.get(next_idx, "")

            if next_char in (" ", "\n", "") or next_idx == tokenizer.char_to_idx.get(tokenizer.EOS_TOKEN, -1):
                break

            word_chars.append(next_char)
            total_prob += char_prob
            char_count += 1
            current = current + next_char

        word = "".join(word_chars).strip()
        if word and word not in seen_words and len(word) >= 1:
            avg_confidence = total_prob / max(char_count, 1)
            seen_words.add(word)
            suggestions.append(Suggestion(word=word, confidence=round(avg_confidence, 3)))

    return suggestions[:num_suggestions]


def _fallback_suggestions(seed_text: str, num: int = 3) -> List[Suggestion]:
    """Return common Gujarati words when model is not available."""
    import random
    # Try to match based on last partial word
    last_word = seed_text.rstrip().split(" ")[-1] if seed_text.strip() else ""
    matching = [w for w in COMMON_GUJARATI_WORDS if w.startswith(last_word) and w != last_word]

    if len(matching) < num:
        remaining = [w for w in COMMON_GUJARATI_WORDS if w not in matching]
        random.shuffle(remaining)
        matching.extend(remaining[:num - len(matching)])

    return [Suggestion(word=w, confidence=0.5) for w in matching[:num]]


# ─── Endpoints ────────────────────────────────────────────────────
@app.get("/", tags=["General"])
async def root():
    return {"message": "Gujarati Text Prediction API", "docs": "/docs"}


@app.get("/health", response_model=HealthResponse, tags=["General"])
async def health_check():
    return HealthResponse(
        status="ok",
        model_loaded=model is not None,
        vocab_size=tokenizer.vocab_size if tokenizer else 0,
    )


@app.post("/predict", response_model=PredictResponse, tags=["Prediction"])
async def predict_next_words(request: PredictRequest):
    """
    Predict next word suggestions for the given Gujarati text.
    Returns up to `num_suggestions` word predictions with confidence scores.
    """
    if not request.text.strip():
        return PredictResponse(
            suggestions=_fallback_suggestions("", request.num_suggestions),
            seed_text=request.text,
        )

    if model is not None:
        try:
            suggestions = _predict_with_model(
                request.text, request.num_suggestions, request.temperature
            )
        except Exception as e:
            print(f"Model prediction error: {e}")
            suggestions = _fallback_suggestions(request.text, request.num_suggestions)
    else:
        suggestions = _fallback_suggestions(request.text, request.num_suggestions)

    # Ensure we always return the requested number of suggestions
    while len(suggestions) < request.num_suggestions:
        fb = _fallback_suggestions(request.text, request.num_suggestions - len(suggestions))
        existing_words = {s.word for s in suggestions}
        for s in fb:
            if s.word not in existing_words:
                suggestions.append(s)
                existing_words.add(s.word)
            if len(suggestions) >= request.num_suggestions:
                break

    return PredictResponse(
        suggestions=suggestions[:request.num_suggestions],
        seed_text=request.text,
    )


@app.post("/generate", response_model=GenerateResponse, tags=["Generation"])
async def generate_text(request: GenerateRequest):
    """Generate continuation text from a seed using the BiLSTM model."""
    if model is None:
        raise HTTPException(
            status_code=503,
            detail="Model not loaded. Train the model first with `python model.py`."
        )

    result_chars = list(request.text)
    current = request.text

    for _ in range(request.num_chars):
        encoded = tokenizer.encode(current)
        if len(encoded) < SEQ_LENGTH:
            encoded = [0] * (SEQ_LENGTH - len(encoded)) + encoded
        else:
            encoded = encoded[-SEQ_LENGTH:]

        x = np.array([encoded], dtype=np.int32)
        preds = model.predict(x, verbose=0)[0]

        log_preds = np.log(preds + 1e-8) / request.temperature
        log_preds -= np.max(log_preds)
        exp_preds = np.exp(log_preds)
        preds_norm = exp_preds / np.sum(exp_preds)

        next_idx = np.random.choice(len(preds_norm), p=preds_norm)
        next_char = tokenizer.idx_to_char.get(next_idx, "")
        result_chars.append(next_char)
        current = "".join(result_chars)

    return GenerateResponse(
        generated_text="".join(result_chars),
        seed_text=request.text,
    )


# ─── Run Server ───────────────────────────────────────────────────
if __name__ == "__main__":
    import uvicorn
    uvicorn.run("api_server:app", host="0.0.0.0", port=8000, reload=True)
