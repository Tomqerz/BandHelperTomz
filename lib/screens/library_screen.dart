import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../audio_import.dart';
import '../bpm_detect.dart';
import '../models.dart';
import '../storage.dart';
import 'song_editor_screen.dart';
import 'stage_screen.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, required this.scope});
  final AppScope scope;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  String _q = '';
  bool _busy = false;
  String _status = '';

  Library get lib => widget.scope.lib;

  /// Pilih 1+ file audio -> tiap file jadi 1 lagu baru, BPM dideteksi otomatis.
  Future<void> _importSongs() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final res = await pickAndImportAudio(lib);
      if (res == null) return;
      final added = <Song>[];
      for (final a in res.ok) {
        final s = Song(id: newId(), title: a.name, tracks: [Track(name: a.name, path: a.path)]);
        lib.songs.add(s);
        added.add(s);
      }
      if (added.isNotEmpty) await lib.save();

      // Deteksi BPM satu per satu.
      var detected = 0;
      await widget.scope.engine.init();
      for (var i = 0; i < added.length; i++) {
        final s = added[i];
        if (mounted) setState(() => _status = 'Deteksi BPM ${i + 1}/${added.length}: ${s.title}');
        try {
          final r = await detectBpm(s.tracks.first.path);
          if (r != null) {
            s.bpmExact = r.bpm;
            s.offsetMs = r.offsetMs;
            detected++;
          }
        } catch (e) {
          debugPrint('Deteksi BPM gagal untuk ${s.title}: $e');
        }
      }
      if (detected > 0) await lib.save();

      final msg = StringBuffer('${added.length} lagu ditambahkan');
      if (added.isNotEmpty) msg.write(', BPM terdeteksi otomatis: $detected lagu. Cek lewat tombol Edit.');
      if (res.failed.isNotEmpty) msg.write('\nGagal: ${res.failed.join('; ')}');
      messenger.showSnackBar(
          SnackBar(content: Text(msg.toString()), duration: const Duration(seconds: 6)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Import gagal: $e')));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _status = '';
        });
      }
    }
  }

  void _newSong() {
    final s = Song(id: newId(), title: 'Lagu Baru', chart: defaultChart);
    Navigator.push(context,
        MaterialPageRoute(builder: (_) => SongEditorScreen(scope: widget.scope, song: s, isNew: true)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lagu'),
        actions: [
          if (_busy)
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
            ),
        ],
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          FloatingActionButton.extended(
            heroTag: 'importSongs',
            icon: const Icon(Icons.library_add),
            label: const Text('Import lagu dari file'),
            onPressed: _busy ? null : _importSongs,
          ),
          const SizedBox(height: 12),
          FloatingActionButton.extended(
            heroTag: 'newSong',
            icon: const Icon(Icons.add),
            label: const Text('Lagu baru'),
            onPressed: _newSong,
          ),
        ],
      ),
      body: Column(
        children: [
          if (_status.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: Colors.black26,
              child: Text(_status, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Cari judul / artis',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
            ),
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: lib,
              builder: (context, _) {
                final songs = lib.songs
                    .where((s) =>
                        _q.isEmpty ||
                        s.title.toLowerCase().contains(_q) ||
                        s.artist.toLowerCase().contains(_q))
                    .toList()
                  ..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
                if (songs.isEmpty) {
                  return const Center(
                    child: Text('Belum ada lagu.\nTekan "Import lagu dari file" atau "Lagu baru".',
                        textAlign: TextAlign.center),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.only(bottom: 160),
                  itemCount: songs.length,
                  itemBuilder: (context, i) {
                    final s = songs[i];
                    return ListTile(
                      leading: CircleAvatar(child: Text(s.songKey, style: const TextStyle(fontSize: 13))),
                      title: Text(s.title),
                      subtitle: Text([
                        if (s.artist.isNotEmpty) s.artist,
                        '${fmtBpm(s.bpmExact)} BPM',
                        '${s.beatsPerBar}/4',
                        if (s.subdivision > 1) subdivisionLabels[s.subdivision] ?? '',
                        '${s.tracks.length} track',
                      ].join(' · ')),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => StageScreen(scope: widget.scope, songs: songs, index: i)),
                      ),
                      trailing: IconButton(
                        tooltip: 'Edit',
                        icon: const Icon(Icons.edit),
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => SongEditorScreen(scope: widget.scope, song: s)),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
