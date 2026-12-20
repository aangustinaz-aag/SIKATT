import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class CheckItem {
  final int no;
  final String name;
  final int bobot;
  const CheckItem(this.no, this.name, this.bobot);

  Map<String, dynamic> toMap() => {'no': no, 'name': name, 'bobot': bobot};
  factory CheckItem.fromMap(Map m) =>
      CheckItem((m['no'] as num).toInt(), m['name'] as String, (m['bobot'] as num).toInt());
}

class EstateMaster {
  final String kode;
  final List<String> afdelings;
  final Map<String, String> rayon;
  const EstateMaster(this.kode, this.afdelings, [this.rayon = const {}]);

  Map<String, dynamic> toMap() => {'kode': kode, 'afdelings': afdelings, 'rayon': rayon};
  factory EstateMaster.fromMap(Map m) => EstateMaster(
        m['kode'] as String,
        List<String>.from(m['afdelings'] ?? const []),
        Map<String, String>.from(m['rayon'] ?? const {}),
      );
}

class Role {
  static const admin = 'admin';
  static const penilai = 'penilai';
  static const viewer = 'viewer';
  static const all = [admin, penilai, viewer];
  static String label(String r) =>
      {admin: 'Admin', penilai: 'Penilai', viewer: 'Viewer'}[r] ?? r;
}

class AppUser {
  final String uid;
  final String nama;
  final String email;
  final String role;
  final List<String> estates; // akses yang diberikan Admin
  final List<String> afdelings; // kosong = semua afdeling di estate tsb
  final List<String> pilihEstates; // pilihan di Pengaturan
  final List<String> pilihAfdelings;
  final bool aktif;
  final bool wajibGantiPassword;

  const AppUser({
    required this.uid,
    required this.nama,
    required this.email,
    required this.role,
    this.estates = const [],
    this.afdelings = const [],
    this.pilihEstates = const [],
    this.pilihAfdelings = const [],
    this.aktif = true,
    this.wajibGantiPassword = false,
  });

  bool get isAdmin => role == Role.admin;
  bool get canInput => role == Role.admin || role == Role.penilai;

  factory AppUser.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    return AppUser(
      uid: d.id,
      nama: (m['nama'] ?? '') as String,
      email: (m['email'] ?? '') as String,
      role: (m['role'] ?? Role.viewer) as String,
      estates: List<String>.from(m['estates'] ?? const []),
      afdelings: List<String>.from(m['afdelings'] ?? const []),
      pilihEstates: List<String>.from(m['pilihEstates'] ?? const []),
      pilihAfdelings: List<String>.from(m['pilihAfdelings'] ?? const []),
      aktif: (m['aktif'] ?? true) as bool,
      wajibGantiPassword: (m['wajibGantiPassword'] ?? false) as bool,
    );
  }

  Map<String, dynamic> toMap() => {
        'nama': nama,
        'email': email,
        'role': role,
        'estates': estates,
        'afdelings': afdelings,
        'pilihEstates': pilihEstates,
        'pilihAfdelings': pilihAfdelings,
        'aktif': aktif,
        'wajibGantiPassword': wajibGantiPassword,
      };
}

class Answer {
  bool? sesuai;
  String? fotoId;
  String? fotoUrl;
  bool fotoGaleri;
  Answer({this.sesuai, this.fotoId, this.fotoUrl, this.fotoGaleri = false});

  Map<String, dynamic> toMap() =>
      {'sesuai': sesuai, 'fotoId': fotoId, 'fotoUrl': fotoUrl, 'fotoGaleri': fotoGaleri};
  factory Answer.fromMap(Map m) => Answer(
        sesuai: m['sesuai'] as bool?,
        fotoId: m['fotoId'] as String?,
        fotoUrl: m['fotoUrl'] as String?,
        fotoGaleri: (m['fotoGaleri'] ?? false) as bool,
      );
  Answer copy() => Answer(sesuai: sesuai, fotoId: fotoId, fotoUrl: fotoUrl, fotoGaleri: fotoGaleri);
}

DateTime? _ts(dynamic v) => v is Timestamp ? v.toDate() : (v is DateTime ? v : null);

class Inspection {
  String id;
  DateTime tanggal;
  String petugasUid;
  String petugasNama;
  String estate;
  String afdeling;
  String nomorBarak;
  String namaKK;
  String? fotoDepanId;
  String? fotoDepanUrl;
  double? lat;
  double? lng;
  List<Answer> jawaban;
  List<String> itemNames;
  List<int> itemBobot;
  DateTime dibuat;
  DateTime? diubah;

  Inspection({
    required this.id,
    required this.tanggal,
    required this.petugasUid,
    required this.petugasNama,
    required this.estate,
    required this.afdeling,
    required this.nomorBarak,
    required this.namaKK,
    this.fotoDepanId,
    this.fotoDepanUrl,
    this.lat,
    this.lng,
    required this.jawaban,
    required this.itemNames,
    required this.itemBobot,
    required this.dibuat,
    this.diubah,
  });

