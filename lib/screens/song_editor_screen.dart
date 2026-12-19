import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../audio_import.dart';
import '../bpm_detect.dart';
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
  late final TextEditingController _bpm = TextEditingController(text: fmtBpm(widget.song.bpmExact));
  late final TextEditingController _offset = TextEditingController(text: '${widget.song.offsetMs}');
  late final TextEditingController _notes = TextEditingController(text: widget.song.notes);
  late final TextEditingController _chart = TextEditingController(text: widget.song.chart);
  late int _beats = widget.song.beatsPerBar;
  late int _countIn = widget.song.countInBars;
  late int _capo = widget.song.capo;
  late int _subdivision = widget.song.subdivision;
  late bool _clickBefore1 = widget.song.clickBefore1;
  late final List<Track> _tracks = List.of(widget.song.tracks);
  bool _busy = false;
  bool _detecting = false;
  final List<DateTime> _taps = [];

  @override
  void dispose() {
    for (final c in [_title, _artist, _key, _bpm, _offset, _notes, _chart]) {
      c.dispose();
    }
    super.dispose();
  }

  double? get _bpmValue => double.tryParse(_bpm.text.trim().replaceAll(',', '.'));

  Future<void> _importTracks() async {
    setState(() => _busy = true);
    try {
      final res = await pickAndImportAudio(widget.scope.lib);
      if (res == null || !mounted) return;
      final wasEmpty = _tracks.isEmpty;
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
      // Lagu yang sebelumnya belum punya audio: langsung deteksi BPM.
      if (wasEmpty && res.ok.isNotEmpty && mounted) await _detect();
    } catch (e) {
      if (mounted) await _showMessage('Import gagal', e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Track yang dianalisis: track pertama yang ke PA (backing), kalau tidak ada pakai track pertama.
  Track? get _analysisTrack {
    if (_tracks.isEmpty) return null;
    return _tracks.firstWhere((t) => !t.toInEar, orElse: () => _tracks.first);
  }

  Future<void> _detect() async {
    final t = _analysisTrack;
    if (t == null) {
      await _showMessage('Belum ada audio', 'Import backing track dulu, baru deteksi BPM.');
      return;
    }
    setState(() => _detecting = true);
    BpmResult? r;
    String? error;
    try {
      await widget.scope.engine.init();
      r = await detectBpm(t.path);
    } catch (e) {
      error = e.toString();
    } finally {
      if (mounted) setState(() => _detecting = false);
    }
    if (!mounted) return;
    if (r == null) {
      await _showMessage('Deteksi BPM gagal',
          error ?? 'Audio terlalu pendek (< 8 detik) atau tidak bisa dibaca. Isi BPM manual / pakai Tap.');
      return;
    }
    final result = r;
    final choice = await showDialog<double>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Hasil deteksi BPM'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Track: ${t.name}'),
          const SizedBox(height: 8),
          Text('${fmtBpm(result.bpm)} BPM',
              style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
          Text('Ketukan pertama di ${(result.offsetMs / 1000).toStringAsFixed(2)} detik'),
          Text('Keyakinan: ${result.confidenceText}'),
          const SizedBox(height: 12),
          const Text(
            'Ini estimasi. Kalau terasa 2x terlalu cepat / lambat, pilih ½ atau ×2.',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Batal')),
          TextButton(onPressed: () => Navigator.pop(c, result.bpm / 2), child: Text('½ = ${fmtBpm(result.bpm / 2)}')),
          TextButton(onPressed: () => Navigator.pop(c, result.bpm * 2), child: Text('×2 = ${fmtBpm(result.bpm * 2)}')),
          FilledButton(onPressed: () => Navigator.pop(c, result.bpm), child: const Text('Pakai')),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    setState(() {
      _bpm.text = fmtBpm(double.parse(choice.toStringAsFixed(2)));
      _offset.text = '${result.offsetMs}';
    });
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('BPM & offset diisi. Tekan Simpan, lalu tes di layar panggung.')));
  }

  /// Tap tempo: ketuk minimal 4x mengikuti ketukan lagu.
  void _tap() {
    final now = DateTime.now();
    if (_taps.isNotEmpty && now.difference(_taps.last).inMilliseconds > 2000) _taps.clear();
    _taps.add(now);
    if (_taps.length > 12) _taps.removeAt(0);
    if (_taps.length >= 4) {
      final totalMs = _taps.last.difference(_taps.first).inMicroseconds / 1000.0;
      final bpm = 60000 / (totalMs / (_taps.length - 1));
      setState(() => _bpm.text = bpm.toStringAsFixed(1));
    } else {
      setState(() {});
    }
  }

  void _scaleBpm(double f) {
    final v = _bpmValue;
    if (v == null) return;
    setState(() => _bpm.text = fmtBpm(double.parse((v * f).toStringAsFixed(2))));
  }

  void _nudgeOffset(int ms) {
    final v = int.tryParse(_offset.text.trim()) ?? 0;
    setState(() => _offset.text = '${v + ms}');
  }

  /// Geser offset sebanyak 1 ketukan (kalau click jatuh di ketukan 2/4, bukan 1).
  void _shiftBeat(int dir) {
    final b = _bpmValue;
    if (b == null || b <= 0) return;
    _nudgeOffset((dir * 60000 / b).round());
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
    final bpm = _bpmValue ?? 0;
    if (bpm < 30 || bpm > 300) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('BPM harus 30–300')));
      return;
    }
    final offset = int.tryParse(_offset.text.trim());
    if (offset == null || offset < -10000 || offset > 120000) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Offset harus angka (ms), antara -10000 dan 120000')));
      return;
    }
    final s = widget.song
      ..title = _title.text.trim().isEmpty ? 'Tanpa Judul' : _title.text.trim()
      ..artist = _artist.text.trim()
      ..songKey = _key.text.trim().isEmpty ? 'C' : _key.text.trim()
      ..bpmExact = double.parse(bpm.toStringAsFixed(2))
      ..offsetMs = offset
      ..subdivision = _subdivision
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

  Widget _tempoCard() {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Tempo & sinkron click', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _bpm,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'BPM (boleh desimal, mis. 68.25)'),
              ),
            ),
            const SizedBox(width: 8),
            _detecting
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                : FilledButton.tonalIcon(
                    onPressed: _busy ? null : _detect,
                    icon: const Icon(Icons.auto_fix_high),
                    label: const Text('Deteksi'),
                  ),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            OutlinedButton(
              onPressed: _tap,
              child: Text(_taps.length < 4 ? 'TAP (${_taps.length}/4)' : 'TAP'),
            ),
            OutlinedButton(onPressed: () => _scaleBpm(0.5), child: const Text('½')),
            OutlinedButton(onPressed: () => _scaleBpm(2), child: const Text('×2')),
          ]),
          const SizedBox(height: 8),
          _dropdown('Subdivisi click', _subdivision, const [1, 2, 3, 4], (x) => _subdivision = x,
              text: (x) => subdivisionLabels[x] ?? '$x'),
          const SizedBox(height: 4),
          TextField(
            controller: _offset,
            keyboardType: const TextInputType.numberWithOptions(signed: true),
            decoration: const InputDecoration(
              labelText: 'Offset ketukan 1 (ms)',
              helperText: 'Posisi ketukan 1 di file audio. Click telat → kecilkan. Click duluan → besarkan.',
              helperMaxLines: 3,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            OutlinedButton(onPressed: () => _nudgeOffset(-10), child: const Text('-10 ms')),
            OutlinedButton(onPressed: () => _nudgeOffset(10), child: const Text('+10 ms')),
            OutlinedButton(onPressed: () => _shiftBeat(-1), child: const Text('-1 ketukan')),
            OutlinedButton(onPressed: () => _shiftBeat(1), child: const Text('+1 ketukan')),
          ]),
        ]),
      ),
    );
  }

  List<Widget> _form() => [
        TextField(controller: _title, decoration: const InputDecoration(labelText: 'Judul')),
        TextField(controller: _artist, decoration: const InputDecoration(labelText: 'Artis (opsional)')),
        TextField(controller: _key, decoration: const InputDecoration(labelText: 'Key (mis. G)')),
        _tempoCard(),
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
          'Format: ${pickableExt.join(', ')}. Semua stem harus sama panjang & mulai bersamaan. '
          'BPM & offset bisa diisi otomatis lewat tombol Deteksi.',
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
                width: 400,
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
