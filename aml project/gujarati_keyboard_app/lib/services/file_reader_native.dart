// File reader for mobile/desktop platforms using dart:io
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

Future<Stream<String>?> openTextLineStream(String path) async {
  try {
    final file = File(path);
    if (await file.exists()) {
      return file
          .openRead()
          .transform(const Utf8Decoder(allowMalformed: true))
          .transform(const LineSplitter());
    }
  } catch (_) {}
  return null;
}

Future<Uint8List?> readFileBytes(String path) async {
  try {
    final file = File(path);
    if (await file.exists()) {
      return await file.readAsBytes();
    }
  } catch (_) {}
  return null;
}

Future<int?> getFileSize(String path) async {
  try {
    final file = File(path);
    if (await file.exists()) {
      return await file.length();
    }
  } catch (_) {}
  return null;
}
