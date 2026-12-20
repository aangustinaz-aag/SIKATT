import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../firebase_options.dart';
import '../models.dart';

/// Semua akses Firestore.
class Repo {
  static final db = FirebaseFirestore.instance;
  static CollectionReference<Map<String, dynamic>> get _ins => db.collection('inspections');
  static CollectionReference<Map<String, dynamic>> get _fu => db.collection('followups');
  static CollectionReference<Map<String, dynamic>> get _users => db.collection('users');

  static String newId() => _ins.doc().id;

  // ---------- Inspeksi ----------

  /// [estates] null = semua estate (Admin).
  static Stream<List<Inspection>> inspections({List<String>? estates, required DateTime from, DateTime? to}) {
    if (estates != null && estates.isEmpty) return Stream.value(const []);
    Query<Map<String, dynamic>> q = _ins;
    if (estates != null) q = q.where('estate', whereIn: estates.take(30).toList());
    q = q.where('tanggal', isGreaterThanOrEqualTo: Timestamp.fromDate(from));
    if (to != null) q = q.where('tanggal', isLessThan: Timestamp.fromDate(to));
    q = q.orderBy('tanggal', descending: true);
    return q.snapshots().map((s) => s.docs.map(Inspection.fromDoc).toList());
  }

  static Future<List<Inspection>> inspectionsOnce({List<String>? estates, required DateTime from, DateTime? to}) =>
      inspections(estates: estates, from: from, to: to).first;

  static Future<void> createInspection(Inspection ins) async {
    final b = db.batch();
    b.set(_ins.doc(ins.id), ins.toMap());
    for (final f in Followup.fromInspection(ins)) {
      b.set(_fu.doc(f.id), f.toMap());
    }
    await b.commit();
  }

  /// Simpan perubahan inspeksi dan sesuaikan followup: item yang kini Sesuai dihapus
  /// (jika belum selesai), temuan baru dibuat.
  /// [scope] = estate yang boleh diakses (null untuk Admin), agar query lolos aturan keamanan.
  static Future<QuerySnapshot<Map<String, dynamic>>> _fuOf(String id, List<String>? scope) {
    Query<Map<String, dynamic>> q = _fu.where('inspectionId', isEqualTo: id);
    if (scope != null) q = q.where('estate', whereIn: scope.take(30).toList());
    return q.get();
  }

  static Future<void> updateInspection(Inspection ins, {List<String>? scope}) async {
    ins.diubah = DateTime.now();
    final existing = await _fuOf(ins.id, scope);
    final byId = {for (final d in existing.docs) d.id: Followup.fromDoc(d)};
    final wanted = {for (final f in Followup.fromInspection(ins)) f.id: f};
    final b = db.batch();
    b.set(_ins.doc(ins.id), ins.toMap());
    for (final e in byId.entries) {
      if (!wanted.containsKey(e.key) && e.value.isOpen) b.delete(_fu.doc(e.key));
    }
    for (final w in wanted.entries) {
      final old = byId[w.key];
      if (old == null) {
        b.set(_fu.doc(w.key), w.value.toMap());
      } else {
        b.update(_fu.doc(w.key), {
          'estate': ins.estate,
          'afdeling': ins.afdeling,
          'nomorBarak': ins.nomorBarak,
          'namaKK': ins.namaKK,
          'tanggalTemuan': Timestamp.fromDate(ins.tanggal),
          'tenggat': Timestamp.fromDate(w.value.tenggat),
          'temuanFotoId': w.value.temuanFotoId,
          'temuanFotoUrl': w.value.temuanFotoUrl,
        });
      }
    }
    await b.commit();
  }

  static Future<void> deleteInspection(String id) async {
    final fus = await _fuOf(id, null);
    final b = db.batch();
    for (final d in fus.docs) {
      b.delete(d.reference);
    }
    b.delete(_ins.doc(id));
    await b.commit();
  }

  // ---------- Followup ----------

