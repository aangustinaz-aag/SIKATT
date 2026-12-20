import 'dart:typed_data';

import 'package:excel/excel.dart' hide NumberFormat;
import 'package:intl/intl.dart';

import '../models.dart';
import 'pptx.dart';
import 'script_api.dart';

/// Data laporan yang sudah difilter.
class ReportData {
  final List<Inspection> ins;
  final List<Followup> fus;
  final bool onlyTS;
  final DateTime from;
  final DateTime to; // eksklusif
  final String scopeLabel;
  ReportData({
    required List<Inspection> ins,
    required List<Followup> fus,
    required this.onlyTS,
    required this.from,
    required this.to,
    required this.scopeLabel,
  })  : ins = onlyTS ? ins.where((i) => i.jumlahTemuan > 0).toList() : ins,
        fus = fus;

  String get periode => '${fmtTgl.format(from)} – ${fmtTgl.format(to.subtract(const Duration(days: 1)))}';
  String get fileStamp => DateFormat('yyyyMMdd').format(from);

  /// Rekap per Estate · Afdeling.
  List<Map<String, dynamic>> rekap() {
    final g = <String, List<Inspection>>{};
    for (final i in ins) {
      g.putIfAbsent('${i.estate}|${i.afdeling}', () => []).add(i);
    }
    final keys = g.keys.toList()..sort();
    return keys.map((k) {
      final l = g[k]!;
      final p = k.split('|');
      final f = fus.where((x) => x.estate == p[0] && x.afdeling == p[1]).toList();
      return {
        'estate': p[0],
        'afdeling': p[1],
        'rumah': l.length,
        'rata': l.isEmpty ? 0.0 : l.map((e) => e.totalBobotTemuan).reduce((a, b) => a + b) / l.length,
        'bersih': l.where((e) => e.totalBobotTemuan == 0).length,
        'temuan': l.fold<int>(0, (a, e) => a + e.jumlahTemuan),
        'terbuka': f.where((x) => x.isOpen).length,
        'selesai': f.where((x) => !x.isOpen).length,
        'terlambat': f.where((x) => x.isLate || x.tepatWaktu == false).length,
      };
    }).toList();
  }

  /// Item dengan temuan terbanyak.
  List<MapEntry<String, int>> topItems([int n = 10]) {
    final c = <String, int>{};
    for (final i in ins) {
      for (var k = 0; k < i.jawaban.length; k++) {
        if (i.jawaban[k].sesuai == false && k < i.itemNames.length) {
          final key = '${k + 1}. ${i.itemNames[k]}';
          c[key] = (c[key] ?? 0) + 1;
        }
      }
    }
    final l = c.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return l.take(n).toList();
  }
}

String _driveLink(String? id) => id == null ? '' : 'https://drive.google.com/file/d/$id/view';

