# PANDUAN: Buat ulang repo BandHelperTomz dari nol (VS Code → GitHub Web → GitHub Desktop)

Ikuti urutan tahap di bawah. Jangan lompat tahap.
Contoh path memakai user Mac `tomqerz` (sesuai terminal kamu).

---

## Tahap 0 — Ekstrak file (Finder)

1. Download `BandHelperTomz-v1.zip` dari chat.
2. Buka **Finder** → **Downloads** → klik 2x `BandHelperTomz-v1.zip`.
3. Hasilnya folder **`~/Downloads/BandHelperTomz-v1`**. Biarkan di situ.

## Tahap 1 — GitHub Web: amankan repo lama (rename, bukan hapus)

1. Buka https://github.com/Tomqerz/BandHelperTomz
2. Klik tab **Settings** (baris tab paling atas, paling kanan).
3. Di kotak **Repository name**, ganti menjadi `BandHelperTomz-old` → klik **Rename**.

## Tahap 2 — Finder & GitHub Desktop: amankan folder lama

1. Tutup **VS Code** dan **GitHub Desktop** (Cmd+Q).
2. Di Finder tekan **Cmd+Shift+G**, ketik `~/Documents/GitHub` → Enter.
3. Klik kanan folder **BandHelperTomz** → **Rename** → `BandHelperTomz-old`.
4. Buka **GitHub Desktop**. Kalau muncul pesan repository *BandHelperTomz* tidak ditemukan,
   klik **Remove**.

## Tahap 3 — GitHub Web: buat repo baru yang kosong

1. Buka https://github.com/new
2. **Owner**: `Tomqerz` · **Repository name**: `BandHelperTomz`
3. Pilih **Public** (disarankan: build macOS & iOS gratis tanpa batas menit).
   Kalau pilih **Private**, build macOS/iOS memakan kuota menit GitHub lebih cepat.
4. **JANGAN** centang *Add a README file*. **.gitignore** = *None*. **License** = *None*.
5. Klik **Create repository**.

## Tahap 4 — GitHub Desktop: clone repo baru

1. GitHub Desktop → menu **File** → **Clone Repository…**
2. Tab **URL** → isi `https://github.com/Tomqerz/BandHelperTomz`
3. **Local Path**: `/Users/tomqerz/Documents/GitHub/BandHelperTomz`
4. Klik **Clone**. (Tulisan "This repository is empty" itu normal.)

## Tahap 5 — VS Code: masukkan semua file

1. Buka **VS Code** → menu **File** → **Open Folder…** → pilih
   `Documents/GitHub/BandHelperTomz` → **Open**.
2. Kalau muncul "Do you trust the authors…" → klik **Yes, I trust the authors**.
3. Menu **Terminal** → **New Terminal**. Copy-paste 1 blok ini lalu Enter:

   ```bash
   cp -R ~/Downloads/BandHelperTomz-v1/. ~/Documents/GitHub/BandHelperTomz/
   cd ~/Documents/GitHub/BandHelperTomz
   find . -path ./.git -prune -o -type f -print | sort
   ```

   Titik di `BandHelperTomz-v1/.` wajib ada, supaya file tersembunyi (`.github`, `.gitignore`) ikut ter-copy.
   Hasil yang benar = daftar file persis seperti bagian **Daftar file** di bawah.
4. Matikan ekstensi Huawei di proyek ini (sebelumnya ekstensi ini menawarkan refactor yang merusak import):
   tekan **Cmd+Shift+X** → ketik `CodeArts` → klik ikon gerigi ⚙ → **Disable (Workspace)**.
   Ulangi untuk `Huawei Cloud Toolkit`.
5. Kalau VS Code menampilkan banyak error merah di file `.dart`, **abaikan**:
   Flutter memang belum terpasang di Mac kamu. Build dilakukan oleh GitHub Actions.
   **Jangan klik Apply / Quick Fix apa pun.**

## Tahap 6 — GitHub Desktop: commit & push

1. Pindah ke **GitHub Desktop**. Pastikan kiri atas **Current Repository = BandHelperTomz**.
2. Tab **Changes** berisi semua file baru.
3. Kotak **Summary** (kiri bawah): `BandHelperTomz v1.0 - repo bersih`
4. Klik **Commit to main**.
5. Klik tombol biru di atas: **Publish branch** (atau **Push origin**).

