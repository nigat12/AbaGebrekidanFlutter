import 'dart:typed_data';

// Web has no filesystem: "downloads" live in an in-memory cache for the
// duration of the session. Bundled sample media is already available offline,
// so the feature still behaves correctly from a user's point of view.
final Map<String, Uint8List> _memory = <String, Uint8List>{};

Future<void> ensureDirectory(String path) async {}

Future<void> writeBinaryFile(String path, Uint8List bytes) async {
  _memory[path] = bytes;
}

Future<void> deleteFileIfExists(String path) async {
  _memory.remove(path);
}

Future<bool> fileExists(String path) async => _memory.containsKey(path);

Future<int> fileSize(String path) async => _memory[path]?.lengthInBytes ?? 0;
