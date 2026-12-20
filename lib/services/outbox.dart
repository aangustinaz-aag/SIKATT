import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import 'file_store.dart';
import 'photo.dart';
import 'repo.dart';
import 'script_api.dart';

/// Antrian kirim inspeksi: data + foto disimpan di HP dulu, lalu dikirim
/// (foto ke Drive, data ke Firestore). Bila gagal (tidak ada sinyal), tetap di antrian.
class Outbox {
  static final pending = ValueNotifier<int>(0);
  static bool _busy = false;

  static String folderFor(Inspection ins) =>
      '${ins.estate}/${ins.afdeling.replaceAll('/', '-')}/${DateFormat('yyyy-MM').format(ins.tanggal)}';

  static Map<String, dynamic> _insJson(Inspection i) => {
        'id': i.id,
        'tanggal': i.tanggal.toIso8601String(),
        'petugasUid': i.petugasUid,
        'petugasNama': i.petugasNama,
        'estate': i.estate,
        'afdeling': i.afdeling,
        'nomorBarak': i.nomorBarak,
        'namaKK': i.namaKK,
        'lat': i.lat,
        'lng': i.lng,
        'jawaban': i.jawaban.map((a) => a.toMap()).toList(),
        'itemNames': i.itemNames,
        'itemBobot': i.itemBobot,
        'dibuat': i.dibuat.toIso8601String(),
      };

  static Inspection _insFrom(Map m) => Inspection(
        id: m['id'],
        tanggal: DateTime.parse(m['tanggal']),
        petugasUid: m['petugasUid'],
        petugasNama: m['petugasNama'],
        estate: m['estate'],
        afdeling: m['afdeling'],
        nomorBarak: m['nomorBarak'],
        namaKK: m['namaKK'],
        lat: (m['lat'] as num?)?.toDouble(),
        lng: (m['lng'] as num?)?.toDouble(),
        jawaban: (m['jawaban'] as List).map((e) => Answer.fromMap(e as Map)).toList(),
        itemNames: List<String>.from(m['itemNames']),
        itemBobot: (m['itemBobot'] as List).map((e) => (e as num).toInt()).toList(),
        dibuat: DateTime.parse(m['dibuat']),
      );

  /// Simpan ke antrian lalu coba kirim. Mengembalikan true bila langsung terkirim.
  static Future<bool> submit(Inspection ins, Map<String, List<PhotoShot>> photos) async {
    final meta = <String, List<Map<String, dynamic>>>{};
    for (final e in photos.entries) {
      final list = <Map<String, dynamic>>[];
      for (var i = 0; i < e.value.length; i++) {
        final f = '${e.key}_$i.jpg';
        await FileStore.write('${ins.id}/$f', e.value[i].bytes);
        list.add({'f': f, 's': e.value[i].stamp});
      }
      meta[e.key] = list;
    }
    await _saveDraft(ins.id, {'ins': _insJson(ins), 'photos': meta, 'uploaded': <String, dynamic>{}, 'error': null});
    await refreshCount();
    try {
      await _process(ins.id);
      return true;
    } catch (e) {
      await _setError(ins.id, '$e');
      return false;
    } finally {
      await refreshCount();
    }
  }

  static Future<void> _saveDraft(String id, Map<String, dynamic> d) =>
      FileStore.write('$id/draft.json', Uint8List.fromList(utf8.encode(jsonEncode(d))));

  static Future<Map<String, dynamic>?> _loadDraft(String id) async {
    final b = await FileStore.read('$id/draft.json');
    return b == null ? null : jsonDecode(utf8.decode(b)) as Map<String, dynamic>;
  }

  static Future<void> _setError(String id, String err) async {
    final d = await _loadDraft(id);
    if (d == null) return;
    d['error'] = err;
    await _saveDraft(id, d);
  }

  static Future<void> _process(String id) async {
    final d = await _loadDraft(id);
    if (d == null) return;
    final ins = _insFrom(d['ins'] as Map);
    final photos = (d['photos'] as Map).cast<String, dynamic>();
    final uploaded = (d['uploaded'] as Map).cast<String, dynamic>();
    final folder = folderFor(ins);
    for (final e in photos.entries) {
      if (uploaded.containsKey(e.key)) continue;
      final shots = <PhotoShot>[];
      for (final p in (e.value as List)) {
        final b = await FileStore.read('$id/${p['f']}');
        if (b != null) shots.add(PhotoShot(b, stamp: p['s'] as String?));
      }
      if (shots.isEmpty) continue;
      final jpg = await PhotoService.collage(shots);
      final r = await ScriptApi.upload(jpg, folder: folder, name: '${ins.id}_${e.key}.jpg');
      uploaded[e.key] = {'id': r.id, 'url': r.url, 'galeri': shots.every((s) => s.fromGallery)};
      d['uploaded'] = uploaded;
      await _saveDraft(id, d);
    }
    final dep = uploaded['depan'] as Map?;
    ins.fotoDepanId = dep?['id'] as String?;
    ins.fotoDepanUrl = dep?['url'] as String?;
    for (var i = 0; i < ins.jawaban.length; i++) {
      final u = uploaded['item_${i + 1}'] as Map?;
      if (u != null) {
        ins.jawaban[i].fotoId = u['id'] as String?;
        ins.jawaban[i].fotoUrl = u['url'] as String?;
        ins.jawaban[i].fotoGaleri = (u['galeri'] ?? false) as bool;
      }
    }
    await Repo.createInspection(ins).timeout(const Duration(seconds: 30));
    await FileStore.deleteDir(id);
  }

  static Future<List<Map<String, dynamic>>> list() async {
    final out = <Map<String, dynamic>>[];
    for (final id in await FileStore.dirs()) {
      final d = await _loadDraft(id);
      if (d != null) out.add({'id': id, ...d});
    }
    return out;
  }

  static Future<void> refreshCount() async {
    try {
      pending.value = (await list()).length;
    } catch (_) {}
  }

  /// Kirim ulang semua antrian. Mengembalikan jumlah yang berhasil.
  static Future<int> processAll() async {
    if (_busy) return 0;
    _busy = true;
    var ok = 0;
    try {
      for (final d in await list()) {
        try {
          await _process(d['id'] as String);
          ok++;
        } catch (e) {
          await _setError(d['id'] as String, '$e');
        }
      }
    } finally {
      _busy = false;
      await refreshCount();
    }
    return ok;
  }

  static Future<void> discard(String id) async {
    await FileStore.deleteDir(id);
    await refreshCount();
  }
}