  int get totalBobotTemuan {
    var t = 0;
    for (var i = 0; i < jawaban.length; i++) {
      if (jawaban[i].sesuai == false) t += itemBobot[i];
    }
    return t;
  }

  int get jumlahTemuan => jawaban.where((a) => a.sesuai == false).length;

  bool canEditBy(AppUser u) =>
      u.isAdmin ||
      (u.canInput &&
          u.uid == petugasUid &&
          DateTime.now().isBefore(dibuat.add(const Duration(hours: 48))));

  Map<String, dynamic> toMap() => {
        'tanggal': Timestamp.fromDate(tanggal),
        'petugasUid': petugasUid,
        'petugasNama': petugasNama,
        'estate': estate,
        'afdeling': afdeling,
        'nomorBarak': nomorBarak,
        'namaKK': namaKK,
        'fotoDepanId': fotoDepanId,
        'fotoDepanUrl': fotoDepanUrl,
        'lat': lat,
        'lng': lng,
        'jawaban': jawaban.map((a) => a.toMap()).toList(),
        'itemNames': itemNames,
        'itemBobot': itemBobot,
        'totalBobotTemuan': totalBobotTemuan,
        'jumlahTemuan': jumlahTemuan,
        'dibuat': Timestamp.fromDate(dibuat),
        'diubah': diubah == null ? null : Timestamp.fromDate(diubah!),
      };

  factory Inspection.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    return Inspection(
      id: d.id,
      tanggal: _ts(m['tanggal']) ?? DateTime.now(),
      petugasUid: (m['petugasUid'] ?? '') as String,
      petugasNama: (m['petugasNama'] ?? '') as String,
      estate: (m['estate'] ?? '') as String,
      afdeling: (m['afdeling'] ?? '') as String,
      nomorBarak: (m['nomorBarak'] ?? '') as String,
      namaKK: (m['namaKK'] ?? '') as String,
      fotoDepanId: m['fotoDepanId'] as String?,
      fotoDepanUrl: m['fotoDepanUrl'] as String?,
      lat: (m['lat'] as num?)?.toDouble(),
      lng: (m['lng'] as num?)?.toDouble(),
      jawaban: ((m['jawaban'] ?? const []) as List).map((e) => Answer.fromMap(e as Map)).toList(),
      itemNames: List<String>.from(m['itemNames'] ?? const []),
      itemBobot: ((m['itemBobot'] ?? const []) as List).map((e) => (e as num).toInt()).toList(),
      dibuat: _ts(m['dibuat']) ?? DateTime.now(),
      diubah: _ts(m['diubah']),
    );
  }
}

/// Aturan batas tindak lanjut (standar baku dari rancangan).
class Batas {
  static String label(int bobot) =>
      {3: 'Maks. 2 × 24 jam', 2: '3–7 hari', 1: '> 7 hari'}[bobot] ?? '-';
  static Duration durasi(int bobot) =>
      bobot >= 3 ? const Duration(hours: 48) : const Duration(days: 7);
}

class Followup {
  String id;
  String inspectionId;
  int itemNo;
  String namaItem;
  int bobot;
  String estate;
  String afdeling;
  String nomorBarak;
  String namaKK;
  String petugasNama;
  DateTime tanggalTemuan;
  DateTime tenggat;
  String status; // terbuka | selesai
  String? temuanFotoId;
  String? temuanFotoUrl;
  String? tindakLanjut;
  String? fotoSesudahId;
  String? fotoSesudahUrl;
  DateTime? tanggalSelesai;
  String? selesaiOleh;

  Followup({
    required this.id,
    required this.inspectionId,
    required this.itemNo,
    required this.namaItem,
    required this.bobot,
    required this.estate,
    required this.afdeling,
    required this.nomorBarak,
    required this.namaKK,
    required this.petugasNama,
    required this.tanggalTemuan,
    required this.tenggat,
    this.status = 'terbuka',
    this.temuanFotoId,
    this.temuanFotoUrl,
    this.tindakLanjut,
    this.fotoSesudahId,
    this.fotoSesudahUrl,
    this.tanggalSelesai,
    this.selesaiOleh,
  });

  bool get isOpen => status == 'terbuka';

  /// Bobot 1 (> 7 hari) tidak punya status terlambat, hanya pengingat setelah hari ke-7.
  bool get isLate => isOpen && bobot > 1 && DateTime.now().isAfter(tenggat);
  bool get needsReminder =>
      isOpen && (isLate || (bobot == 1 && DateTime.now().isAfter(tenggat)) || isDueSoon);
  bool get isDueSoon =>
      isOpen && bobot > 1 && !isLate && tenggat.difference(DateTime.now()).inHours <= 24;
  bool? get tepatWaktu =>
      tanggalSelesai == null ? null : (bobot == 1 || !tanggalSelesai!.isAfter(tenggat));

