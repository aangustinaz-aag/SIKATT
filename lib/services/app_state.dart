import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../data/master_default.dart';
import '../models.dart';

/// Status login, profil user, dan Data Master.
class AppState extends ChangeNotifier {
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;

  User? authUser;
  AppUser? user;
  bool loading = true;
  String? profileError;
  List<CheckItem> items = defaultItems;
  List<EstateMaster> estates = defaultEstates;

  StreamSubscription? _authSub, _userSub, _itemsSub, _estSub;

  AppState() {
    _authSub = _auth.authStateChanges().listen(_onAuth);
  }

  void _onAuth(User? u) {
    authUser = u;
    _userSub?.cancel();
    _itemsSub?.cancel();
    _estSub?.cancel();
    user = null;
    profileError = null;
    if (u == null) {
      loading = false;
      notifyListeners();
      return;
    }
    loading = true;
    notifyListeners();
    _userSub = _db.collection('users').doc(u.uid).snapshots().listen((d) {
      if (!d.exists) {
        profileError = 'Profil user belum dibuat. Hubungi Admin.';
        user = null;
      } else {
        user = AppUser.fromDoc(d);
        profileError = user!.aktif ? null : 'Akun Anda dinonaktifkan. Hubungi Admin.';
        _listenMaster();
      }
      loading = false;
      notifyListeners();
    }, onError: (e) {
      profileError = 'Gagal memuat profil: $e';
      loading = false;
      notifyListeners();
    });
  }

  void _listenMaster() {
    if (_itemsSub != null) return;
    final m = _db.collection('master');
    _itemsSub = m.doc('items').snapshots().listen((d) {
      final list = (d.data()?['list'] as List?) ?? [];
      if (list.isNotEmpty) {
        items = list.map((e) => CheckItem.fromMap(e as Map)).toList()..sort((a, b) => a.no.compareTo(b.no));
        notifyListeners();
      } else if (user?.isAdmin == true) {
        m.doc('items').set({'list': defaultItems.map((e) => e.toMap()).toList()});
      }
    }, onError: (_) {});
    _estSub = m.doc('estates').snapshots().listen((d) {
      final list = (d.data()?['list'] as List?) ?? [];
      if (list.isNotEmpty) {
        estates = list.map((e) => EstateMaster.fromMap(e as Map)).toList();
        notifyListeners();
      } else if (user?.isAdmin == true) {
        m.doc('estates').set({'list': defaultEstates.map((e) => e.toMap()).toList()});
      }
    }, onError: (_) {});
  }

  // ---------- Hak akses & pilihan ----------

  /// Estate yang boleh diakses user.
  List<String> get accessEstates {
    final u = user;
    if (u == null) return [];
    if (u.isAdmin) return estates.map((e) => e.kode).toList();
    final all = estates.map((e) => e.kode).toSet();
    return u.estates.where(all.contains).toList();
  }

  /// Estate aktif sesuai Pengaturan (kosong = semua akses).
  List<String> get activeEstates {
    final acc = accessEstates;
    final pick = (user?.pilihEstates ?? []).where(acc.contains).toList();
    return pick.isEmpty ? acc : pick;
  }

  /// null = tanpa filter estate di query (hanya Admin dengan semua estate aktif).
  List<String>? get queryEstates {
    final u = user;
    if (u == null) return const [];
    if (u.isAdmin && activeEstates.length == estates.length) return null;
    return activeEstates;
  }

  List<String> afdelingsOf(String estate) =>
      estates.firstWhere((e) => e.kode == estate, orElse: () => EstateMaster(estate, const [])).afdelings;

  /// Afdeling yang boleh diakses user untuk estate tsb.
  List<String> accessAfdelings(String estate) {
    final all = afdelingsOf(estate);
    final u = user;
    if (u == null || u.isAdmin || u.afdelings.isEmpty) return all;
    final lim = all.where(u.afdelings.contains).toList();
    return lim.isEmpty ? all : lim;
  }

  /// Afdeling aktif sesuai Pengaturan untuk estate tsb.
  List<String> activeAfdelings(String estate) {
    final acc = accessAfdelings(estate);
    final pick = (user?.pilihAfdelings ?? []).where(acc.contains).toList();
    return pick.isEmpty ? acc : pick;
  }

  bool inScope(String estate, String afdeling) =>
      activeEstates.contains(estate) && activeAfdelings(estate).contains(afdeling);

  Future<void> updateMyPrefs({String? nama, List<String>? estates, List<String>? afdelings}) async {
    final u = user;
    if (u == null) return;
    await _db.collection('users').doc(u.uid).update({
      if (nama != null) 'nama': nama.toUpperCase(),
      if (estates != null) 'pilihEstates': estates,
      if (afdelings != null) 'pilihAfdelings': afdelings,
    });
  }

  Future<void> clearMustChange(String uid) =>
      _db.collection('users').doc(uid).update({'wajibGantiPassword': false});

  Future<void> signOut() => _auth.signOut();

  @override
  void dispose() {
    _authSub?.cancel();
    _userSub?.cancel();
    _itemsSub?.cancel();
    _estSub?.cancel();
    super.dispose();
  }
}
