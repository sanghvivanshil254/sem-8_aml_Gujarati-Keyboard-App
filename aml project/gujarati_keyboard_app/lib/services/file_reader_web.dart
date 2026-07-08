// File reader stub for web (dart:io not available)
import 'dart:typed_data';

Future<String?> readFileContent(String path) async {
  return null; // File path access not available on web
}

Future<Uint8List?> readFileBytes(String path) async {
  return null;
}

Future<int?> getFileSize(String path) async {
  return null;
}
