import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'share_service.dart';

/// Ukládání přes systémový dialog (android: systémové úložiště, desktop: dialog uložení).
class FilePickerSaver implements ReceivedSaver {
  const FilePickerSaver();
  @override
  Future<String?> save(String fileName, Uint8List bytes) async {
    final path = await FilePicker.platform.saveFile(dialogTitle: fileName, fileName: fileName, bytes: bytes);
    if (path == null) return null; // uživatel zrušil
    if (!(Platform.isAndroid || Platform.isIOS)) await File(path).writeAsBytes(bytes);
    return path;
  }
}
