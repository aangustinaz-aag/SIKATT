# SIKATT

**Sistem Inspeksi Kebersihan dan Kesehatan Tempat Tinggal** — aplikasi Android dan website untuk penilaian kebersihan dan kesehatan rumah/barak.

- Satu kode Flutter → APK Android (GitHub Actions) + website (GitHub Pages)
- Data: Firebase Firestore · Login: Firebase Auth · Foto: Google Drive (Apps Script) · Backup: Google Spreadsheet
- Role: Admin, Penilai, Viewer
- 18 item penilaian berbobot, nilai = total bobot temuan (0 baik, 1–10 perlu perbaikan, > 10 buruk)
- Followup temuan dengan batas waktu (bobot 3: 2×24 jam, bobot 2: 3–7 hari, bobot 1: > 7 hari) + notifikasi
- Export Excel & PowerPoint dengan filter periode, Estate, Afdeling, status penilaian

Setup pertama kali: lihat [docs/PANDUAN-SETUP.md](docs/PANDUAN-SETUP.md).

| Folder | Isi |
| --- | --- |
| `lib/` | Kode aplikasi Flutter |
| `apps-script/Code.gs` | Google Apps Script untuk foto & backup |
| `firebase/` | Aturan keamanan & indeks Firestore |
| `branding/`, `assets/` | Ikon aplikasi & template PowerPoint |
| `tool/patch_platforms.py` | Penyesuaian folder Android/Web saat build |
| `.github/workflows/` | Build APK & deploy website |

Create By Mohammad Fauzi.
