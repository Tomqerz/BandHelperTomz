# BandHelperTomz

Aplikasi panggung untuk band yang main live dengan backing track dan click.
Satu kode Flutter untuk **Android, macOS (Intel & Apple Silicon), iPad/iPhone**.
Fitur v1 terinspirasi dari alur aplikasi panggung modern (BenKen Stage Pro), dengan desain sendiri.

## Fitur v1.0

| Area | Fitur |
|---|---|
| Audio | Multitrack backing track sinkron dengan click · count-in 0/1/2 bar · cue suara (Verse, Chorus, one-two-three-four) · Click Before 1 |
| Mixer | Volume, mute, solo per track · pan per track (mode stereo) · routing PA / In-Ear · fader click & cue · tombol PANIC |
| Output | Mode **split** (In-Ear kiri, PA kanan, bisa ditukar) atau **stereo latihan** |
| Section | Section bar berwarna · tap = lompat di bar berikutnya · **tekan lama = skip** · Loop (L) · keluar loop / next section (V) |
| Lirik & chord | Chord di atas lirik · on/off chord · transpose · tampilan capo · autoscroll ke section aktif · ukuran huruf |
| Latihan | Tempo 50–125% · kedip visual di ketukan 1 |
| Setlist | Buat, urutkan (drag), mainkan berurutan · tombol lagu berikutnya/sebelumnya |
| Kontrol | Keyboard / pedal Bluetooth page-turner: Spasi, L, V, Esc, ← → PageUp PageDown |
| Import | mp3, wav, flac, ogg di semua perangkat · **m4a, aac, aiff, caf di macOS** (otomatis di-convert ke WAV) |
| Offline | Semua data & audio disimpan di perangkat |

## Belum ada (rencana)

Waveform, EQ per track, master compressor, output multi-channel USB interface, MIDI pedal/MIDI Clock,
tuner, import REAPER, sinkron antar perangkat, berbagi lirik ke HP anggota band, backup zip,
transpose audio, dan tempo tanpa mengubah pitch.

## Catatan teknis

- Mengubah tempo juga mengubah pitch audio (keterbatasan engine flutter_soloud saat ini).
- Folder `android/`, `ios/`, `macos/` **tidak disimpan di repo**; dibuat otomatis oleh GitHub Actions.
- Suara click & cue dibuat otomatis oleh `tools/gen_sounds.py` saat build.

## Build

Lihat **PANDUAN.md** untuk langkah lengkap (VS Code → GitHub Web → GitHub Desktop).

| Workflow | Kapan jalan | Hasil |
|---|---|---|
| Build Android APK | otomatis setiap push ke `main` | `BandHelperTomz-android-apk` |
| Build macOS App | manual (Run workflow) | `BandHelperTomz-macOS-dmg` |
| Build iOS IPA | manual (Run workflow) | `BandHelperTomz-iOS-ipa` (unsigned, untuk SideStore) |

## Format chart

```
# Intro | 4
[G] [D/F#] [Em] [C]

# Verse 1 | 8
[G]Ini lirik [D/F#]dengan chord
```

`# Nama Section | jumlah bar`. Kalau chart lebih pendek dari audio, app menambah section "Sisa lagu" otomatis.