## Tahap 7 — GitHub Web: jalankan build

1. Buka https://github.com/Tomqerz/BandHelperTomz/actions
2. **Android** jalan otomatis: *Build Android APK* (lingkaran kuning → centang hijau, ±5–10 menit).
3. **macOS**: klik **Build macOS App** di daftar kiri → tombol **Run workflow** (kanan) →
   Branch `main` → klik tombol hijau **Run workflow**.
4. **iPad/iPhone**: klik **Build iOS IPA (unsigned, untuk SideStore)** → **Run workflow** → **Run workflow**.
5. Setelah centang hijau: klik judul run → scroll ke bawah ke **Artifacts** → klik nama artifact untuk download.

| Artifact | Isi |
|---|---|
| `BandHelperTomz-android-apk` | `app-release.apk` |
| `BandHelperTomz-macOS-dmg` | `BandHelperTomz-macOS.dmg` |
| `BandHelperTomz-iOS-ipa` | `BandHelperTomz-iOS-unsigned.ipa` |

**Kalau ada silang merah ✗:** download artifact `build-logs-…` dari run itu, kirim ke chat beserta
screenshot halaman **Summary** run tersebut. Jangan ubah kode sendiri dulu.

## Tahap 8 — Install

- **macOS**: klik 2x zip → klik 2x DMG → drag **BandHelperTomz** ke **Applications**.
  Pertama kali: klik kanan app → **Open** → **Open**. Kalau tetap diblok:
  **System Settings → Privacy & Security** → scroll ke bawah → **Open Anyway**.
- **Android**: ekstrak zip → kirim `app-release.apk` ke tablet → buka → izinkan *Install unknown apps*.
- **iPad 6 (iPadOS 17)**: SideStore harus sudah terpasang di iPad (cara sama seperti di iPhone kamu).
  Kirim file `.ipa` ke iPad (AirDrop / app Files) → buka **SideStore** → **My Apps** → **+** → pilih `.ipa`.
  Dengan Apple ID gratis, app harus di-refresh di SideStore tiap 7 hari.

## Tahap 9 — Tes cepat (centang semua)

- [ ] Menu **Lagu** → **Import lagu dari file** → pilih 1 file mp3 → lagu muncul di daftar.
- [ ] Di macOS: import file **.m4a** → berhasil (otomatis jadi WAV).
- [ ] Tap lagu → layar Stage → **PLAY** → count-in terdengar, lalu audio + click jalan.
- [ ] Tap section lain di bar bawah → pindah di awal bar berikutnya. Tekan lama → tulisan **SKIP**.
- [ ] Ikon **Mixer** (kanan atas) → geser volume, M (mute), S (solo) → suara berubah.
- [ ] **Setlist** → buat setlist → tambah 2 lagu → **Mulai** → tombol ⏭ pindah ke lagu ke-2.

## Cara update setelah ini

1. Ubah file di **VS Code** → **Cmd+S**.
2. **GitHub Desktop** → isi Summary → **Commit to main** → **Push origin**.
3. Android build otomatis. macOS/iOS: **Run workflow** lagi.

Setelah semua lancar, repo `BandHelperTomz-old` boleh dihapus
(Settings → paling bawah → **Delete this repository**).

---

## Daftar file

```
./.github/workflows/build-android.yml
./.github/workflows/build-ios.yml
./.github/workflows/build-macos.yml
./.gitignore
./PANDUAN.md
./README.md
./lib/app_scope.dart
./lib/audio_import.dart
./lib/chord.dart
./lib/engine.dart
./lib/main.dart
./lib/models.dart
./lib/screens/home_screen.dart
./lib/screens/library_screen.dart
./lib/screens/setlists_screen.dart
./lib/screens/settings_screen.dart
./lib/screens/song_editor_screen.dart
./lib/screens/stage_screen.dart
./lib/storage.dart
./lib/theme.dart
./lib/widgets/beat_indicator.dart
./lib/widgets/chord_lyrics_view.dart
./lib/widgets/mixer_panel.dart
./lib/widgets/section_bar.dart
./pubspec.yaml
./tools/gen_sounds.py
```
