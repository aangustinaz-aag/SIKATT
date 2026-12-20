import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

import '../config.dart';

class UpdateInfo {
  final String current;
  final String latest;
  final String? apkUrl;
  final String pageUrl;
  UpdateInfo(this.current, this.latest, this.apkUrl, this.pageUrl);
  bool get hasUpdate => _cmp(latest, current) > 0;

  static int _cmp(String a, String b) {
    List<int> p(String v) => v.split('.').map((e) => int.tryParse(e.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0).toList();
    final x = p(a), y = p(b);
    for (var i = 0; i < 3; i++) {
      final d = (i < x.length ? x[i] : 0) - (i < y.length ? y[i] : 0);
      if (d != 0) return d;
    }
    return 0;
  }
}

class Updater {
  static Future<String> currentVersion() async => (await PackageInfo.fromPlatform()).version;

  static Future<UpdateInfo> check() async {
    final cur = await currentVersion();
    final r = await http.get(Uri.parse('https://api.github.com/repos/${AppConfig.githubRepo}/releases/latest'),
        headers: {'Accept': 'application/vnd.github+json'});
    if (r.statusCode == 404) return UpdateInfo(cur, cur, null, 'https://github.com/${AppConfig.githubRepo}/releases');
    if (r.statusCode != 200) throw Exception('Gagal cek update (${r.statusCode})');
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    final tag = (j['tag_name'] as String? ?? '').replaceFirst('v', '');
    String? apk;
    for (final a in (j['assets'] as List? ?? [])) {
      final n = (a['name'] as String? ?? '');
      if (n.endsWith('.apk')) apk = a['browser_download_url'] as String?;
    }
    return UpdateInfo(cur, tag, apk, j['html_url'] as String? ?? '');
  }
}
