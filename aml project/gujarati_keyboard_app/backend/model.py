"""
BiLSTM Model for Gujarati Text Generation
==========================================
Character-level Bidirectional LSTM model built with TensorFlow / Keras.
Trains on the cleaned Gujarati corpus and saves model + tokenizer for inference.
"""

import os
import numpy as np
import tensorflow as tf
from tensorflow import keras
from tensorflow.keras import layers

from dataset import (
    GUJARATI_CORPUS,
    GujaratiTokenizer,
    clean_gujarati_text,
    prepare_sequences,
)

# ─── Hyperparameters ──────────────────────────────────────────────
SEQ_LENGTH = 40        # characters of context
EMBEDDING_DIM = 64
LSTM_UNITS = 128
DROPOUT = 0.2
BATCH_SIZE = 64
EPOCHS = 5
LEARNING_RATE = 0.001
MODEL_DIR = os.path.join(os.path.dirname(__file__), "saved_model")

# ─── Build Model ──────────────────────────────────────────────────
def build_bilstm_model(vocab_size: int) -> keras.Model:
    """Construct BiLSTM model for next-character prediction."""
    model = keras.Sequential([
        layers.Embedding(input_dim=vocab_size, output_dim=EMBEDDING_DIM,
                         input_length=SEQ_LENGTH, name="embedding"),
        layers.Bidirectional(
            layers.LSTM(LSTM_UNITS, return_sequences=True, name="lstm_1"),
            name="bilstm_1"
        ),
        layers.Dropout(DROPOUT, name="dropout_1"),
        layers.Bidirectional(
            layers.LSTM(LSTM_UNITS, name="lstm_2"),
            name="bilstm_2"
        ),
        layers.Dropout(DROPOUT, name="dropout_2"),
        layers.Dense(LSTM_UNITS, activation="relu", name="dense_1"),
        layers.Dense(vocab_size, activation="softmax", name="output"),
    ])
    return model


# ─── Training ─────────────────────────────────────────────────────
def train():
    print("=" * 60)
    print("  Gujarati BiLSTM Character-Level Text Generation")
    print("=" * 60)

    # 1. Prepare data
    cleaned_text = clean_gujarati_text(GUJARATI_CORPUS)
    tokenizer = GujaratiTokenizer()
    tokenizer.fit(cleaned_text)

    X, y = prepare_sequences(cleaned_text, tokenizer, seq_length=SEQ_LENGTH)
    y_cat = keras.utils.to_categorical(y, num_classes=tokenizer.vocab_size)

    # 2. Build model
    model = build_bilstm_model(tokenizer.vocab_size)
    model.compile(
        optimizer=keras.optimizers.Adam(learning_rate=LEARNING_RATE),
        loss="categorical_crossentropy",
        metrics=["accuracy"],
    )
    model.summary()

    # 3. Callbacks
    os.makedirs(MODEL_DIR, exist_ok=True)
    callbacks = [
        keras.callbacks.EarlyStopping(
            monitor="loss", patience=5, restore_best_weights=True
        ),
        keras.callbacks.ReduceLROnPlateau(
            monitor="loss", factor=0.5, patience=3, min_lr=1e-6
        ),
    ]

    # 4. Train
    model.fit(
        X, y_cat,
        batch_size=BATCH_SIZE,
        epochs=EPOCHS,
        callbacks=callbacks,
        verbose=1,
    )

    # 5. Save model + tokenizer
    model_path = os.path.join(MODEL_DIR, "gujarati_bilstm.keras")
    tokenizer_path = os.path.join(MODEL_DIR, "tokenizer.json")

    model.save(model_path)
    tokenizer.save(tokenizer_path)

    print(f"\n✓ Model saved to {model_path}")
    print(f"✓ Tokenizer saved to {tokenizer_path}")
    return model, tokenizer


# ─── Inference helper ─────────────────────────────────────────────
def generate_next_chars(
    model: keras.Model,
    tokenizer: GujaratiTokenizer,
    seed_text: str,
    num_chars: int = 20,
    temperature: float = 0.7,
) -> str:
    """Generate next characters given seed text."""
    result = list(seed_text)
    current = seed_text

    for _ in range(num_chars):
        # Pad / truncate to SEQ_LENGTH
        encoded = tokenizer.encode(current)
        if len(encoded) < SEQ_LENGTH:
            encoded = [0] * (SEQ_LENGTH - len(encoded)) + encoded
        else:
            encoded = encoded[-SEQ_LENGTH:]

        x = np.array([encoded], dtype=np.int32)
        preds = model.predict(x, verbose=0)[0]

        # Numerically stable temperature sampling
        preds = np.log(preds + 1e-8) / temperature
        preds -= np.max(preds)
        preds = np.exp(preds) / np.sum(np.exp(preds))
        next_idx = np.random.choice(len(preds), p=preds)
        next_char = tokenizer.idx_to_char.get(next_idx, "")

        result.append(next_char)
        current = "".join(result)

    return "".join(result)


def predict_next_words(
    model: keras.Model,
    tokenizer: GujaratiTokenizer,
    seed_text: str,
    num_suggestions: int = 3,
    word_max_chars: int = 30,
    temperature: float = 0.6,
) -> list:
    """
    Generate multiple next-word suggestions.
    Each suggestion is produced by sampling characters until a space or newline.
    """
    suggestions = set()
    attempts = 0
    max_attempts = num_suggestions * 4

    while len(suggestions) < num_suggestions and attempts < max_attempts:
        attempts += 1
        current = seed_text
        word_chars = []

        for _ in range(word_max_chars):
            encoded = tokenizer.encode(current)
            if len(encoded) < SEQ_LENGTH:
                encoded = [0] * (SEQ_LENGTH - len(encoded)) + encoded
            else:
                encoded = encoded[-SEQ_LENGTH:]

            x = np.array([encoded], dtype=np.int32)
            preds = model.predict(x, verbose=0)[0]

            # Numerically stable temperature sampling for diversity
            t = temperature + (attempts * 0.05)
            preds = np.log(preds + 1e-8) / t
            preds -= np.max(preds)
            preds = np.exp(preds) / np.sum(np.exp(preds))
            next_idx = np.random.choice(len(preds), p=preds)
            next_char = tokenizer.idx_to_char.get(next_idx, "")

            if next_char in (" ", "\n", "") or next_idx == tokenizer.char_to_idx.get(tokenizer.EOS_TOKEN, -1):
                break

            word_chars.append(next_char)
            current = current + next_char

        word = "".join(word_chars).strip()
        if word and len(word) >= 1:
            suggestions.add(word)

    return list(suggestions)[:num_suggestions]


if __name__ == "__main__":
    model, tokenizer = train()

    # Quick demo
    seed = "ગુજરાતની રાજધાની "
    print(f"\nSeed: '{seed}'")
    generated = generate_next_chars(model, tokenizer, seed, num_chars=40)
    print(f"Generated: '{generated}'")

    suggestions = predict_next_words(model, tokenizer, seed)
    print(f"Next word suggestions: {suggestions}")