  String get badge {
    if (!isOpen) return tepatWaktu == false ? 'Selesai (terlambat)' : 'Selesai';
    final now = DateTime.now();
    if (bobot == 1) {
      final d = now.difference(tanggalTemuan).inDays;
      return d > 7 ? 'Pengingat: $d hari' : 'Bobot 1 · > 7 hari';
    }
    final diff = tenggat.difference(now);
    if (diff.isNegative) {
      final h = -diff.inHours;
      return h < 24 ? 'Lewat $h jam' : 'Lewat ${(h / 24).floor()} hari';
    }
    return diff.inHours < 24 ? 'Sisa ${diff.inHours} jam' : 'Sisa ${(diff.inHours / 24).ceil()} hari';
  }

  Map<String, dynamic> toMap() => {
        'inspectionId': inspectionId,
        'itemNo': itemNo,
        'namaItem': namaItem,
        'bobot': bobot,
        'estate': estate,
        'afdeling': afdeling,
        'nomorBarak': nomorBarak,
        'namaKK': namaKK,
        'petugasNama': petugasNama,
        'tanggalTemuan': Timestamp.fromDate(tanggalTemuan),
        'tenggat': Timestamp.fromDate(tenggat),
        'status': status,
        'temuanFotoId': temuanFotoId,
        'temuanFotoUrl': temuanFotoUrl,
        'tindakLanjut': tindakLanjut,
        'fotoSesudahId': fotoSesudahId,
        'fotoSesudahUrl': fotoSesudahUrl,
        'tanggalSelesai': tanggalSelesai == null ? null : Timestamp.fromDate(tanggalSelesai!),
        'tepatWaktu': tepatWaktu,
        'selesaiOleh': selesaiOleh,
      };

  factory Followup.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    return Followup(
      id: d.id,
      inspectionId: (m['inspectionId'] ?? '') as String,
      itemNo: (m['itemNo'] as num? ?? 0).toInt(),
      namaItem: (m['namaItem'] ?? '') as String,
      bobot: (m['bobot'] as num? ?? 1).toInt(),
      estate: (m['estate'] ?? '') as String,
      afdeling: (m['afdeling'] ?? '') as String,
      nomorBarak: (m['nomorBarak'] ?? '') as String,
      namaKK: (m['namaKK'] ?? '') as String,
      petugasNama: (m['petugasNama'] ?? '') as String,
      tanggalTemuan: _ts(m['tanggalTemuan']) ?? DateTime.now(),
      tenggat: _ts(m['tenggat']) ?? DateTime.now(),
      status: (m['status'] ?? 'terbuka') as String,
      temuanFotoId: m['temuanFotoId'] as String?,
      temuanFotoUrl: m['temuanFotoUrl'] as String?,
      tindakLanjut: m['tindakLanjut'] as String?,
      fotoSesudahId: m['fotoSesudahId'] as String?,
      fotoSesudahUrl: m['fotoSesudahUrl'] as String?,
      tanggalSelesai: _ts(m['tanggalSelesai']),
      selesaiOleh: m['selesaiOleh'] as String?,
    );
  }

  static List<Followup> fromInspection(Inspection ins) {
    final out = <Followup>[];
    for (var i = 0; i < ins.jawaban.length; i++) {
      final a = ins.jawaban[i];
      if (a.sesuai != false) continue;
      final bobot = ins.itemBobot[i];
      out.add(Followup(
        id: '${ins.id}_${i + 1}',
        inspectionId: ins.id,
        itemNo: i + 1,
        namaItem: ins.itemNames[i],
        bobot: bobot,
        estate: ins.estate,
        afdeling: ins.afdeling,
        nomorBarak: ins.nomorBarak,
        namaKK: ins.namaKK,
        petugasNama: ins.petugasNama,
        tanggalTemuan: ins.tanggal,
        tenggat: ins.tanggal.add(Batas.durasi(bobot)),
        temuanFotoId: a.fotoId,
        temuanFotoUrl: a.fotoUrl,
      ));
    }
    return out;
  }
}

/// Warna nilai rumah: 0 hijau, 1–10 oranye, > 10 merah.
class Skor {
  static Color color(int s) => s == 0
      ? const Color(0xFF067647)
      : (s <= 10 ? const Color(0xFFB54708) : const Color(0xFFB42318));
  static Color bg(int s) => s == 0
      ? const Color(0xFFECFDF3)
      : (s <= 10 ? const Color(0xFFFFFAEB) : const Color(0xFFFEF3F2));
  static String label(int s) => s == 0 ? 'Baik' : (s <= 10 ? 'Perlu perbaikan' : 'Buruk');
}

final fmtTgl = DateFormat('dd/MM/yyyy');
final fmtTglJam = DateFormat('dd/MM/yyyy HH:mm');
final fmtBulan = DateFormat('MMM yy');
