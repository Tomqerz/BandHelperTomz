import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import 'storage.dart';

/// Format yang bisa langsung diputar engine (flutter_soloud).
const playableExt = ['mp3', 'wav', 'flac', 'ogg'];

/// Format yang di macOS otomatis di-convert ke WAV memakai `afconvert` bawaan macOS.
const convertibleExt = ['m4a', 'aac', 'aif', 'aiff', 'caf'];

List<String> get pickableExt => Platform.isMacOS ? [...playableExt, ...convertibleExt] : playableExt;

class ImportedAudio {
  ImportedAudio(this.name, this.path);
  final String name; // nama file tanpa ekstensi
  final String path; // lokasi salinan di folder aplikasi
}

class ImportResult {
  final List<ImportedAudio> ok = [];
  final List<String> failed = [];
}

/// Buka picker (bisa pilih banyak file) lalu copy ke folder aplikasi.
/// Mengembalikan null kalau user menekan Batal.
Future<ImportResult?> pickAndImportAudio(Library lib) async {
  // Variabel dibuat nullable supaya aman di semua versi file_picker 13.x.
  final List<PlatformFile>? files = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: pickableExt,
  );
  if (files == null || files.isEmpty) return null;

  await lib.tracksDir.create(recursive: true);
  final res = ImportResult();
  for (final f in files) {
    try {
      final ext = f.name.contains('.') ? f.name.split('.').last.toLowerCase() : '';
      final baseName = f.name.replaceAll(RegExp(r'\.[^.]+$'), '');
      final safeBase = baseName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
      final stamp = DateTime.now().microsecondsSinceEpoch;

      if (playableExt.contains(ext)) {
        final dest = File('${lib.tracksDir.path}/${stamp}_$safeBase.$ext');
        await _copyPicked(f, dest);
        if (await dest.length() == 0) {
          await dest.delete();
          res.failed.add('${f.name}: file kosong / gagal dibaca');
          continue;
        }
        res.ok.add(ImportedAudio(baseName, dest.path));
      } else if (convertibleExt.contains(ext) && Platform.isMacOS) {
        final tmp = File('${lib.tracksDir.path}/${stamp}_tmp.$ext');
        final dest = File('${lib.tracksDir.path}/${stamp}_$safeBase.wav');
        await _copyPicked(f, tmp);
        final r = await Process.run('/usr/bin/afconvert', ['-f', 'WAVE', '-d', 'LEI16', tmp.path, dest.path]);
        try {
          await tmp.delete();
        } catch (_) {}
        if (r.exitCode != 0 || !await dest.exists() || await dest.length() == 0) {
          res.failed.add('${f.name}: gagal convert ke WAV (${r.stderr})');
          continue;
        }
        res.ok.add(ImportedAudio(baseName, dest.path));
      } else {
        res.failed.add('${f.name}: format .$ext belum didukung di perangkat ini '
            '(pakai mp3/wav/flac/ogg)');
      }
    } catch (e) {
      res.failed.add('${f.name}: $e');
    }
  }
  return res;
}

Future<void> _copyPicked(PlatformFile f, File dest) async {
  final p = f.path;
  if (p != null && await File(p).exists()) {
    await File(p).copy(dest.path);
    return;
  }
  // Android SAF / cloud kadang tidak memberi path -> baca isinya langsung.
  final Uint8List? bytes = await f.readAsBytes();
  if (bytes == null) throw 'isi file tidak bisa dibaca';
  await dest.writeAsBytes(bytes, flush: true);
}
