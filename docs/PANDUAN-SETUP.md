# Panduan Setup SIKATT

Ikuti urutan ini sekali saja. Setelah selesai, setiap push ke `main` otomatis membangun APK dan website.

## 1. Buat project Firebase
1. Buka https://console.firebase.google.com → **Add project** → beri nama (mis. `sikatt`). Google Analytics boleh dimatikan.
2. Menu **Build → Authentication → Get started → Sign-in method → Email/Password → Enable → Save**.
3. Menu **Build → Firestore Database → Create database** → pilih lokasi `asia-southeast2 (Jakarta)` → mode **production**.

## 2. Daftarkan aplikasi Android & Web, lalu isi `lib/firebase_options.dart`
1. Di Firebase Console, klik ikon gear → **Project settings → Your apps**.
2. Klik ikon **Web (`</>`)** → nama `SIKATT Web` → Register. Catat nilai `apiKey`, `appId`, `messagingSenderId`, `projectId`, `authDomain`, `storageBucket`.
3. Klik **Add app → Android** → package name **`id.sikatt.sikatt`** → Register. Lewati unduh `google-services.json`. Catat **App ID** Android (bentuknya `1:xxxx:android:xxxx`).
   API key Android boleh sama dengan API key web.
4. Di GitHub, buka file `lib/firebase_options.dart` → ikon pensil → ganti semua tulisan `ISI_...` dengan nilai di atas → **Commit changes**.

## 3. Aturan keamanan & indeks Firestore
1. **Firestore → Rules** → hapus isinya, tempel seluruh isi `firebase/firestore.rules` → **Publish**.
2. **Firestore → Indexes → Composite → Create index**, buat dua indeks:

| Collection | Field 1 | Field 2 |
| --- | --- | --- |
| `inspections` | `estate` Ascending | `tanggal` Descending |
| `followups` | `estate` Ascending | `tanggalTemuan` Descending |

Query scope: Collection. Tunggu sampai statusnya **Enabled** (beberapa menit). Bila aplikasi menampilkan pesan "Indeks Firestore belum dibuat" lengkap dengan tautan, membuka tautan itu juga membuat indeksnya.

## 4. Akun Admin pertama
1. **Authentication → Users → Add user** → isi email & password Admin → salin **User UID**.
2. **Firestore → Data → Start collection** → Collection ID `users` → Document ID = **UID tadi**, lalu tambah field:

| Field | Type | Value |
| --- | --- | --- |
| `nama` | string | nama Admin (huruf kapital) |
| `email` | string | email Admin |
| `role` | string | `admin` |
| `aktif` | boolean | `true` |
| `estates` | array | (kosong) |

Akun lain cukup dibuat dari aplikasi/website lewat menu **Kelola User**.
Saat Admin pertama kali login, daftar Estate/Afdeling dan 18 item penilaian otomatis terisi ke Firestore.

## 5. Apps Script (foto ke Drive + backup Spreadsheet)
1. Di Google Drive (akun yang akan menyimpan foto), buat folder **SIKATT Foto**. Buka foldernya; ID folder adalah bagian alamat setelah `/folders/`.
2. Buat Google Spreadsheet **SIKATT Backup**. ID-nya ada di alamat antara `/d/` dan `/edit`.
3. Buka https://script.google.com → **New project** → beri nama `SIKATT`. Hapus isi `Code.gs`, tempel isi file `apps-script/Code.gs` dari repo ini → Save.
4. **Project Settings (ikon gear) → Script Properties → Add script property**:
   - `FIREBASE_API_KEY` = apiKey web dari langkah 2
   - `FIREBASE_PROJECT` = projectId
   - `FOLDER_ID` = ID folder foto
   - `SHEET_ID` = ID spreadsheet backup
5. Kembali ke Editor, pilih fungsi **setupIzin** → **Run** → izinkan semua akses (Advanced → Go to SIKATT → Allow).
6. **Deploy → New deployment → Select type: Web app** → Execute as: **Me** → Who has access: **Anyone** → Deploy. Salin **Web app URL** (berakhiran `/exec`).
7. Di GitHub, edit `lib/config.dart` → ganti `ISI_URL_WEB_APP_APPS_SCRIPT` dengan URL tadi → Commit.

> Bila nanti `Code.gs` diubah: **Deploy → Manage deployments → Edit (pensil) → Version: New version → Deploy**. URL tetap sama.

## 6. Kunci tanda tangan APK (agar update bisa menimpa)
Di GitHub repo: **Settings → Secrets and variables → Actions → New repository secret**, buat 4 secret dari file `sikatt-keystore-secrets.txt` yang dikirim terpisah:
`KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD`.
Simpan file keystore & password itu baik-baik. Kalau hilang, APK baru tidak bisa menimpa APK lama.

## 7. Website (GitHub Pages)
1. Repo → **Settings → Pages → Build and deployment → Source: GitHub Actions**.
2. Jalankan ulang workflow **Deploy Website** (tab Actions → Deploy Website → Run workflow).
3. Alamat website: `https://<nama-akun>.github.io/SIKATT/`.
4. Firebase Console → **Authentication → Settings → Authorized domains → Add domain** → `<nama-akun>.github.io`.

## 8. Rilis APK
- Setiap push ke `main`: APK uji ada di tab **Actions → Build APK → Artifacts**.
- Rilis resmi (untuk tombol **Cek Update** di aplikasi): naikkan `version:` di `pubspec.yaml` (mis. `1.0.1+2`), commit, lalu buat tag: **Releases → Draft a new release → Choose a tag `v1.0.1` → Publish**. Workflow otomatis melampirkan APK ke rilis itu.
