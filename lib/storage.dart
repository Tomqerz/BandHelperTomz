import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'models.dart';

/// Semua data disimpan lokal (offline) di folder Application Support aplikasi.
class Library extends ChangeNotifier {
  List<Song> songs = [];
  List<Setlist> setlists = [];
  AppSettings settings = AppSettings();
  late Directory baseDir;

  Directory get tracksDir => Directory('${baseDir.path}/tracks');
  File get _file => File('${baseDir.path}/library.json');

  Future<void> load() async {
    baseDir = await getApplicationSupportDirectory();
    await tracksDir.create(recursive: true);
    if (await _file.exists()) {
      try {
        final j = jsonDecode(await _file.readAsString()) as Map<String, dynamic>;
        songs = ((j['songs'] as List?) ?? [])
            .map((e) => Song.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        // 'events' = nama lama dari versi sebelumnya, tetap dibaca.
        setlists = ((j['setlists'] as List?) ?? (j['events'] as List?) ?? [])
            .map((e) => Setlist.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        settings = AppSettings.fromJson(Map<String, dynamic>.from((j['settings'] as Map?) ?? {}));
      } catch (e) {
        // File rusak: backup dulu, jangan ditimpa diam-diam.
        await _file.copy('${_file.path}.broken-${DateTime.now().millisecondsSinceEpoch}');
      }
    }
    if (songs.isEmpty) {
      final s = sampleSong();
      songs.add(s);
      setlists.add(Setlist(id: newId(), name: 'Latihan Kamis', songIds: [s.id]));
      await save();
    }
    notifyListeners();
  }

  Future<void> _queue = Future.value();

  /// Disimpan berurutan supaya tidak ada dua penulisan bersamaan.
  Future<void> save() {
    notifyListeners();
    _queue = _queue.then((_) => _write()).catchError((Object e) {
      debugPrint('Gagal simpan library: $e');
    });
    return _queue;
  }

  Future<void> _write() async {
    final data = {
      'version': 2,
      'songs': songs.map((s) => s.toJson()).toList(),
      'setlists': setlists.map((e) => e.toJson()).toList(),
      'settings': settings.toJson(),
    };
    final tmp = File('${_file.path}.tmp');
    await tmp.writeAsString(const JsonEncoder.withIndent(' ').convert(data));
    await tmp.rename(_file.path);
  }

  Song? songById(String id) {
    for (final s in songs) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// Hapus lagu + file audionya (kalau tidak dipakai lagu lain).
  Future<void> deleteSong(Song s) async {
    songs.removeWhere((x) => x.id == s.id);
    for (final e in setlists) {
      e.songIds.remove(s.id);
    }
    final stillUsed = <String>{for (final o in songs) ...o.tracks.map((t) => t.path)};
    for (final t in s.tracks) {
      if (stillUsed.contains(t.path) || !t.path.startsWith(tracksDir.path)) continue;
      try {
        await File(t.path).delete();
      } catch (_) {}
    }
    await save();
  }
}
