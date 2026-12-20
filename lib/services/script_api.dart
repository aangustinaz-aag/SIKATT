import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config.dart';

class UploadResult {
  final String id;
  final String url;
  UploadResult(this.id, this.url);
}

/// Pemanggilan Google Apps Script (foto ke Drive, ambil foto, backup Spreadsheet).
class ScriptApi {
  static bool get configured => !AppConfig.appsScriptUrl.startsWith('ISI_');

  static Future<Map<String, dynamic>> call(String action, Map<String, dynamic> body) async {
    if (!configured) {
      throw Exception('URL Apps Script belum diisi di lib/config.dart');
    }
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    final payload = jsonEncode({...body, 'action': action, 'idToken': token});
    final uri = Uri.parse(AppConfig.appsScriptUrl);
    http.Response res;
    if (kIsWeb) {
      // Browser mengikuti redirect Apps Script dengan sendirinya.
      res = await http.post(uri, headers: {'Content-Type': 'text/plain;charset=utf-8'}, body: payload)
          .timeout(const Duration(seconds: 90));
    } else {
      // Apps Script membalas POST dengan 302; hasilnya diambil dengan GET ke alamat tujuan.
      final client = http.Client();
      try {
        final req = http.Request('POST', uri)
          ..followRedirects = false
          ..headers['Content-Type'] = 'text/plain;charset=utf-8'
          ..body = payload;
        final streamed = await client.send(req).timeout(const Duration(seconds: 90));
        res = await http.Response.fromStream(streamed);
        if (res.statusCode >= 300 && res.statusCode < 400 && res.headers['location'] != null) {
          res = await client.get(Uri.parse(res.headers['location']!)).timeout(const Duration(seconds: 60));
        }
      } finally {
        client.close();
      }
    }
    if (res.statusCode != 200) {
      throw Exception('Server foto/backup error ${res.statusCode}');
    }
    final Map<String, dynamic> data;
    try {
      data = jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      throw Exception('Balasan Apps Script tidak valid. Pastikan Web App di-deploy untuk "Anyone".');
    }
    if (data['ok'] != true) throw Exception(data['error'] ?? 'Gagal');
    return data;
  }

  static Future<UploadResult> upload(Uint8List jpg, {required String folder, required String name}) async {
    final r = await call('upload', {
      'folder': folder,
      'name': name,
      'mime': 'image/jpeg',
      'data': base64Encode(jpg),
    });
    return UploadResult(r['id'] as String, r['url'] as String);
  }

  static final Map<String, Uint8List> _cache = {};

  static Future<Uint8List> image(String id) async {
    final c = _cache[id];
    if (c != null) return c;
    final r = await call('image', {'id': id});
    final b = base64Decode(r['data'] as String);
    _cache[id] = b;
    return b;
  }

  /// [sheets]: nama sheet -> {headers: [...], rows: [[...]]}. Baris di-upsert berdasarkan kolom pertama (ID).
  static Future<Map<String, dynamic>> backup(Map<String, Map<String, dynamic>> sheets) =>
      call('backup', {'sheets': sheets});
}
