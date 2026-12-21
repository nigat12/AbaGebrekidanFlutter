import 'dart:io';
import 'dart:typed_data';

Future<void> ensureDirectory(String path) async {
  final dir = Directory(path);
  if (!await dir.exists()) {
    await dir.create(recursive: true);
  }
}

Future<void> writeBinaryFile(String path, Uint8List bytes) async {
  final file = File(path);
  final parent = file.parent;
  if (!await parent.exists()) {
    await parent.create(recursive: true);
  }
  await file.writeAsBytes(bytes, flush: true);
}

Future<void> deleteFileIfExists(String path) async {
  final file = File(path);
  if (await file.exists()) {
    await file.delete();
  }
}

Future<bool> fileExists(String path) async => File(path).exists();

Future<int> fileSize(String path) async {
  final file = File(path);
  if (!await file.exists()) return 0;
  return file.length();
}
