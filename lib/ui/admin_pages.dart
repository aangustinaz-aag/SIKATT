import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../services/app_state.dart';
import '../services/repo.dart';
import 'common.dart';

class UsersPage extends StatelessWidget {
  final bool embedded;
  const UsersPage({super.key, this.embedded = false});

  @override
  Widget build(BuildContext context) {
    final body = StreamBuilder<List<AppUser>>(
      stream: Repo.users(),
      builder: (context, snap) {
        if (snap.hasError) return Padding(padding: const EdgeInsets.all(16), child: QueryError(snap.error!));
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final list = snap.data!;
        return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 88), children: [
          Text('${list.length} user', style: const TextStyle(color: kMuted)),
          const SizedBox(height: 8),
          for (final u in list)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: u.aktif ? const Color(0xFFCCFBF1) : const Color(0xFFE4E7EB),
                    child: Text(u.nama.isEmpty ? '?' : u.nama[0], style: const TextStyle(color: kDark)),
                  ),
                  title: Text(u.nama.isEmpty ? u.email : u.nama),
                  subtitle: Text(
                      '${u.email}\n${Role.label(u.role)} · ${u.isAdmin ? 'Semua Estate' : u.estates.join(', ')}'
                      '${u.aktif ? '' : ' · NONAKTIF'}'),
                  isThreeLine: true,
                  onTap: () => showDialog(context: context, builder: (_) => UserDialog(existing: u)),
                ),
              ),
            ),
        ]);
      },
    );
    final fab = FloatingActionButton.extended(
      onPressed: () => showDialog(context: context, builder: (_) => const UserDialog()),
      icon: const Icon(Icons.person_add_alt),
      label: const Text('User'),
    );
    if (embedded) return Scaffold(body: body, floatingActionButton: fab);
    return Scaffold(appBar: AppBar(title: const Text('Kelola User')), body: body, floatingActionButton: fab);
  }
}

class UserDialog extends StatefulWidget {
  final AppUser? existing;
  const UserDialog({super.key, this.existing});
  @override
  State<UserDialog> createState() => _UserDialogState();
}

class _UserDialogState extends State<UserDialog> {
  final _nama = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  String _role = Role.penilai;
  List<String> _est = [];
  List<String> _afd = [];
  bool _aktif = true;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _nama.text = e.nama;
      _email.text = e.email;
      _role = e.role;
      _est = [...e.estates];
      _afd = [...e.afdelings];
      _aktif = e.aktif;
    }
  }

  Future<void> _save() async {
    final s = context.read<AppState>();
    if (_nama.text.trim().isEmpty || _email.text.trim().isEmpty) {
      return showMsg(context, 'Nama dan email wajib diisi.', error: true);
    }
    if (_role != Role.admin && _est.isEmpty) return showMsg(context, 'Pilih minimal 1 Estate.', error: true);
    final est = _role == Role.admin ? s.estates.map((e) => e.kode).toList() : _est;
    final data = AppUser(
      uid: widget.existing?.uid ?? '',
      nama: _nama.text.trim(),
      email: _email.text.trim(),
      role: _role,
      estates: est,
      afdelings: _role == Role.admin ? [] : _afd,
      aktif: _aktif,
    );
    if (widget.existing == null) {
      if (_pass.text.length < 6) return showMsg(context, 'Password awal minimal 6 karakter.', error: true);
      final ok = await runBusy(context, 'Membuat akun...', () async {
        await Repo.createUser(data, _pass.text);
        return true;
      });
      if (ok == true && mounted) {
        Navigator.pop(context);
        showMsg(context, 'User dibuat. Beritahu email & password awal ke ${data.nama}.');
      }
    } else {
      final ok = await runBusy(context, 'Menyimpan...', () async {
        await Repo.updateUser(data);
        return true;
      });
      if (ok == true && mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final isNew = widget.existing == null;
    final afdOpts = <String>{for (final e in _est) ...s.afdelingsOf(e)}.toList();
    return AlertDialog(
      title: Text(isNew ? 'Tambah User' : 'Ubah User'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: _nama,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [UpperCaseFormatter()],
              decoration: const InputDecoration(labelText: 'Nama'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _email,
              enabled: isNew,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email'),
            ),
            if (isNew) ...[
              const SizedBox(height: 10),
              TextField(controller: _pass, decoration: const InputDecoration(labelText: 'Password awal (min. 6)')),
            ],
            const FieldLabel('Role'),
            SegmentedButton<String>(
              segments: [for (final r in Role.all) ButtonSegment(value: r, label: Text(Role.label(r)))],
              selected: {_role},
              onSelectionChanged: (v) => setState(() => _role = v.first),
            ),
            if (_role == Role.admin)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('Admin otomatis mendapat akses ke semua Estate dan Afdeling.',
                    style: TextStyle(fontSize: 12, color: kMuted)),
              )
            else ...[
              const FieldLabel('Akses Estate (bisa lebih dari 1)'),
              ChipPicker(
                options: s.estates.map((e) => e.kode).toList(),
                selected: _est,
                onChanged: (v) => setState(() {
                  _est = v;
                  _afd = _afd.where({for (final e in v) ...s.afdelingsOf(e)}.contains).toList();
                }),
              ),
              if (afdOpts.isNotEmpty) ...[
                const FieldLabel('Akses Afdeling (kosong = semua di Estate terpilih)'),
                ChipPicker(options: afdOpts, selected: _afd, allLabel: 'Semua', onChanged: (v) => setState(() => _afd = v)),
              ],
            ],
            if (!isNew) ...[
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Akun aktif'),
                value: _aktif,
                onChanged: (v) => setState(() => _aktif = v),
              ),
              TextButton.icon(
                onPressed: () async {
                  final ok = await runBusy(context, 'Mengirim email reset...', () async {
                    await Repo.sendReset(_email.text);
                    return true;
                  });
                  if (ok == true && context.mounted) showMsg(context, 'Email reset password dikirim.');
                },
                icon: const Icon(Icons.lock_reset),
                label: const Text('Kirim email reset password'),
              ),
            ],
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')),
        FilledButton(onPressed: _save, child: const Text('Simpan')),
      ],
    );
  }
}

