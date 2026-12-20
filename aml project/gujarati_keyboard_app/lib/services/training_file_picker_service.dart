import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

class PickedTrainingFile {
  final String fileName;
  final int sizeBytes;
  final String? path;
  final Uint8List? bytes;

  const PickedTrainingFile({
    required this.fileName,
    required this.sizeBytes,
    this.path,
    this.bytes,
  });
}

class TrainingFilePickerService {
  Future<PickedTrainingFile?> pickTxtFile() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['txt'],
    );
    if (file == null) return null;

    final bytes = kIsWeb ? await file.readAsBytes() : null;
    final size = bytes?.length ?? await file.length() ?? 0;
    return PickedTrainingFile(
      fileName: file.name,
      sizeBytes: size,
      path: file.path,
      bytes: bytes,
    );
  }
}