  static Stream<List<Followup>> openFollowups({List<String>? estates}) {
    if (estates != null && estates.isEmpty) return Stream.value(const []);
    Query<Map<String, dynamic>> q = _fu.where('status', isEqualTo: 'terbuka');
    if (estates != null) q = q.where('estate', whereIn: estates.take(30).toList());
    return q.snapshots().map((s) => s.docs.map(Followup.fromDoc).toList()
      ..sort((a, b) => a.tenggat.compareTo(b.tenggat)));
  }

  static Stream<List<Followup>> followups({List<String>? estates, required DateTime from, DateTime? to}) {
    if (estates != null && estates.isEmpty) return Stream.value(const []);
    Query<Map<String, dynamic>> q = _fu;
    if (estates != null) q = q.where('estate', whereIn: estates.take(30).toList());
    q = q.where('tanggalTemuan', isGreaterThanOrEqualTo: Timestamp.fromDate(from));
    if (to != null) q = q.where('tanggalTemuan', isLessThan: Timestamp.fromDate(to));
    q = q.orderBy('tanggalTemuan', descending: true);
    return q.snapshots().map((s) => s.docs.map(Followup.fromDoc).toList());
  }

  static Future<List<Followup>> followupsOnce({List<String>? estates, required DateTime from, DateTime? to}) =>
      followups(estates: estates, from: from, to: to).first;

  static Future<void> completeFollowup(Followup f) => _fu.doc(f.id).update({
        'status': 'selesai',
        'tindakLanjut': f.tindakLanjut,
        'fotoSesudahId': f.fotoSesudahId,
        'fotoSesudahUrl': f.fotoSesudahUrl,
        'tanggalSelesai': Timestamp.fromDate(f.tanggalSelesai!),
        'tepatWaktu': f.tepatWaktu,
        'selesaiOleh': f.selesaiOleh,
      });

  static Future<void> reopenFollowup(String id) => _fu.doc(id).update({
        'status': 'terbuka',
        'tanggalSelesai': null,
        'tepatWaktu': null,
      });

  // ---------- User (Admin) ----------

  static Stream<List<AppUser>> users() => _users.snapshots().map(
      (s) => s.docs.map(AppUser.fromDoc).toList()..sort((a, b) => a.nama.compareTo(b.nama)));

  static Future<List<AppUser>> usersOnce() => users().first;

  /// Membuat akun Firebase Auth tanpa mengeluarkan Admin yang sedang login,
  /// memakai instance Firebase kedua.
  static Future<void> createUser(AppUser data, String password) async {
    final name = 'sikatt-admin-${DateTime.now().millisecondsSinceEpoch}';
    final app = await Firebase.initializeApp(name: name, options: DefaultFirebaseOptions.currentPlatform);
    try {
      final auth = FirebaseAuth.instanceFor(app: app);
      final cred = await auth.createUserWithEmailAndPassword(email: data.email.trim(), password: password);
      final uid = cred.user!.uid;
      await auth.signOut();
      final u = AppUser(
        uid: uid,
        nama: data.nama.toUpperCase(),
        email: data.email.trim(),
        role: data.role,
        estates: data.estates,
        afdelings: data.afdelings,
        aktif: true,
        wajibGantiPassword: true,
      );
      await _users.doc(uid).set({...u.toMap(), 'dibuat': FieldValue.serverTimestamp()});
    } finally {
      await app.delete();
    }
  }

  static Future<void> updateUser(AppUser u) => _users.doc(u.uid).update({
        'nama': u.nama.toUpperCase(),
        'role': u.role,
        'estates': u.estates,
        'afdelings': u.afdelings,
        'aktif': u.aktif,
      });

  static Future<void> sendReset(String email) =>
      FirebaseAuth.instance.sendPasswordResetEmail(email: email.trim());

  // ---------- Master (Admin) ----------

  static Future<void> saveEstates(List<EstateMaster> list) =>
      db.collection('master').doc('estates').set({'list': list.map((e) => e.toMap()).toList()});

  static Future<void> saveItems(List<CheckItem> list) =>
      db.collection('master').doc('items').set({'list': list.map((e) => e.toMap()).toList()});
}
