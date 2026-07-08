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
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: false,
      type: FileType.custom,
      allowedExtensions: const ['txt'],
      withData: kIsWeb,
    );

    if (result == null || result.files.isEmpty) {
      return null;
    }

    final file = result.files.single;
    return PickedTrainingFile(
      fileName: file.name,
      sizeBytes: file.size,
      path: file.path,
      bytes: file.bytes,
    );
  }
}
