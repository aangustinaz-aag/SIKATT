import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../services/app_state.dart';
import '../services/photo.dart';
import '../services/repo.dart';
import '../services/script_api.dart';
import 'common.dart';
import 'data_page.dart';

class FollowupPage extends StatefulWidget {
  const FollowupPage({super.key});
  @override
  State<FollowupPage> createState() => _FollowupPageState();
}

class _FollowupPageState extends State<FollowupPage> {
  String _tab = 'open';
  late final ScopeFilter f = () {
    final n = DateTime.now();
    return ScopeFilter(from: DateTime(n.year, n.month - 2, 1), to: DateTime(n.year, n.month + 1, 1));
  }();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final stream = _tab == 'open'
        ? Repo.openFollowups(estates: f.queryEstates(s))
        : Repo.followups(estates: f.queryEstates(s), from: f.from, to: f.to);
    return StreamBuilder<List<Followup>>(
      stream: stream,
      builder: (context, snap) {
        var list = (snap.data ?? []).where((x) => f.match(s, x.estate, x.afdeling)).toList();
        if (_tab == 'done') list = list.where((x) => !x.isOpen).toList();
        if (_tab == 'open') {
          list.sort((a, b) {
            int rank(Followup x) => x.isLate ? 0 : (x.needsReminder ? 1 : 2);
            final r = rank(a).compareTo(rank(b));
            return r != 0 ? r : a.tenggat.compareTo(b.tenggat);
          });
        }
        return ListView(padding: const EdgeInsets.all(16), children: [
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'open', label: Text('Terbuka')),
              ButtonSegment(value: 'done', label: Text('Selesai')),
              ButtonSegment(value: 'all', label: Text('Semua')),
            ],
            selected: {_tab},
            onSelectionChanged: (v) => setState(() => _tab = v.first),
          ),
          const SizedBox(height: 12),
          ScopeFilterBar(f: f, showPeriod: _tab != 'open', onChanged: () => setState(() {})),
          const SizedBox(height: 12),
          if (snap.hasError) QueryError(snap.error!),
          if (!snap.hasData && !snap.hasError) const Center(child: CircularProgressIndicator()),
          if (snap.hasData && list.isEmpty) const EmptyState('Tidak ada temuan.', icon: Icons.task_alt),
          for (final x in list)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => FollowupDetailPage(f: x))),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        followupPill(x),
                        const SizedBox(width: 8),
                        Text('Bobot ${x.bobot} · ${fmtTgl.format(x.tanggalTemuan)}',
                            style: const TextStyle(fontSize: 11, color: kMuted)),
                      ]),
                      const SizedBox(height: 6),
                      Text('${x.itemNo}. ${x.namaItem}', style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text('${x.estate} · Afd ${x.afdeling} · ${x.nomorBarak} · ${x.namaKK}',
                          style: const TextStyle(fontSize: 12, color: kMuted)),
                    ]),
                  ),
                ),
              ),
            ),
        ]);
      },
    );
  }
}

class FollowupDetailPage extends StatefulWidget {
  final Followup f;
  const FollowupDetailPage({super.key, required this.f});
  @override
  State<FollowupDetailPage> createState() => _FollowupDetailPageState();
}

class _FollowupDetailPageState extends State<FollowupDetailPage> {
  final _note = TextEditingController();
  List<PhotoShot> _after = [];

  Future<void> _save() async {
    final x = widget.f;
    if (_note.text.trim().isEmpty) return showMsg(context, 'Isi keterangan tindak lanjut.', error: true);
    if (_after.isEmpty) return showMsg(context, 'Lampirkan foto sesudah perbaikan.', error: true);
    final u = context.read<AppState>().user!;
    final ok = await runBusy(context, 'Menyimpan tindak lanjut...', () async {
      final jpg = await PhotoService.collage(_after);
      final folder = '${x.estate}/${x.afdeling.replaceAll('/', '-')}/followup';
      final r = await ScriptApi.upload(jpg, folder: folder, name: '${x.id}_sesudah.jpg');
      x
        ..tindakLanjut = _note.text.trim()
        ..fotoSesudahId = r.id
        ..fotoSesudahUrl = r.url
        ..tanggalSelesai = DateTime.now()
        ..selesaiOleh = u.nama.isEmpty ? u.email : u.nama;
      await Repo.completeFollowup(x);
      return true;
    });
    if (ok == true && mounted) {
      showMsg(context, 'Temuan ditandai selesai.');
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final x = widget.f;
    final u = context.read<AppState>().user!;
    return Scaffold(
      appBar: AppBar(title: const Text('Tindak Lanjut Temuan')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(padding: const EdgeInsets.all(16), children: [
            SectionCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [followupPill(x), const SizedBox(width: 8), bobotPill(x.bobot)]),
                const SizedBox(height: 8),
                Text('${x.itemNo}. ${x.namaItem}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text('${x.estate} · Afd ${x.afdeling} · Barak ${x.nomorBarak}\n${x.namaKK}'),
                Text(
                    'Ditemukan ${fmtTgl.format(x.tanggalTemuan)} oleh ${x.petugasNama}\n'
                    'Batas: ${Batas.label(x.bobot)}${x.bobot > 1 ? ' (s.d. ${fmtTglJam.format(x.tenggat)})' : ''}',
                    style: const TextStyle(color: kMuted, fontSize: 12)),
              ]),
            ),
            const SizedBox(height: 12),
            SectionCard(title: 'Foto temuan', child: DriveImage(x.temuanFotoId, height: 200)),
            const SizedBox(height: 12),
            if (!x.isOpen)
              SectionCard(
                title: 'Tindak lanjut',
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(x.tindakLanjut ?? '-'),
                  const SizedBox(height: 6),
                  Text('Selesai ${x.tanggalSelesai == null ? '-' : fmtTglJam.format(x.tanggalSelesai!)} oleh ${x.selesaiOleh ?? '-'}',
                      style: const TextStyle(color: kMuted, fontSize: 12)),
                  const SizedBox(height: 8),
                  DriveImage(x.fotoSesudahId, height: 200),
                  if (u.isAdmin) ...[
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () async {
                        final ok = await runBusy(context, 'Membuka kembali...', () async {
                          await Repo.reopenFollowup(x.id);
                          return true;
                        });
                        if (ok == true && context.mounted) Navigator.pop(context);
                      },
                      child: const Text('Buka kembali temuan'),
                    ),
                  ],
                ]),
              )
            else if (u.canInput)
              SectionCard(
                title: 'Update tindak lanjut',
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  TextField(
                    controller: _note,
                    maxLines: 3,
                    decoration: const InputDecoration(hintText: 'Apa yang sudah diperbaiki?'),
                  ),
                  const FieldLabel('Foto sesudah perbaikan'),
                  PhotoPicker(shots: _after, onChanged: (v) => setState(() => _after = v)),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: _save, child: const Text('Tandai Selesai')),
                ]),
              )
            else
              const Text('Menunggu tindak lanjut.', style: TextStyle(color: kMuted)),
          ]),
        ),
      ),
    );
  }
}

