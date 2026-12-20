import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../services/app_state.dart';
import '../services/outbox.dart';
import '../services/photo.dart';
import '../services/repo.dart';
import '../services/script_api.dart';
import 'common.dart';

/// Tab Inspeksi: mulai inspeksi baru + antrian kirim.
class InspeksiTab extends StatefulWidget {
  const InspeksiTab({super.key});
  @override
  State<InspeksiTab> createState() => _InspeksiTabState();
}

class _InspeksiTabState extends State<InspeksiTab> {
  late Future<List<Map<String, dynamic>>> _q = Outbox.list();

  void _reload() => setState(() => _q = Outbox.list());

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(16), children: [
      FilledButton.icon(
        onPressed: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => const InspectionFormPage()));
          _reload();
        },
        icon: const Icon(Icons.add),
        label: const Text('Mulai Inspeksi Baru'),
      ),
      const SizedBox(height: 16),
      FutureBuilder<List<Map<String, dynamic>>>(
        future: _q,
        builder: (context, snap) {
          final list = snap.data ?? [];
          return SectionCard(
            title: 'Antrian belum terkirim (${list.length})',
            trailing: list.isEmpty
                ? null
                : TextButton(
                    onPressed: () async {
                      final n = await runBusy(context, 'Mengirim antrian...', Outbox.processAll);
                      if (n != null && context.mounted) showMsg(context, '$n inspeksi terkirim.');
                      _reload();
                    },
                    child: const Text('Kirim ulang'),
                  ),
            child: list.isEmpty
                ? const Text('Semua inspeksi sudah terkirim.', style: TextStyle(color: kMuted))
                : Column(children: [
                    for (final d in list)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('${d['ins']['namaKK']} · ${d['ins']['nomorBarak']}'),
                        subtitle: Text(
                          '${d['ins']['estate']} · Afd ${d['ins']['afdeling']}'
                          '${d['error'] != null ? '\nGagal: ${d['error']}' : ''}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: IconButton(
                          tooltip: 'Hapus dari antrian',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            if (await confirm(context, 'Hapus antrian?', 'Data inspeksi ini akan hilang dari HP.', ok: 'Hapus')) {
                              await Outbox.discard(d['id'] as String);
                              _reload();
                            }
                          },
                        ),
                      ),
                  ]),
          );
        },
      ),
      const SizedBox(height: 12),
      const Text(
        'Inspeksi disimpan di HP lalu dikirim otomatis. Bila tidak ada sinyal, data tetap aman di antrian dan bisa dikirim ulang.',
        style: TextStyle(fontSize: 12, color: kMuted),
      ),
    ]);
  }
}

/// Form inspeksi: Form Awal -> 18 item -> Hasil. Dipakai juga untuk edit ([existing]).
class InspectionFormPage extends StatefulWidget {
  final Inspection? existing;
  const InspectionFormPage({super.key, this.existing});
  @override
  State<InspectionFormPage> createState() => _InspectionFormPageState();
}

class _InspectionFormPageState extends State<InspectionFormPage> {
  int _step = 0;
  late DateTime _tgl;
  String? _estate;
  String? _afd;
  final _barak = TextEditingController();
  final _kk = TextEditingController();
  List<PhotoShot> _depan = [];
  late List<Answer> _ans;
  final Map<int, List<PhotoShot>> _itemShots = {};
  late List<CheckItem> _items;
  final _scroll = ScrollController();

