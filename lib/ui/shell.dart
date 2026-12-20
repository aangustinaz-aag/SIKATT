import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/app_state.dart';
import '../services/outbox.dart';
import 'admin_pages.dart';
import 'data_page.dart';
import 'followup_page.dart';
import 'help_page.dart';
import 'home_page.dart';
import 'inspection_page.dart';
import 'report_page.dart';
import 'settings_page.dart';

class _Dest {
  final String label;
  final IconData icon;
  final Widget page;
  const _Dest(this.label, this.icon, this.page);
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  static void goTo(BuildContext context, String label) =>
      context.findAncestorStateOfType<_ShellState>()?._go(label);
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _i = 0;
  List<_Dest> _dests = const [];

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) Outbox.processAll();
  }

  void _go(String label) {
    final i = _dests.indexWhere((d) => d.label == label);
    if (i >= 0) setState(() => _i = i);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final u = s.user!;
    final wide = MediaQuery.sizeOf(context).width >= 900;
    _dests = [
      const _Dest('Beranda', Icons.space_dashboard_outlined, HomePage()),
      if (!kIsWeb && u.canInput) const _Dest('Inspeksi', Icons.assignment_add, InspeksiTab()),
      const _Dest('Followup', Icons.task_alt, FollowupPage()),
      const _Dest('Data', Icons.table_rows_outlined, DataPage()),
      const _Dest('Laporan', Icons.download_outlined, ReportPage()),
      if (wide && u.isAdmin) const _Dest('Kelola User', Icons.group_outlined, UsersPage(embedded: true)),
      if (wide && u.isAdmin) const _Dest('Data Master', Icons.tune, MasterPage(embedded: true)),
    ];
    if (_i >= _dests.length) _i = 0;
    final d = _dests[_i];

    final appBar = AppBar(
      title: Row(children: [
        Container(
          width: 32,
          height: 32,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
          child: Image.asset('assets/icon.png'),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(d.label, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            Text('${u.nama.isEmpty ? u.email : u.nama} · ${_roleLabel(u.role)} · ${s.activeEstates.join(', ')}',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: Color(0xFF99F6E4))),
          ]),
        ),
      ]),
      actions: [
        IconButton(
          tooltip: 'Bantuan',
          icon: const Icon(Icons.help_outline),
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HelpPage())),
        ),
        IconButton(
          tooltip: 'Pengaturan',
          icon: const Icon(Icons.settings_outlined),
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsPage())),
        ),
      ],
    );

    if (wide) {
      return Scaffold(
        appBar: appBar,
        body: Row(children: [
          NavigationRail(
            selectedIndex: _i,
            labelType: NavigationRailLabelType.all,
            onDestinationSelected: (v) => setState(() => _i = v),
            destinations: [
              for (final x in _dests) NavigationRailDestination(icon: Icon(x.icon), label: Text(x.label)),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: d.page),
        ]),
      );
    }
    return Scaffold(
      appBar: appBar,
      body: d.page,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _i,
        onDestinationSelected: (v) => setState(() => _i = v),
        destinations: [for (final x in _dests) NavigationDestination(icon: Icon(x.icon), label: x.label)],
      ),
    );
  }

  String _roleLabel(String r) => {'admin': 'Admin', 'penilai': 'Penilai', 'viewer': 'Viewer'}[r] ?? r;
}
