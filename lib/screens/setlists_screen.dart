import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../models.dart';
import '../storage.dart';
import 'stage_screen.dart';

Future<(String, String)?> _editSetlistDialog(BuildContext context,
    {String name = '', String date = ''}) async {
  final n = TextEditingController(text: name);
  final d = TextEditingController(text: date);
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(name.isEmpty ? 'Setlist baru' : 'Ubah setlist'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(
            controller: n,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Nama (mis. Ibadah Minggu)')),
        TextField(controller: d, decoration: const InputDecoration(labelText: 'Tanggal (opsional)')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Simpan')),
      ],
    ),
  );
  final result = ok == true && n.text.trim().isNotEmpty ? (n.text.trim(), d.text.trim()) : null;
  n.dispose();
  d.dispose();
  return result;
}

class SetlistsScreen extends StatelessWidget {
  const SetlistsScreen({super.key, required this.scope});
  final AppScope scope;

  @override
  Widget build(BuildContext context) {
    final lib = scope.lib;
    return Scaffold(
      appBar: AppBar(title: const Text('Setlist')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'newSetlist',
        icon: const Icon(Icons.add),
        label: const Text('Setlist baru'),
        onPressed: () async {
          final r = await _editSetlistDialog(context);
          if (r == null) return;
          lib.setlists.add(Setlist(id: newId(), name: r.$1, date: r.$2));
          await lib.save();
        },
      ),
      body: ListenableBuilder(
        listenable: lib,
        builder: (context, _) {
          if (lib.setlists.isEmpty) {
            return const Center(child: Text('Belum ada setlist. Tekan "Setlist baru".'));
          }
          return ListView(
            padding: const EdgeInsets.only(bottom: 100),
            children: [
              for (final e in lib.setlists)
                ListTile(
                  leading: const Icon(Icons.queue_music),
                  title: Text(e.name),
                  subtitle: Text([if (e.date.isNotEmpty) e.date, '${e.songIds.length} lagu'].join(' · ')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => SetlistDetailScreen(scope: scope, setlist: e)),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class SetlistDetailScreen extends StatefulWidget {
  const SetlistDetailScreen({super.key, required this.scope, required this.setlist});
  final AppScope scope;
  final Setlist setlist;

  @override
  State<SetlistDetailScreen> createState() => _SetlistDetailScreenState();
}

class _SetlistDetailScreenState extends State<SetlistDetailScreen> {
  Library get lib => widget.scope.lib;
  Setlist get sl => widget.setlist;

  @override
  void initState() {
    super.initState();
    // Buang id lagu yang sudah dihapus.
    sl.songIds.removeWhere((id) => lib.songById(id) == null);
  }

  List<Song> get _songs => sl.songIds.map(lib.songById).whereType<Song>().toList();

  Future<void> _addSongs() async {
    final candidates = lib.songs.where((s) => !sl.songIds.contains(s.id)).toList()
      ..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    if (candidates.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Semua lagu sudah ada di setlist ini.')));
      return;
    }
    final picked = <String>{};
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setD) => AlertDialog(
          title: const Text('Tambah lagu'),
          content: SizedBox(
            width: 420,
            height: 420,
            child: ListView(children: [
              for (final s in candidates)
                CheckboxListTile(
                  value: picked.contains(s.id),
                  title: Text(s.title),
                  subtitle: Text('Key ${s.songKey} · ${s.bpm} BPM'),
                  onChanged: (v) => setD(() => v == true ? picked.add(s.id) : picked.remove(s.id)),
                ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Tambah')),
          ],
        ),
      ),
    );
    if (ok != true || picked.isEmpty) return;
    // Pertahankan urutan sesuai daftar kandidat.
    sl.songIds.addAll(candidates.where((s) => picked.contains(s.id)).map((s) => s.id));
    await lib.save();
  }

  Future<void> _rename() async {
    final r = await _editSetlistDialog(context, name: sl.name, date: sl.date);
    if (r == null) return;
    sl
      ..name = r.$1
      ..date = r.$2;
    await lib.save();
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Hapus setlist?'),
        content: const Text('Lagu-lagunya tetap ada di menu Lagu.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ok != true) return;
    lib.setlists.removeWhere((x) => x.id == sl.id);
    await lib.save();
    if (mounted) Navigator.pop(context);
  }

  void _play(int index) {
    final songs = _songs;
    if (songs.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StageScreen(scope: widget.scope, songs: songs, index: index, title: sl.name),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: lib,
      builder: (context, _) {
        final songs = _songs;
        return Scaffold(
          appBar: AppBar(
            title: Text(sl.name),
            actions: [
              IconButton(icon: const Icon(Icons.edit), tooltip: 'Ubah nama', onPressed: _rename),
              IconButton(icon: const Icon(Icons.delete), tooltip: 'Hapus setlist', onPressed: _delete),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: songs.isEmpty ? null : () => _play(0),
                icon: const Icon(Icons.play_arrow),
                label: const Text('Mulai'),
              ),
              const SizedBox(width: 12),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            heroTag: 'addSongs',
            icon: const Icon(Icons.playlist_add),
            label: const Text('Tambah lagu'),
            onPressed: _addSongs,
          ),
          body: songs.isEmpty
              ? const Center(child: Text('Setlist kosong. Tekan "Tambah lagu".'))
              : ReorderableListView.builder(
                  padding: const EdgeInsets.only(bottom: 100),
                  itemCount: songs.length,
                  onReorder: (oldI, newI) {
                    if (newI > oldI) newI -= 1;
                    final id = sl.songIds.removeAt(oldI);
                    sl.songIds.insert(newI, id);
                    lib.save();
                  },
                  itemBuilder: (context, i) {
                    final s = songs[i];
                    return ListTile(
                      key: ValueKey('${s.id}_$i'),
                      leading: CircleAvatar(child: Text('${i + 1}')),
                      title: Text(s.title),
                      subtitle: Text('Key ${s.songKey} · ${s.bpm} BPM · ${s.tracks.length} track'),
                      onTap: () => _play(i),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(
                          icon: const Icon(Icons.remove_circle_outline),
                          tooltip: 'Keluarkan dari setlist',
                          onPressed: () {
                            sl.songIds.removeAt(i);
                            lib.save();
                          },
                        ),
                        const SizedBox(width: 32), // ruang untuk handle geser
                      ]),
                    );
                  },
                ),
        );
      },
    );
  }
}
