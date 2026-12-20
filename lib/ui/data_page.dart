import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../services/app_state.dart';
import '../services/repo.dart';
import 'common.dart';
import 'inspection_page.dart';

/// Filter periode + Estate + Afdeling yang dipakai di Data, Followup, dan Laporan.
class ScopeFilter {
  DateTime from;
  DateTime to; // eksklusif
  List<String> estates; // kosong = semua estate aktif
  List<String> afdelings; // kosong = semua
  ScopeFilter({required this.from, required this.to, this.estates = const [], this.afdelings = const []});

  factory ScopeFilter.thisMonth() {
    final n = DateTime.now();
    return ScopeFilter(from: DateTime(n.year, n.month, 1), to: DateTime(n.year, n.month + 1, 1));
  }

  List<String> effEstates(AppState s) => estates.isEmpty ? s.activeEstates : estates;

  /// Estate untuk query Firestore (null = tanpa filter, hanya Admin).
  List<String>? queryEstates(AppState s) => estates.isEmpty ? s.queryEstates : estates;

  bool match(AppState s, String estate, String afd) {
    if (!effEstates(s).contains(estate)) return false;
    if (afdelings.isNotEmpty) return afdelings.contains(afd);
    return s.activeAfdelings(estate).contains(afd);
  }
}

class ScopeFilterBar extends StatelessWidget {
  final ScopeFilter f;
  final VoidCallback onChanged;
  final bool showPeriod;
  const ScopeFilterBar({super.key, required this.f, required this.onChanged, this.showPeriod = true});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final afdOpts = <String>{for (final e in f.effEstates(s)) ...s.activeAfdelings(e)}.toList();
    return SectionCard(
      title: 'Filter',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (showPeriod) ...[
          const FieldLabel('Periode'),
          Row(children: [
            Expanded(child: _date(context, 'Dari', f.from, (d) => f.from = d)),
            const SizedBox(width: 8),
            Expanded(
                child: _date(context, 'Sampai', f.to.subtract(const Duration(days: 1)),
                    (d) => f.to = DateTime(d.year, d.month, d.day + 1))),
          ]),
        ],
        const FieldLabel('Estate (bisa lebih dari 1)'),
        ChipPicker(
          options: s.activeEstates,
          selected: f.estates,
          allLabel: 'Semua',
          onChanged: (v) {
            f.estates = v;
            f.afdelings = [];
            onChanged();
          },
        ),
        const FieldLabel('Afdeling'),
        ChipPicker(
          options: afdOpts,
          selected: f.afdelings,
          allLabel: 'Semua',
          onChanged: (v) {
            f.afdelings = v;
            onChanged();
          },
        ),
      ]),
    );
  }

  Widget _date(BuildContext context, String label, DateTime v, void Function(DateTime) set) => OutlinedButton(
        onPressed: () async {
          final d = await showDatePicker(context: context, initialDate: v, firstDate: DateTime(2024), lastDate: DateTime(2100));
          if (d != null) {
            set(d);
            onChanged();
          }
        },
        child: Text('$label: ${fmtTgl.format(v)}'),
      );
}

class DataPage extends StatefulWidget {
  const DataPage({super.key});
  @override
  State<DataPage> createState() => _DataPageState();
}

class _DataPageState extends State<DataPage> {
  final f = ScopeFilter.thisMonth();
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return StreamBuilder<List<Inspection>>(
      stream: Repo.inspections(estates: f.queryEstates(s), from: f.from, to: f.to),
      builder: (context, snap) {
        final list = (snap.data ?? [])
            .where((i) => f.match(s, i.estate, i.afdeling))
            .where((i) =>
                _q.isEmpty ||
                i.namaKK.contains(_q.toUpperCase()) ||
                i.nomorBarak.toUpperCase().contains(_q.toUpperCase()))
            .toList();
        return ListView(padding: const EdgeInsets.all(16), children: [
          ScopeFilterBar(f: f, onChanged: () => setState(() {})),
          const SizedBox(height: 12),
          TextField(
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Cari nama KK atau nomor barak'),
            onChanged: (v) => setState(() => _q = v.trim()),
          ),
          const SizedBox(height: 12),
          if (snap.hasError) QueryError(snap.error!),
          if (!snap.hasData && !snap.hasError) const Center(child: CircularProgressIndicator()),
          if (snap.hasData) Text('${list.length} rumah', style: const TextStyle(color: kMuted)),
          const SizedBox(height: 6),
          if (snap.hasData && list.isEmpty) const EmptyState('Tidak ada data pada filter ini.'),
          for (final i in list)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: ListTile(
                  title: Text(i.namaKK, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(
                      '${i.estate} · Afd ${i.afdeling} · ${i.nomorBarak}\n${fmtTgl.format(i.tanggal)} · ${i.petugasNama} · ${i.jumlahTemuan} temuan'),
                  isThreeLine: true,
                  trailing: ScoreBadge(i.totalBobotTemuan),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => InspectionDetailPage(inspection: i))),
                ),
              ),
            ),
        ]);
      },
    );
  }
}

