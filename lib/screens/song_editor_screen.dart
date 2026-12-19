import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../audio_import.dart';
import '../models.dart';

class SongEditorScreen extends StatefulWidget {
  const SongEditorScreen({super.key, required this.scope, required this.song, this.isNew = false});
  final AppScope scope;
  final Song song;
  final bool isNew;

  @override
  State<SongEditorScreen> createState() => _SongEditorScreenState();
}

class _SongEditorScreenState extends State<SongEditorScreen> {
  late final TextEditingController _title = TextEditingController(text: widget.song.title);
  late final TextEditingController _artist = TextEditingController(text: widget.song.artist);
  late final TextEditingController _key = TextEditingController(text: widget.song.songKey);
  late final TextEditingController _bpm = TextEditingController(text: '${widget.song.bpm}');
  late final TextEditingController _notes = TextEditingController(text: widget.song.notes);
  late final TextEditingController _chart = TextEditingController(text: widget.song.chart);
  late int _beats = widget.song.beatsPerBar;
  late int _countIn = widget.song.countInBars;
  late int _capo = widget.song.capo;
  late bool _clickBefore1 = widget.song.clickBefore1;
  late final List<Track> _tracks = List.of(widget.song.tracks);
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_title, _artist, _key, _bpm, _notes, _chart]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _importTracks() async {
    setState(() => _busy = true);
    try {
      final res = await pickAndImportAudio(widget.scope.lib);
      if (res == null || !mounted) return;
      setState(() {
        for (final a in res.ok) {
          _tracks.add(Track(
            name: a.name,
            path: a.path,
            // Nama berisi guide/cue/click otomatis diarahkan ke In-Ear.
            toInEar: RegExp('guide|cue|click', caseSensitive: false).hasMatch(a.name),
          ));
        }
      });
      if (res.failed.isNotEmpty) {
        await _showMessage('Sebagian file gagal di-import', res.failed.join('\n'));
      } else if (res.ok.isNotEmpty && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('${res.ok.length} track ditambahkan. Tekan Simpan supaya tersimpan.')));
      }
    } catch (e) {
      if (mounted) await _showMessage('Import gagal', e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showMessage(String title, String msg) => showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: SizedBox(width: 520, child: SingleChildScrollView(child: SelectableText(msg))),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
        ),
      );

  Future<void> _renameTrack(Track t) async {
    final c = TextEditingController(text: t.name);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nama track'),
        content: TextField(controller: c, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('OK')),
        ],
      ),
    );
    c.dispose();
    if (name != null && name.isNotEmpty) setState(() => t.name = name);
  }

  Future<void> _save() async {
    final bpm = int.tryParse(_bpm.text.trim()) ?? 0;
    if (bpm < 30 || bpm > 300) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('BPM harus 30–300')));
      return;
    }
    final s = widget.song
      ..title = _title.text.trim().isEmpty ? 'Tanpa Judul' : _title.text.trim()
      ..artist = _artist.text.trim()
      ..songKey = _key.text.trim().isEmpty ? 'C' : _key.text.trim()
      ..bpm = bpm
      ..beatsPerBar = _beats
      ..countInBars = _countIn
      ..capo = _capo
      ..clickBefore1 = _clickBefore1
      ..notes = _notes.text
      ..chart = _chart.text
      ..tracks = _tracks;
    final lib = widget.scope.lib;
    if (widget.isNew) lib.songs.add(s);
    await lib.save();
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Hapus lagu?'),
        content: Text('"${widget.song.title}" dan file audionya akan dihapus dari aplikasi.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ok != true) return;
    await widget.scope.lib.deleteSong(widget.song);
    if (mounted) Navigator.pop(context);
  }

  Widget _dropdown(String label, int value, List<int> items, void Function(int) onChanged,
      {String Function(int)? text}) {
    final v = items.contains(value) ? value : items.first;
    return Row(children: [
      Expanded(child: Text(label)),
      DropdownButton<int>(
        value: v,
        items: items
            .map((x) => DropdownMenuItem(value: x, child: Text(text != null ? text(x) : '$x')))
            .toList(),
        onChanged: (x) => setState(() => onChanged(x ?? v)),
      ),
    ]);
  }

  List<Widget> _form() => [
        TextField(controller: _title, decoration: const InputDecoration(labelText: 'Judul')),
        TextField(controller: _artist, decoration: const InputDecoration(labelText: 'Artis (opsional)')),
        Row(children: [
          Expanded(child: TextField(controller: _key, decoration: const InputDecoration(labelText: 'Key (mis. G)'))),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: _bpm,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'BPM'),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        _dropdown('Ketukan per bar', _beats, const [2, 3, 4, 5, 6, 7], (x) => _beats = x,
            text: (x) => '$x/4'),
        _dropdown('Count-in (bar)', _countIn, const [0, 1, 2], (x) => _countIn = x),
        _dropdown('Capo', _capo, List.generate(12, (i) => i), (x) => _capo = x),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Click Before 1'),
          subtitle: const Text('Count-in hanya click, tanpa hitungan suara'),
          value: _clickBefore1,
          onChanged: (v) => setState(() => _clickBefore1 = v),
        ),
        TextField(
          controller: _notes,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Catatan panggung (opsional)'),
        ),
        const Divider(height: 32),
        Row(children: [
          const Expanded(
              child: Text('Backing track / stems', style: TextStyle(fontWeight: FontWeight.bold))),
          if (_busy) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
          IconButton(
            icon: const Icon(Icons.upload_file),
            tooltip: 'Import audio',
            onPressed: _busy ? null : _importTracks,
          ),
        ]),
        Text(
          'Format: ${pickableExt.join(', ')}. Semua track harus mulai di ketukan 1 lagu '
          '(tanpa count-in) dan temponya sama dengan BPM.',
          style: const TextStyle(fontSize: 12, color: Colors.grey),
        ),
        for (final t in _tracks)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(t.name),
            subtitle: Text(t.toInEar ? 'Ke In-Ear' : 'Ke PA'),
            onTap: () => _renameTrack(t),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              Switch(value: t.toInEar, onChanged: (v) => setState(() => t.toInEar = v)),
              IconButton(
                icon: const Icon(Icons.close),
                tooltip: 'Lepas track',
                onPressed: () => setState(() => _tracks.remove(t)),
              ),
            ]),
          ),
      ];

  Widget _chartEditor() {
    final sections = parseChart(_chart.text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Expanded(
            child: Text(
              'Format: "# Nama Section | jumlah bar", lalu lirik dengan chord di [kurung]. '
              'Terdeteksi ${sections.length} section: '
              '${sections.map((s) => '${s.name}(${s.bars})').join(', ')}',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ),
          TextButton(
            onPressed: () => setState(() => _chart.text = '${_chart.text}\n$defaultChart'),
            child: const Text('+ Template'),
          ),
        ]),
        const SizedBox(height: 8),
        Expanded(
          child: TextField(
            controller: _chart,
            maxLines: null,
            expands: true,
            textAlignVertical: TextAlignVertical.top,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 16),
            decoration: const InputDecoration(border: OutlineInputBorder()),
            onChanged: (_) => setState(() {}),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isNew ? 'Lagu baru' : 'Edit lagu'),
        actions: [
          if (!widget.isNew)
            IconButton(icon: const Icon(Icons.delete), tooltip: 'Hapus', onPressed: _delete),
          FilledButton.icon(onPressed: _save, icon: const Icon(Icons.save), label: const Text('Simpan')),
          const SizedBox(width: 12),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, c) {
          if (c.maxWidth >= 900) {
            return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                width: 380,
                child: ListView(padding: const EdgeInsets.all(16), children: _form()),
              ),
              const VerticalDivider(width: 1),
              Expanded(child: Padding(padding: const EdgeInsets.all(16), child: _chartEditor())),
            ]);
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ..._form(),
              const Divider(height: 32),
              SizedBox(height: 480, child: _chartEditor()),
            ],
          );
        },
      ),
    );
  }
}