  bool get _edit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final s = context.read<AppState>();
    final e = widget.existing;
    if (e != null) {
      _tgl = e.tanggal;
      _estate = e.estate;
      _afd = e.afdeling;
      _barak.text = e.nomorBarak;
      _kk.text = e.namaKK;
      _ans = e.jawaban.map((a) => a.copy()).toList();
      _items = [for (var i = 0; i < e.itemNames.length; i++) CheckItem(i + 1, e.itemNames[i], e.itemBobot[i])];
    } else {
      _tgl = DateTime.now();
      final est = s.activeEstates;
      _estate = est.length == 1 ? est.first : null;
      if (_estate != null) {
        final afds = s.activeAfdelings(_estate!);
        _afd = afds.length == 1 ? afds.first : null;
      }
      _items = s.items;
      _ans = List.generate(_items.length, (_) => Answer());
    }
  }

  int get _score {
    var t = 0;
    for (var i = 0; i < _ans.length; i++) {
      if (_ans[i].sesuai == false) t += _items[i].bobot;
    }
    return t;
  }

  String? _validateHeader() {
    if (_estate == null) return 'Pilih Estate.';
    if (_afd == null) return 'Pilih Afdeling.';
    if (_barak.text.trim().isEmpty) return 'Isi Nomor Barak.';
    if (_kk.text.trim().isEmpty) return 'Isi Nama Kepala Keluarga.';
    if (_depan.isEmpty && widget.existing?.fotoDepanId == null) return 'Ambil Foto Tampak Depan Rumah.';
    return null;
  }

  String? _validateItems() {
    for (var i = 0; i < _ans.length; i++) {
      if (_ans[i].sesuai == null) return 'Item ${i + 1} belum diisi.';
      if (_ans[i].sesuai == false && (_itemShots[i] ?? []).isEmpty && _ans[i].fotoId == null) {
        return 'Item ${i + 1} Tidak Sesuai wajib melampirkan foto.';
      }
    }
    return null;
  }

  void _next() {
    final err = _step == 0 ? _validateHeader() : (_step == 1 ? _validateItems() : null);
    if (err != null) return showMsg(context, err, error: true);
    setState(() => _step++);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _submit() async {
    final s = context.read<AppState>();
    final u = s.user!;
    final shots = _depan.where((x) => x.lat != null).toList();
    final ins = Inspection(
      id: widget.existing?.id ?? Repo.newId(),
      tanggal: _tgl,
      petugasUid: widget.existing?.petugasUid ?? u.uid,
      petugasNama: widget.existing?.petugasNama ?? (u.nama.isEmpty ? u.email : u.nama),
      estate: _estate!,
      afdeling: _afd!,
      nomorBarak: _barak.text.trim().toUpperCase(),
      namaKK: _kk.text.trim().toUpperCase(),
      fotoDepanId: widget.existing?.fotoDepanId,
      fotoDepanUrl: widget.existing?.fotoDepanUrl,
      lat: shots.isNotEmpty ? shots.first.lat : widget.existing?.lat,
      lng: shots.isNotEmpty ? shots.first.lng : widget.existing?.lng,
      jawaban: _ans,
      itemNames: _items.map((e) => e.name).toList(),
      itemBobot: _items.map((e) => e.bobot).toList(),
      dibuat: widget.existing?.dibuat ?? DateTime.now(),
    );
    final photos = <String, List<PhotoShot>>{
      if (_depan.isNotEmpty) 'depan': _depan,
      for (final e in _itemShots.entries)
        if (e.value.isNotEmpty && _ans[e.key].sesuai == false) 'item_${e.key + 1}': e.value,
    };
    for (var i = 0; i < _ans.length; i++) {
      if (_ans[i].sesuai != false) {
        _ans[i].fotoId = null;
        _ans[i].fotoUrl = null;
      }
    }

    if (_edit) {
      final ok = await runBusy(context, 'Menyimpan perubahan...', () async {
        final folder = Outbox.folderFor(ins);
        for (final e in photos.entries) {
          final jpg = await PhotoService.collage(e.value);
          final r = await ScriptApi.upload(jpg, folder: folder, name: '${ins.id}_${e.key}.jpg');
          if (e.key == 'depan') {
            ins.fotoDepanId = r.id;
            ins.fotoDepanUrl = r.url;
          } else {
            final idx = int.parse(e.key.split('_').last) - 1;
            ins.jawaban[idx]
              ..fotoId = r.id
              ..fotoUrl = r.url
              ..fotoGaleri = e.value.every((x) => x.fromGallery);
          }
        }
        await Repo.updateInspection(ins, scope: u.isAdmin ? null : s.accessEstates);
        return true;
      });
      if (ok == true && mounted) {
        showMsg(context, 'Perubahan tersimpan.');
        Navigator.pop(context, true);
      }
      return;
    }

    final sent = await runBusy(context, 'Mengirim inspeksi...', () => Outbox.submit(ins, photos));
    if (sent == null || !mounted) return;
    showMsg(context, sent ? 'Inspeksi terkirim.' : 'Belum terkirim (tidak ada sinyal?). Tersimpan di antrian.');
    Navigator.pop(context, true);
  }

  Future<bool> _confirmLeave() async =>
      _step == 0 && _barak.text.isEmpty && _kk.text.isEmpty && _depan.isEmpty
          ? true
          : await confirm(context, 'Keluar dari form?', 'Isian yang belum dikirim akan hilang.', ok: 'Keluar');

  @override
  Widget build(BuildContext context) {
    final titles = ['Form Awal', 'List Pengecekan', 'Hasil Inspeksi'];
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (_step > 0) return setState(() => _step--);
        if (await _confirmLeave() && mounted) Navigator.pop(context);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_edit ? 'Edit Inspeksi' : 'Inspeksi Baru', style: const TextStyle(fontSize: 17)),
            Text('Langkah ${_step + 1} dari 3 · ${titles[_step]}',
                style: const TextStyle(fontSize: 12, color: Color(0xFF99F6E4))),
          ]),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(controller: _scroll, padding: const EdgeInsets.all(16), children: [
              if (_step == 0) ..._header(),
              if (_step == 1) ..._checklist(),
              if (_step == 2) ..._result(),
            ]),
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Row(children: [
              Expanded(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Total bobot temuan', style: TextStyle(fontSize: 12, color: kMuted)),
                  Text('$_score / 40',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Skor.color(_score))),
                ]),
              ),
              if (_step > 0)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: OutlinedButton(onPressed: () => setState(() => _step--), child: const Text('Kembali')),
                ),
              FilledButton(
                onPressed: _step < 2 ? _next : _submit,
                child: Text(_step < 2 ? 'Lanjut' : (_edit ? 'Simpan' : 'Kirim')),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  List<Widget> _header() {
    final s = context.read<AppState>();
    final u = s.user!;
    final estates = _edit ? s.accessEstates : s.activeEstates;
    final afds = _estate == null ? <String>[] : (_edit ? s.accessAfdelings(_estate!) : s.activeAfdelings(_estate!));
    return [
      SectionCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const FieldLabel('Nama Petugas Pemeriksa'),
          InputDecorator(
            decoration: const InputDecoration(fillColor: Color(0xFFF5F7FA)),
            child: Text(widget.existing?.petugasNama ?? (u.nama.isEmpty ? u.email : u.nama)),
          ),
          const FieldLabel('Tanggal Pemeriksaan'),
          OutlinedButton.icon(
            onPressed: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: _tgl,
                firstDate: DateTime(2024),
                lastDate: DateTime.now(),
              );
              if (d != null) setState(() => _tgl = DateTime(d.year, d.month, d.day, _tgl.hour, _tgl.minute));
            },
            icon: const Icon(Icons.event),
            label: Text(fmtTgl.format(_tgl)),
          ),
          const FieldLabel('Estate'),
          ChipPicker(
            options: estates,
            selected: _estate == null ? [] : [_estate!],
            multi: false,
            onChanged: (v) => setState(() {
              _estate = v.first;
              final a = _edit ? s.accessAfdelings(_estate!) : s.activeAfdelings(_estate!);
              _afd = a.length == 1 ? a.first : null;
            }),
          ),
          if (_estate != null) ...[
            const FieldLabel('Afdeling'),
            ChipPicker(
              options: afds,
              selected: _afd == null ? [] : [_afd!],
              multi: false,
              onChanged: (v) => setState(() => _afd = v.first),
            ),
          ],
          const FieldLabel('Nomor Barak'),
          TextField(controller: _barak, decoration: const InputDecoration(hintText: 'cth. B-12/03')),
          const FieldLabel('Nama Kepala Keluarga'),
          TextField(
            controller: _kk,
            textCapitalization: TextCapitalization.characters,
            inputFormatters: [UpperCaseFormatter()],
            decoration: const InputDecoration(hintText: 'HURUF KAPITAL'),
          ),
          const FieldLabel('Foto Tampak Depan Rumah'),
          PhotoPicker(
            shots: _depan,
            existingId: widget.existing?.fotoDepanId,
            onChanged: (v) => setState(() => _depan = v),
          ),
        ]),
      ),
    ];
  }

  List<Widget> _checklist() {
    final done = _ans.where((a) => a.sesuai != null).length;
    return [
      Text('$done/${_items.length} terisi',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: kTeal)),
      const SizedBox(height: 8),
      for (var i = 0; i < _items.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(
                      width: 24,
                      child: Text('${i + 1}', style: const TextStyle(fontWeight: FontWeight.w700, color: kMuted))),
                  Expanded(child: Text(_items[i].name)),
                  const SizedBox(width: 6),
                  bobotPill(_items[i].bobot),
                ]),
                const SizedBox(height: 10),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: true, label: Text('Sesuai'), icon: Icon(Icons.check)),
                    ButtonSegment(value: false, label: Text('Tidak Sesuai'), icon: Icon(Icons.close)),
                  ],
                  emptySelectionAllowed: true,
                  selected: _ans[i].sesuai == null ? <bool>{} : {_ans[i].sesuai!},
                  onSelectionChanged: (v) => setState(() => _ans[i].sesuai = v.isEmpty ? null : v.first),
                  style: ButtonStyle(
                    backgroundColor: WidgetStateProperty.resolveWith((st) {
                      if (!st.contains(WidgetState.selected)) return null;
                      return _ans[i].sesuai == false ? const Color(0xFFFEE4E2) : const Color(0xFFD1FADF);
                    }),
                  ),
                ),
                if (_ans[i].sesuai == false) ...[
                  const SizedBox(height: 10),
                  Text('Foto wajib · Batas tindak lanjut: ${Batas.label(_items[i].bobot)}',
                      style: const TextStyle(fontSize: 12, color: kRed, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  PhotoPicker(
                    shots: _itemShots[i] ?? [],
                    existingId: _ans[i].fotoId,
                    onChanged: (v) => setState(() => _itemShots[i] = v),
                  ),
                ],
              ]),
            ),
          ),
        ),
    ];
  }

  List<Widget> _result() {
    final temuan = [for (var i = 0; i < _ans.length; i++) if (_ans[i].sesuai == false) i];
    return [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            const Text('Total Bobot Temuan', style: TextStyle(color: kMuted)),
            Text('$_score',
                style: TextStyle(fontSize: 56, fontWeight: FontWeight.w700, color: Skor.color(_score))),
            Text('dari maks. 40 · ${temuan.length} item tidak sesuai · ${Skor.label(_score)}',
                style: const TextStyle(color: kMuted)),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      SectionCard(
        title: 'Rumah',
        child: Text('${_kk.text.toUpperCase()} · ${_barak.text.toUpperCase()}\n$_estate · Afd $_afd · ${fmtTgl.format(_tgl)}'),
      ),
      const SizedBox(height: 12),
      SectionCard(
        title: temuan.isEmpty ? 'Tidak ada temuan' : 'Temuan masuk ke Followup',
        child: temuan.isEmpty
            ? const Text('Rumah bersih dan sehat.', style: TextStyle(color: kGreen, fontWeight: FontWeight.w600))
            : Column(children: [
                for (final i in temuan)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text('${i + 1}. ${_items[i].name}'),
                    trailing: Text(Batas.label(_items[i].bobot), style: const TextStyle(fontSize: 12, color: kRed)),
                  ),
              ]),
      ),
      const SizedBox(height: 8),
      const Text('Data dikirim ke server; foto ke Google Drive.', style: TextStyle(fontSize: 12, color: kMuted)),
    ];
  }
}