class InspectionDetailPage extends StatelessWidget {
  final Inspection inspection;
  const InspectionDetailPage({super.key, required this.inspection});

  @override
  Widget build(BuildContext context) {
    final i = inspection;
    final u = context.read<AppState>().user!;
    final canEdit = i.canEditBy(u);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Inspeksi'),
        actions: [
          if (canEdit)
            IconButton(
              tooltip: 'Edit',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () async {
                final r = await Navigator.push(
                    context, MaterialPageRoute(builder: (_) => InspectionFormPage(existing: i)));
                if (r == true && context.mounted) Navigator.pop(context);
              },
            ),
          if (u.isAdmin)
            IconButton(
              tooltip: 'Hapus',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                if (!await confirm(context, 'Hapus inspeksi?', 'Data inspeksi dan temuannya akan dihapus permanen.', ok: 'Hapus')) {
                  return;
                }
                final ok = await runBusy(context, 'Menghapus...', () async {
                  await Repo.deleteInspection(i.id);
                  return true;
                });
                if (ok == true && context.mounted) Navigator.pop(context);
              },
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(padding: const EdgeInsets.all(16), children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(i.namaKK, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                      Text('${i.estate} · Afd ${i.afdeling} · Barak ${i.nomorBarak}'),
                      Text('${fmtTgl.format(i.tanggal)} · ${i.petugasNama}', style: const TextStyle(color: kMuted)),
                      if (i.lat != null)
                        Text('${i.lat!.toStringAsFixed(6)}, ${i.lng!.toStringAsFixed(6)}',
                            style: const TextStyle(color: kMuted, fontSize: 12)),
                      if (!canEdit && u.canInput && !u.isAdmin)
                        const Text('Edit hanya 2×24 jam setelah dikirim; selanjutnya oleh Admin.',
                            style: TextStyle(color: kMuted, fontSize: 11)),
                    ]),
                  ),
                  Column(children: [
                    Text('${i.totalBobotTemuan}',
                        style: TextStyle(fontSize: 36, fontWeight: FontWeight.w700, color: Skor.color(i.totalBobotTemuan))),
                    Text(Skor.label(i.totalBobotTemuan), style: const TextStyle(fontSize: 12, color: kMuted)),
                  ]),
                ]),
              ),
            ),
            const SizedBox(height: 12),
            SectionCard(title: 'Foto Tampak Depan', child: DriveImage(i.fotoDepanId, height: 220)),
            const SizedBox(height: 12),
            SectionCard(
              title: 'Hasil Pengecekan',
              child: Column(children: [
                for (var k = 0; k < i.jawaban.length; k++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Icon(i.jawaban[k].sesuai == false ? Icons.cancel : Icons.check_circle,
                            color: i.jawaban[k].sesuai == false ? kRed : kGreen, size: 20),
                        const SizedBox(width: 8),
                        Expanded(child: Text('${k + 1}. ${k < i.itemNames.length ? i.itemNames[k] : ''}')),
                        if (i.jawaban[k].sesuai == false && k < i.itemBobot.length) bobotPill(i.itemBobot[k]),
                      ]),
                      if (i.jawaban[k].sesuai == false && i.jawaban[k].fotoId != null)
                        Padding(
                          padding: const EdgeInsets.only(left: 28, top: 6),
                          child: DriveImage(i.jawaban[k].fotoId, height: 160),
                        ),
                    ]),
                  ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
