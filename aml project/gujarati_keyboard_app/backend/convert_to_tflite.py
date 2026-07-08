
import os
import tensorflow as tf
from model import train, MODEL_DIR

MODEL_PATH = os.path.join(MODEL_DIR, "gujarati_bilstm.keras")
TOKENIZER_PATH = os.path.join(MODEL_DIR, "tokenizer.json")

def convert_to_tflite():
    # 1. Train if not exists
    if not os.path.exists(MODEL_PATH) or not os.path.exists(TOKENIZER_PATH):
        print("Model or tokenizer not found. Training first...")
        train()
    
    print(f"Loading model from {MODEL_PATH}...")
    try:
        model = tf.keras.models.load_model(MODEL_PATH)
    except Exception as e:
        print(f"Failed to load model: {e}")
        return

    # 2. Convert to TFLite
    print("Converting to TFLite...")
    
    # Allow TensorList ops to be decomposed if possible, or force TFLite builtin LSTM
    run_model = tf.function(lambda x: model(x))
    # Get concrete function
    concrete_func = run_model.get_concrete_function(tf.TensorSpec(model.inputs[0].shape, model.inputs[0].dtype))

    converter = tf.lite.TFLiteConverter.from_concrete_functions([concrete_func])
    
    # Optimize for size and latency, and try to use only TFLite ops
    converter.optimizations = [tf.lite.Optimize.DEFAULT]
    
    # Force TFLite ops ONLY (no Flex Delegate)
    converter.target_spec.supported_ops = [
        tf.lite.OpsSet.TFLITE_BUILTINS
    ]
    # For LSTM models, sometimes we need to allow custom ops if they are standardized, 
    # but standard Keras LSTM should convert to TFLite LSTM if possible.
    # To drop Flex delegate requirement, we usually need to convert Keras LSTM to TFLite LSTM.
    # But Keras 3 (which we might be using) or Keras 2 difference matters.
    # The error came from "TensorListReserve", which implies dynamic RNN.
    # We can try setting experimental_new_converter=True (default true in 2.x).
    
    tflite_model = converter.convert()
    
    # 3. Save TFLite model
    tflite_path = os.path.join(MODEL_DIR, "gujarati_bilstm.tflite")
    with open(tflite_path, "wb") as f:
        f.write(tflite_model)
        
    print(f"TFLite model saved to {tflite_path}")
    print(f"Tokenizer JSON is at {TOKENIZER_PATH}")

if __name__ == "__main__":
    convert_to_tflite()
