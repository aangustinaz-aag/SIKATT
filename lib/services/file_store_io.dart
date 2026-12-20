import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

class FileStore {
  static Future<Directory> _root() async {
    final d = Directory('${(await getApplicationDocumentsDirectory()).path}/outbox');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  static Future<void> write(String path, Uint8List bytes) async {
    final f = File('${(await _root()).path}/$path');
    await f.parent.create(recursive: true);
    await f.writeAsBytes(bytes, flush: true);
  }

  static Future<Uint8List?> read(String path) async {
    final f = File('${(await _root()).path}/$path');
    return await f.exists() ? await f.readAsBytes() : null;
  }

  static Future<void> deleteDir(String dir) async {
    final d = Directory('${(await _root()).path}/$dir');
    if (await d.exists()) await d.delete(recursive: true);
  }

  static Future<List<String>> dirs() async {
    final r = await _root();
    return r.listSync().whereType<Directory>().map((d) => d.uri.pathSegments.where((s) => s.isNotEmpty).last).toList();
  }
}
