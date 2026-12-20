import 'dart:typed_data';

class FileStore {
  static final Map<String, Uint8List> _mem = {};

  static Future<void> write(String path, Uint8List bytes) async => _mem[path] = bytes;
  static Future<Uint8List?> read(String path) async => _mem[path];
  static Future<void> deleteDir(String dir) async => _mem.removeWhere((k, _) => k.startsWith('$dir/'));
  static Future<List<String>> dirs() async => _mem.keys.map((k) => k.split('/').first).toSet().toList();
}