class ExportService {
  // ---------------- Excel ----------------
  static Uint8List excel(ReportData d) {
    final ex = Excel.createExcel();
    final def = ex.getDefaultSheet();
    if (def != null) ex.rename(def, 'Rekap');

    void header(Sheet sh, List<String> cols, {List<double>? widths}) {
      sh.appendRow(cols.map<CellValue?>((c) => TextCellValue(c)).toList());
      final r = sh.maxRows - 1;
      for (var c = 0; c < cols.length; c++) {
        sh.cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: r)).cellStyle = CellStyle(
          bold: true,
          backgroundColorHex: ExcelColor.fromHexString('#134E4A'),
          fontColorHex: ExcelColor.fromHexString('#FFFFFF'),
        );
        if (widths != null && c < widths.length) sh.setColumnWidth(c, widths[c]);
      }
    }

    CellValue t(String? s) => TextCellValue(s ?? '');
    CellValue n(num v) => v is int ? IntCellValue(v) : DoubleCellValue(double.parse(v.toStringAsFixed(2)));

    // Rekap
    final rk = ex['Rekap'];
    rk.appendRow([t('Laporan SIKATT'), t(d.periode), t(d.scopeLabel), t(d.onlyTS ? 'Status: hanya Tidak Sesuai' : 'Status: semua')]);
    rk.appendRow([]);
    header(rk, ['Estate', 'Afdeling', 'Jumlah Rumah', 'Rata-rata Bobot Temuan', 'Rumah Tanpa Temuan', 'Jumlah Temuan',
      'Followup Terbuka', 'Followup Selesai', 'Terlambat'], widths: [10, 10, 14, 22, 18, 14, 16, 16, 12]);
    for (final r in d.rekap()) {
      rk.appendRow([t(r['estate']), t(r['afdeling']), n(r['rumah']), n(r['rata']), n(r['bersih']), n(r['temuan']),
        n(r['terbuka']), n(r['selesai']), n(r['terlambat'])]);
    }

    if (!d.onlyTS) {
      final sh = ex['Detail Inspeksi'];
      final maxItems = d.ins.fold<int>(0, (a, i) => i.jawaban.length > a ? i.jawaban.length : a);
      header(sh, [
        'Tanggal', 'Estate', 'Afdeling', 'Nomor Barak', 'Nama KK', 'Petugas', 'Total Bobot Temuan', 'Kategori',
        'Jumlah Temuan', for (var k = 1; k <= maxItems; k++) 'Item $k', 'Foto Depan',
      ], widths: [12, 8, 9, 12, 24, 20, 12, 16, 10]);
      for (final i in d.ins) {
        sh.appendRow([
          t(fmtTgl.format(i.tanggal)), t(i.estate), t(i.afdeling), t(i.nomorBarak), t(i.namaKK), t(i.petugasNama),
          n(i.totalBobotTemuan), t(Skor.label(i.totalBobotTemuan)), n(i.jumlahTemuan),
          for (var k = 0; k < maxItems; k++)
            t(k < i.jawaban.length ? (i.jawaban[k].sesuai == false ? 'TS' : (i.jawaban[k].sesuai == true ? 'S' : '')) : ''),
          t(_driveLink(i.fotoDepanId)),
        ]);
      }
    }

    final tm = ex['Temuan'];
    header(tm, ['Tanggal', 'Estate', 'Afdeling', 'Nomor Barak', 'Nama KK', 'No', 'Item', 'Bobot', 'Batas', 'Foto Temuan'],
        widths: [12, 8, 9, 12, 24, 5, 50, 7, 16, 45]);
    for (final i in d.ins) {
      for (var k = 0; k < i.jawaban.length; k++) {
        if (i.jawaban[k].sesuai != false) continue;
        final b = k < i.itemBobot.length ? i.itemBobot[k] : 0;
        tm.appendRow([t(fmtTgl.format(i.tanggal)), t(i.estate), t(i.afdeling), t(i.nomorBarak), t(i.namaKK), n(k + 1),
          t(k < i.itemNames.length ? i.itemNames[k] : ''), n(b), t(Batas.label(b)), t(_driveLink(i.jawaban[k].fotoId))]);
      }
    }

    final fu = ex['Followup'];
    header(fu, ['Tanggal Temuan', 'Estate', 'Afdeling', 'Nomor Barak', 'Nama KK', 'Item', 'Bobot', 'Batas', 'Status',
      'Keterangan', 'Tindak Lanjut', 'Tanggal Selesai', 'Selesai Oleh', 'Foto Temuan', 'Foto Sesudah'],
        widths: [14, 8, 9, 12, 24, 45, 7, 16, 10, 18, 35, 16, 20, 45, 45]);
    for (final x in d.fus) {
      fu.appendRow([t(fmtTgl.format(x.tanggalTemuan)), t(x.estate), t(x.afdeling), t(x.nomorBarak), t(x.namaKK),
        t('${x.itemNo}. ${x.namaItem}'), n(x.bobot), t(Batas.label(x.bobot)), t(x.isOpen ? 'Terbuka' : 'Selesai'),
        t(x.badge), t(x.tindakLanjut), t(x.tanggalSelesai == null ? '' : fmtTglJam.format(x.tanggalSelesai!)),
        t(x.selesaiOleh), t(_driveLink(x.temuanFotoId)), t(_driveLink(x.fotoSesudahId))]);
    }

    return Uint8List.fromList(ex.encode() ?? const <int>[]);
  }

  // ---------------- PowerPoint ----------------
  static const _dark = '134E4A', _teal = '0F766E', _muted = '52606D', _ink = '1F2933';

  static String _scoreHex(int s) => s == 0 ? '067647' : (s <= 10 ? 'B54708' : 'B42318');

  static Future<Uint8List> pptx(ReportData d, {void Function(String)? progress, int maxHouses = 30}) async {
    final p = PptxBuilder();
    final f1 = NumberFormat('0.0', 'id');

    void titleBar(PSlide s, String title, [String? sub]) {
      s.rect(0, 0, 960, 70, _dark);
      s.text(32, 12, 800, 50, [
        PText(title, size: 24, bold: true, color: 'FFFFFF'),
        if (sub != null) PText(sub, size: 12, color: '99F6E4'),
      ]);
    }

    // 1. Judul
    final s1 = p.addSlide();
    s1.rect(0, 0, 960, 540, _dark);
    s1.text(60, 170, 840, 200, [
      const PText('Laporan SIKATT', size: 40, bold: true, color: 'FFFFFF'),
      const PText('Inspeksi Kebersihan dan Kesehatan Tempat Tinggal', size: 18, color: 'CCFBF1'),
      PText('Periode ${d.periode}', size: 16, color: 'FFFFFF'),
      PText('${d.scopeLabel}${d.onlyTS ? ' · hanya Tidak Sesuai' : ''}', size: 14, color: '99F6E4'),
    ]);

    // 2. Ringkasan
    final ins = d.ins;
    final avg = ins.isEmpty ? 0.0 : ins.map((e) => e.totalBobotTemuan).reduce((a, b) => a + b) / ins.length;
    final open = d.fus.where((x) => x.isOpen).length;
    final done = d.fus.where((x) => !x.isOpen).length;
    final late = d.fus.where((x) => x.isLate || x.tepatWaktu == false).length;
    final s2 = p.addSlide();
    titleBar(s2, 'Ringkasan', d.periode);
    final stats = [
      ('${ins.length}', 'Rumah dinilai', _teal),
      (f1.format(avg), 'Rata-rata bobot temuan', _scoreHex(avg.round())),
      ('${ins.where((e) => e.totalBobotTemuan == 0).length}', 'Rumah tanpa temuan', '067647'),
      ('${ins.fold<int>(0, (a, e) => a + e.jumlahTemuan)}', 'Jumlah temuan', 'B54708'),
      ('$open', 'Followup terbuka', 'B54708'),
      ('$done', 'Followup selesai', '067647'),
      ('$late', 'Terlambat', 'B42318'),
    ];
    for (var i = 0; i < stats.length; i++) {
      final x = 40 + (i % 4) * 225.0, y = 110 + (i ~/ 4) * 170.0;
      s2.rect(x, y, 205, 145, 'F4F6F5');
      s2.text(x, y + 20, 205, 110, [
        PText(stats[i].$1, size: 36, bold: true, color: stats[i].$3),
        PText(stats[i].$2, size: 13, color: _muted),
      ], align: 'ctr');
    }

    // 3. Per Afdeling
    final rk = d.rekap()..sort((a, b) => (b['rata'] as double).compareTo(a['rata'] as double));
    final s3 = p.addSlide();
    titleBar(s3, 'Rata-rata bobot temuan per Afdeling', 'Makin kecil makin baik (0 = tanpa temuan, maks. 40)');
    final maxR = rk.fold<double>(1, (a, r) => (r['rata'] as double) > a ? r['rata'] as double : a);
    final rows = rk.take(14).toList();
    for (var i = 0; i < rows.length; i++) {
      final r = rows[i];
      final y = 95 + i * 31.0;
      final v = r['rata'] as double;
      s3.text(30, y, 170, 28, [PText('${r['estate']} · Afd ${r['afdeling']}', size: 12, color: _ink)], anchor: 'ctr');
      s3.rect(205, y + 6, 600 * v / maxR + 2, 16, _scoreHex(v.round()));
      s3.text(815, y, 130, 28, [PText('${f1.format(v)} (${r['rumah']} rmh)', size: 12, bold: true, color: _ink)], anchor: 'ctr');
    }
    if (rows.isEmpty) s3.text(30, 100, 900, 40, [const PText('Belum ada data.', color: _muted)]);

    // 4. Item temuan terbanyak
    final top = d.topItems();
    final s4 = p.addSlide();
    titleBar(s4, '10 item temuan terbanyak', d.periode);
    final maxT = top.fold<int>(1, (a, e) => e.value > a ? e.value : a);
    for (var i = 0; i < top.length; i++) {
      final y = 95 + i * 42.0;
      s4.text(30, y, 470, 38, [PText(top[i].key, size: 12, color: _ink)], anchor: 'ctr');
      s4.rect(505, y + 10, 360 * top[i].value / maxT + 2, 18, 'B42318');
      s4.text(875, y, 70, 38, [PText('${top[i].value}', size: 13, bold: true, color: _ink)], anchor: 'ctr');
    }
    if (top.isEmpty) s4.text(30, 100, 900, 40, [const PText('Tidak ada temuan.', color: _muted)]);

    // 5. Followup
    final s5 = p.addSlide();
    titleBar(s5, 'Status followup', 'Temuan terbuka yang perlu diprioritaskan');
    final pri = d.fus.where((x) => x.isOpen).toList()
      ..sort((a, b) => (a.isLate ? 0 : 1).compareTo(b.isLate ? 0 : 1));
    final lines = pri.take(14).map((x) => PText(
        '${x.badge} · ${x.estate} Afd ${x.afdeling} · ${x.nomorBarak} ${x.namaKK} · ${x.itemNo}. ${x.namaItem}',
        size: 11,
        color: x.isLate ? 'B42318' : _ink)).toList();
    s5.text(30, 85, 900, 440, lines.isEmpty ? [const PText('Tidak ada temuan terbuka.', color: _muted)] : lines);

    // 6+. Per rumah bertemuan
    final houses = ins.where((i) => i.jumlahTemuan > 0).toList()
      ..sort((a, b) => b.totalBobotTemuan.compareTo(a.totalBobotTemuan));
    var k = 0;
    for (final h in houses.take(maxHouses)) {
      k++;
      progress?.call('Menyiapkan slide rumah $k/${houses.take(maxHouses).length}...');
      final s = p.addSlide();
      titleBar(s, '${h.namaKK} · ${h.nomorBarak}', '${h.estate} · Afd ${h.afdeling} · ${fmtTgl.format(h.tanggal)} · ${h.petugasNama}');
      s.text(800, 8, 140, 56, [PText('${h.totalBobotTemuan}', size: 30, bold: true, color: 'FFFFFF')], align: 'r');
      final items = <PText>[];
      final photos = <String>[];
      for (var j = 0; j < h.jawaban.length; j++) {
        if (h.jawaban[j].sesuai != false) continue;
        final b = j < h.itemBobot.length ? h.itemBobot[j] : 0;
        items.add(PText('${j + 1}. ${j < h.itemNames.length ? h.itemNames[j] : ''} (bobot $b)', size: 12, color: _ink));
        if (h.jawaban[j].fotoId != null) photos.add(h.jawaban[j].fotoId!);
      }
      s.text(24, 85, 330, 440, items);
      final ph = photos.take(4).toList();
      final cols = ph.length <= 1 ? 1 : 2;
      final rowsN = (ph.length / cols).ceil();
      for (var q = 0; q < ph.length; q++) {
        try {
          final bytes = await ScriptApi.image(ph[q]);
          final cw = 580 / cols, chh = 440 / (rowsN == 0 ? 1 : rowsN);
          s.image(bytes, 365 + (q % cols) * cw + 4, 85 + (q ~/ cols) * chh + 4, cw - 8, chh - 8);
        } catch (_) {}
      }
    }
    if (houses.length > maxHouses) {
      final s = p.addSlide();
      titleBar(s, 'Catatan');
      s.text(30, 100, 900, 80, [
        PText('Ditampilkan $maxHouses rumah dengan bobot temuan tertinggi dari ${houses.length} rumah bertemuan. '
            'Data lengkap ada di export Excel.', size: 14, color: _ink),
      ]);
    }
    return p.build();
  }

  // ---------------- Backup ke Spreadsheet ----------------
  static Map<String, dynamic> _sheet(List<String> headers, List<List<Object?>> rows) => {'headers': headers, 'rows': rows};

  static Future<String> backup({
    required List<Inspection> ins,
    required List<Followup> fus,
    required List<AppUser> users,
    void Function(String)? progress,
  }) async {
    final maxItems = ins.fold<int>(18, (a, i) => i.jawaban.length > a ? i.jawaban.length : a);
    final insRows = ins
        .map((i) => <Object?>[
              i.id, fmtTglJam.format(i.tanggal), i.estate, i.afdeling, i.nomorBarak, i.namaKK, i.petugasNama,
              i.totalBobotTemuan, i.jumlahTemuan, _driveLink(i.fotoDepanId), i.lat, i.lng,
              for (var k = 0; k < maxItems; k++)
                k < i.jawaban.length ? (i.jawaban[k].sesuai == false ? 'TS' : (i.jawaban[k].sesuai == true ? 'S' : '')) : '',
              i.diubah == null ? '' : fmtTglJam.format(i.diubah!),
            ])
        .toList();
    final fuRows = fus
        .map((x) => <Object?>[
              x.id, x.inspectionId, fmtTgl.format(x.tanggalTemuan), x.estate, x.afdeling, x.nomorBarak, x.namaKK,
              x.itemNo, x.namaItem, x.bobot, fmtTglJam.format(x.tenggat), x.isOpen ? 'Terbuka' : 'Selesai',
              x.tindakLanjut ?? '', x.tanggalSelesai == null ? '' : fmtTglJam.format(x.tanggalSelesai!),
              x.tepatWaktu == null ? '' : (x.tepatWaktu! ? 'Ya' : 'Tidak'), x.selesaiOleh ?? '',
              _driveLink(x.temuanFotoId), _driveLink(x.fotoSesudahId),
            ])
        .toList();
    final userRows = users
        .map((u) => <Object?>[u.uid, u.nama, u.email, Role.label(u.role), u.estates.join(', '), u.afdelings.join(', '),
              u.aktif ? 'Aktif' : 'Nonaktif'])
        .toList();

    final sheets = <String, (List<String>, List<List<Object?>>)>{
      'Inspeksi': ([
        'ID', 'Tanggal', 'Estate', 'Afdeling', 'Nomor Barak', 'Nama KK', 'Petugas', 'Total Bobot Temuan',
        'Jumlah Temuan', 'Foto Depan', 'Lat', 'Lng', for (var k = 1; k <= maxItems; k++) 'Item $k', 'Diubah',
      ], insRows),
      'Followup': ([
        'ID', 'ID Inspeksi', 'Tanggal Temuan', 'Estate', 'Afdeling', 'Nomor Barak', 'Nama KK', 'No Item', 'Item',
        'Bobot', 'Tenggat', 'Status', 'Tindak Lanjut', 'Tanggal Selesai', 'Tepat Waktu', 'Selesai Oleh',
        'Foto Temuan', 'Foto Sesudah',
      ], fuRows),
      'Users': (['UID', 'Nama', 'Email', 'Role', 'Estate', 'Afdeling', 'Status'], userRows),
    };
    var url = '';
    for (final e in sheets.entries) {
      final rows = e.value.$2;
      for (var start = 0; start < rows.length || start == 0; start += 300) {
        progress?.call('Backup ${e.key} ${rows.isEmpty ? 0 : start + 1}/${rows.length}...');
        final chunk = rows.sublist(start, (start + 300).clamp(0, rows.length));
        final r = await ScriptApi.backup({e.key: _sheet(e.value.$1, chunk)});
        url = (r['url'] as String?) ?? url;
        if (rows.isEmpty) break;
      }
    }
    return url;
  }
}
