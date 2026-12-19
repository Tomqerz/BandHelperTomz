import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../audio_import.dart';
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

  Library get lib => widget.scope.lib;

  /// Pilih 1+ file audio -> tiap file jadi 1 lagu baru.
  Future<void> _importSongs() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final res = await pickAndImportAudio(lib);
      if (res == null) return;
      for (final a in res.ok) {
        lib.songs.add(Song(id: newId(), title: a.name, tracks: [Track(name: a.name, path: a.path)]));
      }
      if (res.ok.isNotEmpty) await lib.save();
      final msg = StringBuffer('${res.ok.length} lagu ditambahkan.');
      if (res.ok.isNotEmpty) msg.write(' Atur BPM, key & section lewat tombol Edit.');
      if (res.failed.isNotEmpty) msg.write('\nGagal: ${res.failed.join('; ')}');
      messenger.showSnackBar(
          SnackBar(content: Text(msg.toString()), duration: const Duration(seconds: 6)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Import gagal: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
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
                        '${s.bpm} BPM',
                        '${s.beatsPerBar}/4',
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
