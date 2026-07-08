// Non-web stub – SQLite is initialized via sqflite_common_ffi or native plugin.
void initDatabase() {
  // No-op on non-web; main.dart handles desktop via sqfliteFfiInit()
  // and Android/iOS use the native sqflite plugin automatically.
}
