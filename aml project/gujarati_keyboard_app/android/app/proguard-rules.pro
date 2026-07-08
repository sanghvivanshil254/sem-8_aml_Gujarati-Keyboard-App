# ============================================================
# ProGuard / R8 rules for Gujarati Keyboard App
# ============================================================

# --- Flutter engine ---
-keep class io.flutter.** { *; }
-keep class io.flutter.embedding.** { *; }
-dontwarn io.flutter.embedding.**

# --- TFLite Flutter plugin ---
# Keep the JNI bridge and native method signatures
-keep class org.tensorflow.** { *; }
-keep class com.tfliteflutter.** { *; }
-dontwarn org.tensorflow.**

# --- Keep our Kotlin IME Service ---
-keep class com.gujarati.keyboard.gujarati_keyboard_app.GujaratiIMEService { *; }

# --- General safety ---
# Don't warn about missing annotation classes
-dontwarn javax.annotation.**
-dontwarn kotlin.reflect.**

# Keep native methods
-keepclasseswithmembernames class * {
    native <methods>;
}
