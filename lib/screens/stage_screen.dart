import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_scope.dart';
import '../chord.dart';
import '../engine.dart';
import '../models.dart';
import '../storage.dart';
import '../theme.dart';
import '../widgets/beat_indicator.dart';
import '../widgets/chord_lyrics_view.dart';
import '../widgets/mixer_panel.dart';
import '../widgets/section_bar.dart';
import 'song_editor_screen.dart';

/// Layar panggung.
/// Keyboard / pedal Bluetooth (page turner):
///   Spasi = Play/Stop · L = Loop · V = keluar loop/next section
///   → atau PageDown = lagu berikutnya · ← atau PageUp = lagu sebelumnya · Esc = PANIC
class StageScreen extends StatefulWidget {
  const StageScreen({
    super.key,
    required this.scope,
    required this.songs,
    required this.index,
    this.title,
  });

  final AppScope scope;
  final List<Song> songs;
  final int index;
  final String? title;

  @override
  State<StageScreen> createState() => _StageScreenState();
}

class _StageScreenState extends State<StageScreen> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _scroll = ScrollController();
  late int _index = widget.index;
  List<GlobalKey> _keys = [];
  int _lastSection = -1;
  bool _loading = true;

  StageEngine get engine => widget.scope.engine;
  Library get lib => widget.scope.lib;
  Song get song => widget.songs[_index];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    engine.stop();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!_loading) setState(() => _loading = true);
    await engine.loadSong(song);
    _keys = List.generate(engine.sections.length, (_) => GlobalKey());
    _lastSection = -1;
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (!mounted) return;
    setState(() => _loading = false);
    if (engine.missingTracks.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Track tidak bisa dimuat: ${engine.missingTracks.join(', ')}')));
    }
  }

  void _go(int delta) {
    final n = _index + delta;
    if (n < 0 || n >= widget.songs.length) return;
    engine.stop();
    setState(() => _index = n);
    _load();
  }

  Future<void> _edit() async {
    engine.stop();
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => SongEditorScreen(scope: widget.scope, song: song)));
    if (!mounted) return;
    if (lib.songById(song.id) == null) {
      Navigator.pop(context); // lagu dihapus
      return;
    }
    _load();
  }

  void _autoScroll() {
    final cur = engine.currentSection;
    if (cur == _lastSection) return;
    _lastSection = cur;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (cur >= _keys.length) return;
      final ctx = _keys[cur].currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(ctx,
            duration: const Duration(milliseconds: 350), alignment: 0.1, curve: Curves.easeOut);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.space): engine.togglePlay,
        const SingleActivator(LogicalKeyboardKey.keyL): engine.toggleLoop,
        const SingleActivator(LogicalKeyboardKey.keyV): engine.vampExit,
        const SingleActivator(LogicalKeyboardKey.escape): engine.panic,
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => _go(1),
        const SingleActivator(LogicalKeyboardKey.pageDown): () => _go(1),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _go(-1),
        const SingleActivator(LogicalKeyboardKey.pageUp): () => _go(-1),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          key: _scaffoldKey,
          endDrawer: Drawer(width: 380, child: SafeArea(child: MixerPanel(engine: engine, lib: lib))),
          body: SafeArea(
            child: ListenableBuilder(
              listenable: Listenable.merge([engine, lib]),
              builder: (context, _) {
                if (_loading) return const Center(child: CircularProgressIndicator());
                _autoScroll();
                return Column(children: [
                  _topBar(),
                  _nextBar(),
                  Expanded(
                    child: ChordLyricsView(
                      sections: engine.sections,
                      sectionKeys: _keys,
                      current: engine.currentSection,
                      skipped: engine.skipped,
                      transpose: engine.transpose,
                      showChords: lib.settings.showChords,
                      fontSize: lib.settings.fontSize,
                      onTapSection: engine.selectSection,
                      controller: _scroll,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: SectionBar(engine: engine),
                  ),
                  _transport(),
                ]);
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _topBar() {
    final st = lib.settings;
    final running = engine.isRunning;
    final flash = st.beatFlash && running && engine.beatShown == 1;
    final key = transposeChord(song.songKey, engine.transpose);
    final shape = song.capo > 0 ? transposeChord(key, -song.capo) : null;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 80),
      padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
      decoration: BoxDecoration(
        color: flash
            ? (engine.state == EngineState.countIn ? kWarn : kAccent).withValues(alpha: 0.35)
            : kPanel,
      ),
      child: Row(children: [
        IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.pop(context)),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(song.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            Text(
              [
                if (widget.title != null) widget.title!,
                '${_index + 1}/${widget.songs.length}',
                if (song.artist.isNotEmpty) song.artist,
              ].join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: Colors.white60),
            ),
          ]),
        ),
        Flexible(
          flex: 2,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            reverse: true,
            child: Row(children: [
              _info('KEY', shape == null ? key : '$key (capo ${song.capo}: $shape)'),
              _info('BPM', engine.effectiveBpm.round().toString()),
              _info('BAR', '${engine.currentBar}/${engine.totalBars}'),
              const SizedBox(width: 8),
              BeatIndicator(
                beats: engine.bpb,
                current: engine.beatShown,
                countIn: engine.state == EngineState.countIn,
              ),
              IconButton(icon: const Icon(Icons.edit), tooltip: 'Edit lagu', onPressed: _edit),
              IconButton(
                icon: const Icon(Icons.tune),
                tooltip: 'Mixer',
                onPressed: () => _scaffoldKey.currentState?.openEndDrawer(),
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _info(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(label, style: const TextStyle(fontSize: 10, color: Colors.white54)),
          Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        ]),
      );

  Widget _nextBar() {
    final label = engine.state == EngineState.countIn
        ? 'COUNT-IN · ${engine.beatShown}'
        : engine.nextLabel;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      color: engine.loopOn ? kWarn.withValues(alpha: 0.25) : Colors.black,
      child: Row(children: [
        Expanded(
          child: Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        ),
        if (song.notes.trim().isNotEmpty)
          Flexible(
            child: Text('📝 ${song.notes.trim()}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, color: Colors.white70)),
          ),
      ]),
    );
  }

  Widget _transport() {
    final running = engine.isRunning;
    final st = lib.settings;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          IconButton.filledTonal(
            iconSize: 28,
            tooltip: 'Lagu sebelumnya',
            onPressed: _index > 0 ? () => _go(-1) : null,
            icon: const Icon(Icons.skip_previous),
          ),
          SizedBox(
            width: 140,
            height: 56,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: running ? kDanger : kAccent),
              onPressed: engine.ready ? engine.togglePlay : null,
              icon: Icon(running ? Icons.stop : Icons.play_arrow, size: 30),
              label: Text(running ? 'STOP' : 'PLAY', style: const TextStyle(fontSize: 18)),
            ),
          ),
          IconButton.filledTonal(
            iconSize: 28,
            tooltip: 'Lagu berikutnya',
            onPressed: _index < widget.songs.length - 1 ? () => _go(1) : null,
            icon: const Icon(Icons.skip_next),
          ),
          const SizedBox(width: 8),
          FilterChip(
            avatar: const Icon(Icons.repeat, size: 18),
            label: const Text('Loop (L)'),
            selected: engine.loopOn,
            onSelected: (_) => engine.toggleLoop(),
          ),
          ActionChip(
            avatar: const Icon(Icons.redo, size: 18),
            label: const Text('Next section (V)'),
            onPressed: running ? engine.vampExit : null,
          ),
          ActionChip(
            avatar: const Icon(Icons.warning_amber, size: 18, color: kDanger),
            label: const Text('PANIC'),
            onPressed: engine.panic,
          ),
          FilterChip(
            label: const Text('Chord'),
            selected: st.showChords,
            onSelected: (v) {
              st.showChords = v;
              lib.save();
            },
          ),
          _stepper(
            'Transpose',
            engine.transpose > 0 ? '+${engine.transpose}' : '${engine.transpose}',
            () => engine.setTranspose(engine.transpose - 1),
            () => engine.setTranspose(engine.transpose + 1),
          ),
          _stepper(
            'Tempo',
            '${(engine.tempo * 100).round()}%',
            running ? null : () => engine.setTempo(engine.tempo - 0.05),
            running ? null : () => engine.setTempo(engine.tempo + 0.05),
          ),
        ],
      ),
    );
  }

  Widget _stepper(String label, String value, VoidCallback? minus, VoidCallback? plus) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(color: kPanel, borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(icon: const Icon(Icons.remove), onPressed: minus, visualDensity: VisualDensity.compact),
        Column(mainAxisSize: MainAxisSize.min, children: [
          Text(label, style: const TextStyle(fontSize: 10, color: Colors.white54)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        ]),
        IconButton(icon: const Icon(Icons.add), onPressed: plus, visualDensity: VisualDensity.compact),
      ]),
    );
  }
}
