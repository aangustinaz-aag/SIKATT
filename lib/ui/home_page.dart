import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../services/app_state.dart';
import '../services/notif.dart';
import '../services/outbox.dart';
import '../services/repo.dart';
import 'common.dart';
import 'data_page.dart';
import 'shell.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final now = DateTime.now();
    final from = DateTime(now.year, now.month - 5, 1);
    return StreamBuilder<List<Inspection>>(
      stream: Repo.inspections(estates: s.queryEstates, from: from),
      builder: (context, insSnap) => StreamBuilder<List<Followup>>(
        stream: Repo.openFollowups(estates: s.queryEstates),
        builder: (context, fuSnap) {
          if (insSnap.hasError) return ListView(padding: const EdgeInsets.all(16), children: [QueryError(insSnap.error!)]);
          if (!insSnap.hasData) return const Center(child: CircularProgressIndicator());
          final ins = insSnap.data!.where((i) => s.inScope(i.estate, i.afdeling)).toList();
          final open = (fuSnap.data ?? []).where((f) => s.inScope(f.estate, f.afdeling)).toList();
          return _Dashboard(ins: ins, open: open, now: now);
        },
      ),
    );
  }
}

class _Dashboard extends StatefulWidget {
  final List<Inspection> ins;
  final List<Followup> open;
  final DateTime now;
  const _Dashboard({required this.ins, required this.open, required this.now});
  @override
  State<_Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<_Dashboard> {
  @override
  void didUpdateWidget(covariant _Dashboard old) {
    super.didUpdateWidget(old);
    _notify();
  }

  @override
  void initState() {
    super.initState();
    _notify();
  }

  void _notify() {
    if (kIsWeb) return;
    final o = widget.open;
    Notif.summary(
      late: o.where((f) => f.isLate).length,
      soon: o.where((f) => f.isDueSoon).length,
      reminder: o.where((f) => f.bobot == 1 && f.needsReminder).length,
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final now = widget.now;
    final ins = widget.ins;
    final open = widget.open;
    final thisMonth = ins.where((i) => i.tanggal.year == now.year && i.tanggal.month == now.month).toList();
    double avg(List<Inspection> l) => l.isEmpty ? 0 : l.map((e) => e.totalBobotTemuan).reduce((a, b) => a + b) / l.length;
    final late = open.where((f) => f.isLate).length;

    // Rata-rata per afdeling (bulan ini; bila kosong, 6 bulan terakhir)
    final basis = thisMonth.isEmpty ? ins : thisMonth;
    final byAfd = <String, List<Inspection>>{};
    for (final i in basis) {
      byAfd.putIfAbsent('${i.estate} · ${i.afdeling}', () => []).add(i);
    }
    final afdRows = byAfd.entries.map((e) => MapEntry(e.key, avg(e.value))).toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    // Tren 6 bulan
    final months = List.generate(6, (k) => DateTime(now.year, now.month - 5 + k, 1));
    final trend = months.map((m) {
      final l = ins.where((i) => i.tanggal.year == m.year && i.tanggal.month == m.month).toList();
      return (m, l.length, avg(l));
    }).toList();
    final maxAvg = [...afdRows.map((e) => e.value), ...trend.map((t) => t.$3), 1.0].reduce((a, b) => a > b ? a : b);
    final f1 = NumberFormat('0.0', 'id');

    final wide = MediaQuery.sizeOf(context).width >= 900;
    return RefreshIndicator(
      onRefresh: () async => Outbox.processAll(),
      child: ListView(padding: const EdgeInsets.all(16), children: [
        if (!kIsWeb)
          ValueListenableBuilder<int>(
            valueListenable: Outbox.pending,
            builder: (_, n, __) => n == 0
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Card(
                      color: const Color(0xFFFFFAEB),
                      child: ListTile(
                        leading: const Icon(Icons.cloud_upload_outlined, color: kOrange),
                        title: Text('$n inspeksi belum terkirim'),
                        subtitle: const Text('Tersimpan di HP. Ketuk untuk kirim ulang.'),
                        onTap: () async {
                          final ok = await runBusy(context, 'Mengirim antrian...', Outbox.processAll);
                          if (ok != null && context.mounted) showMsg(context, '$ok inspeksi terkirim.');
                        },
                      ),
                    ),
                  ),
          ),
        if (late > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Card(
              color: const Color(0xFFFEF3F2),
              child: ListTile(
                leading: const Icon(Icons.warning_amber_rounded, color: kRed),
                title: Text('$late temuan melewati batas waktu',
                    style: const TextStyle(color: kRed, fontWeight: FontWeight.w700)),
                subtitle: const Text('Ketuk untuk tindak lanjut.'),
                onTap: () => Shell.goTo(context, 'Followup'),
              ),
            ),
          ),
        GridView.count(
          crossAxisCount: wide ? 4 : 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: wide ? 2.2 : 1.05,
          children: [
            StatCard('${thisMonth.length}', 'Rumah dinilai bulan ini'),
            StatCard('${open.length}', 'Temuan terbuka', color: kOrange),
            StatCard(f1.format(avg(thisMonth)), 'Rata-rata bobot temuan bulan ini',
                color: Skor.color(avg(thisMonth).round())),
            if (wide) StatCard('$late', 'Temuan lewat batas', color: kRed),
          ],
        ),
        const SizedBox(height: 12),
        if (!kIsWeb && s.user!.canInput)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: FilledButton.icon(
              onPressed: () => Shell.goTo(context, 'Inspeksi'),
              icon: const Icon(Icons.add),
              label: const Text('Inspeksi Baru'),
            ),
          ),
        Flex(
          direction: wide ? Axis.horizontal : Axis.vertical,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _wrap(wide, SectionCard(
              title: thisMonth.isEmpty ? 'Rata-rata bobot temuan per Afdeling (6 bulan)' : 'Rata-rata bobot temuan per Afdeling (bulan ini)',
              child: afdRows.isEmpty
                  ? const EmptyState('Belum ada data.')
                  : Column(children: [
                      for (final r in afdRows) _bar(r.key, r.value, maxAvg, f1.format(r.value)),
                      const SizedBox(height: 6),
                      const Text('Makin kecil makin baik (0 = tanpa temuan, maks. 40).',
                          style: TextStyle(fontSize: 11, color: kMuted)),
                    ]),
            )),
            const SizedBox(width: 12, height: 12),
            _wrap(wide, SectionCard(
              title: 'Tren 6 bulan',
              child: Column(children: [
                for (final t in trend)
                  _bar('${DateFormat('MMM yy').format(t.$1)} (${t.$2})', t.$3, maxAvg, f1.format(t.$3)),
                const SizedBox(height: 6),
                const Text('Angka dalam kurung = jumlah rumah dinilai.', style: TextStyle(fontSize: 11, color: kMuted)),
              ]),
            )),
          ],
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Inspeksi terakhir',
          child: ins.isEmpty
              ? const EmptyState('Belum ada inspeksi.')
              : Column(children: [
                  for (final i in ins.take(wide ? 10 : 5))
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(i.namaKK, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('${i.estate} · Afd ${i.afdeling} · ${i.nomorBarak} · ${fmtTgl.format(i.tanggal)}'),
                      trailing: ScoreBadge(i.totalBobotTemuan),
                      onTap: () => Navigator.push(
                          context, MaterialPageRoute(builder: (_) => InspectionDetailPage(inspection: i))),
                    ),
                ]),
        ),
      ]),
    );
  }

  Widget _wrap(bool wide, Widget w) => wide ? Expanded(child: w) : w;

  Widget _bar(String label, double v, double max, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          SizedBox(width: 110, child: Text(label, style: const TextStyle(fontSize: 12, color: kMuted))),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: LinearProgressIndicator(
                value: max == 0 ? 0 : v / max,
                minHeight: 10,
                backgroundColor: const Color(0xFFE4E7EB),
                color: kTeal,
              ),
            ),
          ),
          SizedBox(width: 40, child: Text(text, textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w600))),
        ]),
      );
}
