import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../services/app_state.dart';
import '../services/export_service.dart';
import '../services/repo.dart';
import '../services/saver.dart';
import 'common.dart';
import 'data_page.dart';

class ReportPage extends StatefulWidget {
  const ReportPage({super.key});
  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  final f = ScopeFilter.thisMonth();
  bool _onlyTS = false;

  Future<ReportData> _load(AppState s) async {
    final ins = await Repo.inspectionsOnce(estates: f.queryEstates(s), from: f.from, to: f.to);
    final fus = await Repo.followupsOnce(estates: f.queryEstates(s), from: f.from, to: f.to);
    final est = f.estates.isEmpty ? s.activeEstates : f.estates;
    return ReportData(
      ins: ins.where((i) => f.match(s, i.estate, i.afdeling)).toList(),
      fus: fus.where((x) => f.match(s, x.estate, x.afdeling)).toList(),
      onlyTS: _onlyTS,
      from: f.from,
      to: f.to,
      scopeLabel: 'Estate ${est.join(', ')}${f.afdelings.isEmpty ? '' : ' · Afd ${f.afdelings.join(', ')}'}',
    );
  }

  Future<void> _excel() async {
    final s = context.read<AppState>();
    await runBusy(context, 'Menyiapkan Excel...', () async {
      final d = await _load(s);
      if (d.ins.isEmpty) throw Exception('Tidak ada data pada filter ini.');
      await saveBytes('SIKATT_${d.fileStamp}.xlsx', ExportService.excel(d),
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
      return true;
    });
  }

  Future<void> _ppt() async {
    final s = context.read<AppState>();
    await runBusy(context, 'Menyiapkan PowerPoint (mengambil foto)...', () async {
      final d = await _load(s);
      if (d.ins.isEmpty) throw Exception('Tidak ada data pada filter ini.');
      final b = await ExportService.pptx(d);
      await saveBytes('SIKATT_${d.fileStamp}.pptx', b,
          'application/vnd.openxmlformats-officedocument.presentationml.presentation');
      return true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return ListView(padding: const EdgeInsets.all(16), children: [
      ScopeFilterBar(f: f, onChanged: () => setState(() {})),
      const SizedBox(height: 12),
      SectionCard(
        title: 'Status penilaian',
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Semua')),
              ButtonSegment(value: true, label: Text('Hanya Tidak Sesuai')),
            ],
            selected: {_onlyTS},
            onSelectionChanged: (v) => setState(() => _onlyTS = v.first),
          ),
          const SizedBox(height: 8),
          Text(
            _onlyTS
                ? 'Hanya rumah yang punya temuan, dan hanya item Tidak Sesuai beserta fotonya.'
                : 'Semua rumah dan semua item.',
            style: const TextStyle(fontSize: 12, color: kMuted),
          ),
        ]),
      ),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: kGreen, minimumSize: const Size(64, 72)),
            onPressed: _excel,
            icon: const Icon(Icons.grid_on),
            label: const Text('Export Excel'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFC4320A), minimumSize: const Size(64, 72)),
            onPressed: _ppt,
            icon: const Icon(Icons.slideshow),
            label: const Text('Export PowerPoint'),
          ),
        ),
      ]),
      const SizedBox(height: 12),
      const SectionCard(
        child: Text(
          'Excel: Rekap per Estate/Afdeling, Detail Inspeksi, Temuan, Followup (dengan link foto).\n'
          'PowerPoint: ringkasan, grafik per Afdeling, 10 item temuan terbanyak, status followup, '
          'dan satu slide per rumah bertemuan beserta kolase fotonya.',
          style: TextStyle(fontSize: 13, color: kMuted, height: 1.5),
        ),
      ),
      if (s.user!.isAdmin) ...[
        const SizedBox(height: 12),
        BackupCard(filter: f),
      ],
    ]);
  }
}

/// Tombol Backup to Spreadsheet (Admin).
class BackupCard extends StatelessWidget {
  final ScopeFilter? filter;
  const BackupCard({super.key, this.filter});

  Future<void> _run(BuildContext context, bool all) async {
    final s = context.read<AppState>();
    final url = await runBusy(context, 'Backup ke Spreadsheet...', () async {
      final from = all ? DateTime(2020) : filter!.from;
      final to = all ? null : filter!.to;
      final est = all ? null : filter!.queryEstates(s);
      var ins = await Repo.inspectionsOnce(estates: est, from: from, to: to);
      var fus = await Repo.followupsOnce(estates: est, from: from, to: to);
      if (!all) {
        ins = ins.where((i) => filter!.match(s, i.estate, i.afdeling)).toList();
        fus = fus.where((x) => filter!.match(s, x.estate, x.afdeling)).toList();
      }
      final users = await Repo.usersOnce();
      return ExportService.backup(ins: ins, fus: fus, users: users);
    });
    if (url != null && context.mounted) {
      showMsg(context, 'Backup selesai (${fmtTglJam.format(DateTime.now())}).');
    }
  }

  @override
  Widget build(BuildContext context) => SectionCard(
        title: 'Backup to Spreadsheet',
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text(
            'Salin data ke Google Spreadsheet backup. Data yang sudah ada diperbarui berdasarkan ID, jadi tidak dobel.',
            style: TextStyle(fontSize: 12, color: kMuted),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _run(context, true),
                icon: const Icon(Icons.backup_outlined),
                label: const Text('Semua data'),
              ),
            ),
            if (filter != null) ...[
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _run(context, false),
                  icon: const Icon(Icons.filter_alt_outlined),
                  label: const Text('Sesuai filter'),
                ),
              ),
            ],
          ]),
        ]),
      );
}
