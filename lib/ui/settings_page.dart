import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models.dart';
import '../services/app_state.dart';
import '../services/updater.dart';
import 'admin_pages.dart';
import 'auth_pages.dart';
import 'common.dart';
import 'report_page.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _nama = TextEditingController();
  String _version = '';

  @override
  void initState() {
    super.initState();
    _nama.text = context.read<AppState>().user?.nama ?? '';
    Updater.currentVersion().then((v) => mounted ? setState(() => _version = v) : null);
  }

  Future<void> _checkUpdate() async {
    final info = await runBusy(context, 'Mengecek versi terbaru...', Updater.check);
    if (info == null || !mounted) return;
    if (!info.hasUpdate) return showMsg(context, 'Aplikasi sudah versi terbaru (${info.current}).');
    final go = await confirm(context, 'Versi ${info.latest} tersedia',
        'Versi Anda ${info.current}. Unduh dan pasang versi baru? Data Anda tetap aman.', ok: 'Unduh');
    if (go) {
      await launchUrl(Uri.parse(info.apkUrl ?? info.pageUrl), mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final u = s.user!;
    final pickEst = u.pilihEstates.where(s.accessEstates.contains).toList();
    final afdOpts = <String>{for (final e in (pickEst.isEmpty ? s.accessEstates : pickEst)) ...s.accessAfdelings(e)}.toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(padding: const EdgeInsets.all(16), children: [
            SectionCard(
              title: 'Profil petugas',
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const FieldLabel('Nama Petugas (HURUF KAPITAL)'),
                Row(children: [
                  Expanded(
                    child: TextField(
                      controller: _nama,
                      textCapitalization: TextCapitalization.characters,
                      inputFormatters: [UpperCaseFormatter()],
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () async {
                      await runBusy(context, 'Menyimpan...', () async {
                        await s.updateMyPrefs(nama: _nama.text.trim());
                        return true;
                      });
                    },
                    child: const Text('Simpan'),
                  ),
                ]),
                const SizedBox(height: 8),
                Text('${u.email} · ${Role.label(u.role)}', style: const TextStyle(color: kMuted, fontSize: 12)),
              ]),
            ),
            const SizedBox(height: 12),
            SectionCard(
              title: 'Wilayah kerja',
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(
                  u.isAdmin
                      ? 'Admin bisa melihat semua Estate. Pilih Estate untuk membatasi tampilan.'
                      : 'Pilih dari Estate dan Afdeling yang diberikan Admin.',
                  style: const TextStyle(fontSize: 12, color: kMuted),
                ),
                const FieldLabel('Estate (bisa lebih dari 1)'),
                ChipPicker(
                  options: s.accessEstates,
                  selected: pickEst,
                  allLabel: 'Semua',
                  onChanged: (v) {
                    final allowed = <String>{for (final e in (v.isEmpty ? s.accessEstates : v)) ...s.accessAfdelings(e)};
                    s.updateMyPrefs(estates: v, afdelings: u.pilihAfdelings.where(allowed.contains).toList());
                  },
                ),
                const FieldLabel('Afdeling (bisa lebih dari 1, mengikuti Estate)'),
                ChipPicker(
                  options: afdOpts,
                  selected: u.pilihAfdelings.where(afdOpts.contains).toList(),
                  allLabel: 'Semua',
                  onChanged: (v) => s.updateMyPrefs(afdelings: v),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            if (u.isAdmin) ...[
              SectionCard(
                title: 'Admin',
                child: Column(children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.group_outlined),
                    title: const Text('Kelola User'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const UsersPage())),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.tune),
                    title: const Text('Data Master (Estate, Afdeling, Item)'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MasterPage())),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              const BackupCard(),
              const SizedBox(height: 12),
            ],
            SectionCard(
              title: 'Aplikasi',
              child: Column(children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.info_outline),
                  title: Text('Versi ${_version.isEmpty ? '-' : _version}'),
                  subtitle: kIsWeb ? null : const Text('Update dari GitHub Releases'),
                  trailing: kIsWeb ? null : OutlinedButton(onPressed: _checkUpdate, child: const Text('Cek Update')),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.password),
                  title: const Text('Ganti password'),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ChangePasswordPage())),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: kRed),
              onPressed: () async {
                if (await confirm(context, 'Keluar?', 'Anda akan keluar dari akun ini.', ok: 'Keluar')) {
                  if (context.mounted) Navigator.popUntil(context, (r) => r.isFirst);
                  await s.signOut();
                }
              },
              icon: const Icon(Icons.logout),
              label: const Text('Keluar'),
            ),
          ]),
        ),
      ),
    );
  }
}