class MasterPage extends StatefulWidget {
  final bool embedded;
  const MasterPage({super.key, this.embedded = false});
  @override
  State<MasterPage> createState() => _MasterPageState();
}

class _MasterPageState extends State<MasterPage> {
  Future<void> _editEstate(EstateMaster? e) async {
    final s = context.read<AppState>();
    final kode = TextEditingController(text: e?.kode ?? '');
    final afd = TextEditingController(text: e?.afdelings.join(', ') ?? '');
    final r = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(e == null ? 'Tambah Estate' : 'Ubah Estate ${e.kode}'),
        content: SizedBox(
          width: 420,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: kode, enabled: e == null, decoration: const InputDecoration(labelText: 'Kode Estate')),
            const SizedBox(height: 10),
            TextField(
              controller: afd,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Afdeling (pisahkan dengan koma)'),
            ),
          ]),
        ),
        actions: [
          if (e != null)
            TextButton(
              onPressed: () async {
                if (await confirm(c, 'Hapus Estate?', 'Estate ${e.kode} dihapus dari daftar pilihan. Data inspeksi lama tetap ada.',
                    ok: 'Hapus')) {
                  await Repo.saveEstates(s.estates.where((x) => x.kode != e.kode).toList());
                  if (c.mounted) Navigator.pop(c, false);
                }
              },
              child: const Text('Hapus', style: TextStyle(color: kRed)),
            ),
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Simpan')),
        ],
      ),
    );
    if (r != true) return;
    final k = kode.text.trim().toUpperCase();
    final afds = afd.text.split(',').map((x) => x.trim()).where((x) => x.isNotEmpty).toList();
    if (k.isEmpty || afds.isEmpty) return showMsg(context, 'Kode dan Afdeling wajib diisi.', error: true);
    final list = [...s.estates];
    final i = list.indexWhere((x) => x.kode == k);
    final n = EstateMaster(k, afds, e?.rayon ?? const {});
    if (i >= 0) {
      list[i] = n;
    } else {
      list.add(n);
    }
    await runBusy(context, 'Menyimpan...', () async {
      await Repo.saveEstates(list);
      return true;
    });
  }

  Future<void> _editItem(CheckItem it) async {
    final s = context.read<AppState>();
    final name = TextEditingController(text: it.name);
    var bobot = it.bobot;
    final r = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text('Item ${it.no}'),
          content: SizedBox(
            width: 420,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: name, maxLines: 2, decoration: const InputDecoration(labelText: 'Item penilaian')),
              const SizedBox(height: 10),
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 1, label: Text('Bobot 1')),
                  ButtonSegment(value: 2, label: Text('Bobot 2')),
                  ButtonSegment(value: 3, label: Text('Bobot 3')),
                ],
                selected: {bobot},
                onSelectionChanged: (v) => set(() => bobot = v.first),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Simpan')),
          ],
        ),
      ),
    );
    if (r != true) return;
    final list = s.items.map((x) => x.no == it.no ? CheckItem(it.no, name.text.trim(), bobot) : x).toList();
    await runBusy(context, 'Menyimpan...', () async {
      await Repo.saveItems(list);
      return true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final body = ListView(padding: const EdgeInsets.all(16), children: [
      SectionCard(
        title: 'Estate & Afdeling',
        trailing: TextButton.icon(onPressed: () => _editEstate(null), icon: const Icon(Icons.add), label: const Text('Estate')),
        child: Column(children: [
          for (final e in s.estates)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(e.kode, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('Afdeling: ${e.afdelings.join(', ')}'),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () => _editEstate(e),
            ),
        ]),
      ),
      const SizedBox(height: 12),
      SectionCard(
        title: 'Item penilaian (${s.items.length})',
        child: Column(children: [
          const Text('Perubahan item berlaku untuk inspeksi baru. Inspeksi lama tetap memakai item saat dinilai.',
              style: TextStyle(fontSize: 12, color: kMuted)),
          for (final it in s.items)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Text('${it.no}', style: const TextStyle(fontWeight: FontWeight.w700)),
              title: Text(it.name),
              trailing: bobotPill(it.bobot),
              onTap: () => _editItem(it),
            ),
        ]),
      ),
    ]);
    if (widget.embedded) return body;
    return Scaffold(appBar: AppBar(title: const Text('Data Master')), body: body);
  }
}
