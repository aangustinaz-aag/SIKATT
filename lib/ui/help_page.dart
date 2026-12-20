import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../services/updater.dart';
import 'common.dart';

const _guide = <(String, List<String>)>[
  ('Login pertama & ganti password', [
    'Masuk dengan email dan password awal dari Admin.',
    'Saat login pertama, aplikasi meminta Anda membuat password baru.',
    'Lupa password? Isi email di halaman login lalu ketuk "Lupa password?". Tautan reset dikirim ke email.',
  ]),
  ('Mengatur Pengaturan (ikon gear)', [
    'Isi Nama Petugas dengan HURUF KAPITAL lalu ketuk Simpan.',
    'Pilih Estate (bisa lebih dari 1) dan Afdeling. Pilihan Afdeling mengikuti Estate.',
    'Beranda, Followup, Data, dan Laporan menampilkan data sesuai pilihan ini.',
  ]),
  ('Melakukan inspeksi', [
    'Buka tab Inspeksi lalu ketuk "Mulai Inspeksi Baru".',
    'Form Awal: pilih tanggal, Estate, Afdeling, isi Nomor Barak, Nama Kepala Keluarga, dan ambil Foto Tampak Depan Rumah.',
    'List Pengecekan: pilih Sesuai atau Tidak Sesuai untuk 18 item. Item Tidak Sesuai wajib difoto.',
    'Hasil: periksa total bobot temuan (0 = baik, 1–10 perlu perbaikan, di atas 10 buruk), lalu ketuk Kirim.',
    'Tanpa sinyal? Inspeksi tersimpan di antrian HP dan bisa dikirim ulang dari tab Inspeksi atau Beranda.',
  ]),
  ('Mengambil foto & kolase', [
    'Kamera: foto diberi cap koordinat GPS dan waktu di bagian bawah. Aktifkan GPS dan izinkan akses lokasi.',
    'Galeri: foto tidak diberi cap koordinat dan waktu.',
    'Bisa lebih dari 1 foto (maks. 6); otomatis digabung menjadi satu kolase.',
  ]),
  ('Mengisi followup', [
    'Temuan (item Tidak Sesuai) otomatis masuk tab Followup.',
    'Batas: bobot 3 maks. 2×24 jam, bobot 2 3–7 hari, bobot 1 lebih dari 7 hari.',
    'Buka temuan, tulis tindak lanjut, lampirkan foto sesudah perbaikan, lalu ketuk "Tandai Selesai".',
    'Notifikasi muncul untuk temuan yang mendekati atau melewati batas.',
  ]),
  ('Edit data inspeksi', [
    'Penilai bisa mengedit inspeksinya sendiri maksimal 2×24 jam setelah dikirim.',
    'Setelah itu, perubahan hanya bisa dilakukan Admin (dari aplikasi atau website).',
  ]),
  ('Export report', [
    'Buka tab Laporan, pilih periode, Estate, Afdeling, dan status penilaian (Semua atau Hanya Tidak Sesuai).',
    'Ketuk Export Excel atau Export PowerPoint. Di HP, file bisa dibagikan ke WhatsApp atau disimpan.',
  ]),
  ('Backup ke Spreadsheet (Admin)', [
    'Di Laporan atau Pengaturan, ketuk "Semua data" atau "Sesuai filter" pada kartu Backup to Spreadsheet.',
    'Data yang sudah ada diperbarui berdasarkan ID, jadi backup berkali-kali tidak membuat data dobel.',
  ]),
  ('Kelola user (Admin)', [
    'Pengaturan > Kelola User (di website: menu Kelola User), lalu ketuk "+ User".',
    'Isi nama, email, password awal, role, dan akses Estate/Afdeling. Admin otomatis mendapat semua Estate.',
    'Untuk menonaktifkan atau mengirim reset password, ketuk nama user.',
  ]),
  ('Update aplikasi', [
    'Pengaturan > Cek Update. Bila ada versi baru, ketuk Unduh lalu pasang APK-nya.',
    'Data tidak hilang karena aplikasi diperbarui dengan tanda tangan yang sama.',
  ]),
];

class HelpPage extends StatefulWidget {
  const HelpPage({super.key});
  @override
  State<HelpPage> createState() => _HelpPageState();
}

class _HelpPageState extends State<HelpPage> {
  String _v = '';
  @override
  void initState() {
    super.initState();
    Updater.currentVersion().then((v) => mounted ? setState(() => _v = v) : null);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Bantuan')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(padding: const EdgeInsets.all(16), children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(children: [
                    Image.asset('assets/icon.png', width: 72, height: 72),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text(AppConfig.appName, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                        const Text(AppConfig.fullName, style: TextStyle(color: kMuted)),
                        const SizedBox(height: 6),
                        Text('Versi ${_v.isEmpty ? '-' : _v}'),
                        const Text('Create By ${AppConfig.creator}'),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: () => launchUrl(Uri.parse('https://wa.me/${AppConfig.creatorWa}'),
                              mode: LaunchMode.externalApplication),
                          icon: const Icon(Icons.chat_outlined),
                          label: const Text('WhatsApp ${AppConfig.creatorWa}'),
                        ),
                      ]),
                    ),
                  ]),
                ),
              ),
              const SizedBox(height: 16),
              const Text('Panduan penggunaan', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              for (final g in _guide)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ExpansionTile(
                    title: Text(g.$1, style: const TextStyle(fontWeight: FontWeight.w600)),
                    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var i = 0; i < g.$2.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text('${i + 1}. ${g.$2[i]}', style: const TextStyle(height: 1.4)),
                        ),
                    ],
                  ),
                ),
            ]),
          ),
        ),
      );
}
