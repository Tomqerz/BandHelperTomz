import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_soloud/flutter_soloud.dart';

import 'models.dart';
import 'storage.dart';

enum EngineState { stopped, countIn, playing }

/// Engine panggung: click (+ subdivisi), count-in, cue suara, multitrack,
/// section jump/loop/skip.
///
/// Sinkronisasi click <-> backing track:
///   - BPM boleh desimal (mis. 68.25) supaya tidak "lari" pelan-pelan.
///   - Offset ketukan 1 (ms) = posisi ketukan pertama di file audio.
///   - Kunci ke audio: tiap awal bar, posisi audio dicek & click dikoreksi pelan.
///
/// Routing mode split (default):
///   - Click + cue + track "In-Ear"  -> sisi In-Ear (default KIRI)
///   - Track lainnya                 -> sisi PA (default KANAN)
/// Mode "Stereo latihan": semua ke tengah, pan per track bisa diatur.
class StageEngine extends ChangeNotifier {
  StageEngine(this.lib);

  final Library lib;
  final SoLoud _sl = SoLoud.instance;

  static const cueNames = [
    'intro', 'verse', 'pre_chorus', 'chorus', 'bridge', 'instrumental',
    'interlude', 'outro', 'tag', 'ending', 'one', 'two', 'three', 'four',
  ];

  /// true = click dikoreksi mengikuti posisi audio (disarankan).
  static const bool lockToAudio = true;

  AudioSource? _clickAccent;
  AudioSource? _click;
  AudioSource? _clickSub;
  final Map<String, AudioSource> _cues = {};
  String? initError;
  bool _ready = false;
  bool get ready => _ready;

  Song? song;
  List<Section> sections = [];
  List<int> sectionStart = [];
  int totalBeats = 0;
  Duration audioLength = Duration.zero;

  /// Section yang di-skip saat live (tekan lama di section bar).
  final Set<int> skipped = {};

  EngineState state = EngineState.stopped;
  int posBeat = 0;
  int startBeat = 0;
  int countInIndex = 0;

  /// Ketukan yang sedang tampil (1..bpb), 0 = diam.
  int beatShown = 0;
  bool loopOn = false;

  /// Section tujuan, dilompati di awal bar berikutnya.
  int? pendingJump;
  int transpose = 0;
  double tempo = 1.0;

  final Map<Track, AudioSource> _sources = {};
  final Map<Track, SoundHandle> _handles = {};
  final List<String> missingTracks = [];

  Timer? _timer;
  final Stopwatch _sw = Stopwatch();

  /// Waktu (µs, stopwatch) untuk tick berikutnya (ketukan atau subdivisi).
  double _nextUs = 0;
  int _subIndex = 0;

  /// Waktu (µs) untuk mulai audio; -1 = sudah jalan / tidak ada.
  double _unpauseAtUs = -1;
  bool _audioRunning = false;
  bool _firstSongBeat = false;
  bool _starting = false;

  int get bpb => song?.beatsPerBar ?? 4;
  double get bpmExact => song?.bpmExact ?? 80;
  int get bpm => bpmExact.round();
  int get subdivision => (song?.subdivision ?? 1).clamp(1, 4);
  double get effectiveBpm => bpmExact * tempo;
  double get _beatUs => 60000000 / effectiveBpm;
  double get _offsetSec => (song?.offsetMs ?? 0) / 1000.0;
  bool get isRunning => state != EngineState.stopped;

  // ---------------------------------------------------------------- init

  Future<void> init() async {
    if (_ready) return;
    try {
      if (!_sl.isInitialized) await _sl.init();
    } catch (e) {
      initError = 'Audio engine gagal start: $e';
      notifyListeners();
      return;
    }
    _clickAccent = await _tryAsset('assets/sounds/click_accent.wav');
    _click = await _tryAsset('assets/sounds/click.wav');
    _clickSub = await _tryAsset('assets/sounds/click_sub.wav');
    for (final n in cueNames) {
      final src = await _tryAsset('assets/sounds/cue_$n.wav');
      if (src != null) _cues[n] = src;
    }
    _ready = true;
    notifyListeners();
  }

  Future<AudioSource?> _tryAsset(String path) async {
    try {
      return await _sl.loadAsset(path);
    } catch (e) {
      debugPrint('Asset $path gagal dimuat: $e');
      return null;
    }
  }

  // ---------------------------------------------------------------- song

  Future<void> loadSong(Song s) async {
    stop();
    for (final src in _sources.values) {
      try {
        await _sl.disposeSource(src);
      } catch (_) {}
    }
    _sources.clear();
    missingTracks.clear();
    skipped.clear();

    song = s;
    transpose = 0;
    tempo = 1.0;
    startBeat = 0;
    posBeat = 0;
    beatShown = 0;
    audioLength = Duration.zero;

    if (_ready) {
      for (final t in s.tracks) {
        if (!File(t.path).existsSync()) {
          missingTracks.add(t.name);
          continue;
        }
        try {
          final src = await _sl.loadFile(t.path);
          _sources[t] = src;
          final len = _sl.getLength(src);
          if (len > audioLength) audioLength = len;
        } catch (_) {
          missingTracks.add(t.name);
        }
      }
    }
    rebuildSections();
    notifyListeners();
  }

  /// Hitung ulang posisi section. Kalau chart lebih pendek dari audio,
  /// ditambah section otomatis supaya lagu tidak berhenti di tengah.
  void rebuildSections() {
    final s = song;
    if (s == null) return;
    final list = s.chart.trim().isEmpty ? <Section>[] : List<Section>.of(s.sections);
    var beats = 0;
    for (final sec in list) {
      beats += sec.bars * s.beatsPerBar;
    }
    final musicSec = audioLength.inMicroseconds / 1e6 - s.offsetMs / 1000.0;
    final audioBeats = musicSec > 0 ? (musicSec * s.bpmExact / 60).ceil() : 0;
    if (audioBeats > beats) {
      final bars = ((audioBeats - beats) / s.beatsPerBar).ceil();
      list.add(Section(list.isEmpty ? 'Lagu' : 'Sisa lagu', bars, const <String>[], auto: true));
    }
    if (list.isEmpty) list.add(Section('Lagu', 8, const <String>[]));
    sections = list;
    sectionStart = [];
    var acc = 0;
    for (final sec in sections) {
      sectionStart.add(acc);
      acc += sec.bars * s.beatsPerBar;
    }
    totalBeats = acc;
    if (startBeat >= totalBeats) startBeat = 0;
  }

  int sectionOf(int beat) {
    var idx = 0;
    for (var i = 0; i < sectionStart.length; i++) {
      if (sectionStart[i] <= beat) idx = i;
    }
    return idx;
  }

  int sectionEnd(int i) => i + 1 < sectionStart.length ? sectionStart[i + 1] : totalBeats;

  int get _activeBeat => isRunning ? posBeat : startBeat;

  int get currentSection => sectionOf(_activeBeat);

  /// 0..1 progres di dalam section aktif.
  double get sectionProgress {
    if (sections.isEmpty || state != EngineState.playing) return 0;
    final i = currentSection;
    final len = sectionEnd(i) - sectionStart[i];
    if (len <= 0) return 0;
    return ((posBeat - sectionStart[i]) / len).clamp(0.0, 1.0);
  }

  int get barsLeftInSection {
    if (sections.isEmpty) return 0;
    final beat = _activeBeat;
    final left = sectionEnd(sectionOf(beat)) - beat;
    return (left / bpb).ceil();
  }

  int get currentBar => _activeBeat ~/ bpb + 1;
  int get totalBars => (totalBeats / bpb).ceil();

  /// Section berikutnya yang tidak di-skip setelah [cur].
  int _nextPlayable(int cur) {
    var t = cur + 1;
    while (t < sections.length && skipped.contains(t)) {
      t++;
    }
    return t;
  }

  int _nextTarget(int cur) => pendingJump ?? _nextPlayable(cur);

  String get nextLabel {
    if (sections.isEmpty) return '';
    final cur = currentSection;
    final left = barsLeftInSection;
    if (loopOn) return 'LOOP · ${sections[cur].name} · $left bar';
    final target = _nextTarget(cur);
    if (target >= sections.length) return 'Akhir lagu · $left bar lagi';
    return 'Next: ${sections[target].name} · $left bar lagi';
  }

  // ------------------------------------------------------------ controls

  /// Tap section: saat stop = mulai dari sana; saat jalan = lompat di bar berikutnya.
  void selectSection(int i) {
    if (i < 0 || i >= sections.length) return;
    if (isRunning) {
      pendingJump = i;
      loopOn = false;
    } else {
      startBeat = sectionStart[i];
    }
    notifyListeners();
  }

  void toggleSkip(int i) {
    if (i < 0 || i >= sections.length) return;
    if (!skipped.remove(i)) skipped.add(i);
    notifyListeners();
  }

  /// L: loop section yang sedang jalan.
  void toggleLoop() {
    loopOn = !loopOn;
    if (loopOn) pendingJump = null;
    notifyListeners();
  }

  /// V: keluar dari loop, pindah ke section berikutnya di bar berikutnya.
  void vampExit() {
    if (!isRunning) return;
    loopOn = false;
    pendingJump = _nextPlayable(currentSection);
    notifyListeners();
  }

  void setTranspose(int v) {
    transpose = v.clamp(-11, 11);
    notifyListeners();
  }

  /// Tempo latihan. Catatan: mengubah tempo juga mengubah pitch audio.
  void setTempo(double v) {
    tempo = double.parse(v.clamp(0.5, 1.25).toStringAsFixed(2));
    for (final h in _handles.values) {
      _sl.setRelativePlaySpeed(h, tempo);
    }
    notifyListeners();
  }

  double _volumeFor(Track t) {
    final anySolo = song?.tracks.any((x) => x.solo) ?? false;
    if (t.muted) return 0;
    if (anySolo && !t.solo) return 0;
    return t.volume;
  }

  double _panFor(Track t) {
    final st = lib.settings;
    if (st.stereoPractice) return t.pan;
    return t.toInEar ? st.inEarPan : st.paPan;
  }

  /// Dipanggil mixer setiap ada perubahan volume/pan/mute/solo/routing.
  void applyMix() {
    final s = song;
    if (s == null) return;
    for (final t in s.tracks) {
      final h = _handles[t];
      if (h == null) continue;
      _sl.setVolume(h, _volumeFor(t));
      _sl.setPan(h, _panFor(t));
    }
    notifyListeners();
  }

  /// Posisi (detik, waktu file audio) untuk ketukan [beat]. Bisa negatif
  /// kalau offset negatif.
  double _audioSecForBeat(int beat) => _offsetSec + beat * 60.0 / bpmExact;

  Future<void> start() async {
    final s = song;
    if (s == null || !_ready || isRunning || _starting) return;
    _starting = true;
    try {
      loopOn = false;
      pendingJump = null;
      posBeat = startBeat;

      final beatUs = _beatUs;
      final countInUs = s.countInBars * bpb * beatUs;
      final beatAudioSec = _audioSecForBeat(posBeat);
      // Waktu dinding (µs) dari detik-0 audio sampai ketukan ini, memperhitungkan tempo.
      final leadUs = beatAudioSec * 1e6 / tempo;

      double baseUs; // kapan count-in / click pertama mulai
      double unpauseUs; // kapan audio mulai
      double seekSec; // dari detik berapa audio mulai

      if (posBeat == 0) {
        // Mulai dari awal lagu: intro sebelum ketukan 1 tetap diputar.
        baseUs = leadUs > countInUs ? leadUs - countInUs : 0;
        unpauseUs = baseUs + countInUs - leadUs;
        seekSec = 0;
      } else {
        // Mulai dari tengah lagu: audio masuk tepat di ketukan pertama.
        baseUs = 0;
        unpauseUs = countInUs;
        seekSec = beatAudioSec;
        if (seekSec < 0) {
          unpauseUs += -seekSec * 1e6 / tempo;
          seekSec = 0;
        }
      }

      for (final t in s.tracks) {
        final src = _sources[t];
        if (src == null) continue;
        final SoundHandle h = _sl.play(src, volume: _volumeFor(t), pan: _panFor(t), paused: true);
        _sl.setRelativePlaySpeed(h, tempo);
        _sl.seek(h, Duration(microseconds: (seekSec * 1e6).round()));
        _handles[t] = h;
      }

      countInIndex = 0;
      _subIndex = 0;
      _firstSongBeat = true;
      _audioRunning = false;
      _unpauseAtUs = _handles.isEmpty ? -1 : unpauseUs;
      state = s.countInBars > 0 ? EngineState.countIn : EngineState.playing;
      _nextUs = baseUs;
      _sw
        ..reset()
        ..start();
      _timer = Timer.periodic(const Duration(milliseconds: 1), (_) => _tick());
      _tick();
    } finally {
      _starting = false;
    }
    notifyListeners();
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _sw.stop();
    for (final h in _handles.values) {
      _sl.stop(h);
    }
    _handles.clear();
    _audioRunning = false;
    _unpauseAtUs = -1;
    state = EngineState.stopped;
    loopOn = false;
    pendingJump = null;
    beatShown = 0;
    notifyListeners();
  }

  void togglePlay() {
    if (isRunning) {
      stop();
    } else {
      start();
    }
  }

  /// PANIC: hentikan semua suara, posisi kembali ke awal section saat ini.
  void panic() {
    final sec = sections.isEmpty ? 0 : sectionOf(posBeat);
    stop();
    startBeat = sectionStart.isEmpty ? 0 : sectionStart[sec];
    notifyListeners();
  }

  // ------------------------------------------------------------ timing

  void _tick() {
    if (!isRunning) return;
    final now = _sw.elapsedMicroseconds;

    if (_unpauseAtUs >= 0 && now >= _unpauseAtUs) {
      _unpauseAtUs = -1;
      for (final h in _handles.values) {
        _sl.setPause(h, false);
      }
      _audioRunning = true;
    }

    var guard = 0;
    while (isRunning && now >= _nextUs && guard < 16) {
      final sub = subdivision;
      if (_subIndex == 0) {
        _onBeat();
      } else {
        _playSubClick();
      }
      if (!isRunning) break;
      _subIndex = (_subIndex + 1) % sub;
      _nextUs += _beatUs / sub;
      guard++;
    }
  }

  void _playClick(bool accent) {
    final st = lib.settings;
    if (!st.clickOn) return;
    final src = accent ? _clickAccent : _click;
    if (src == null) return;
    _sl.play(src, volume: st.clickVolume, pan: st.inEarPan);
  }

  /// Click subdivisi (1/8, triplet, 1/16): lebih pelan dari ketukan utama.
  void _playSubClick() {
    final st = lib.settings;
    if (!st.clickOn) return;
    final src = _clickSub ?? _click;
    if (src == null) return;
    _sl.play(src, volume: st.clickVolume * (_clickSub != null ? 0.8 : 0.45), pan: st.inEarPan);
  }

  void _playCue(String key) {
    final st = lib.settings;
    if (!st.cuesOn) return;
    final src = _cues[key];
    if (src == null) return;
    _sl.play(src, volume: st.cueVolume, pan: st.inEarPan);
  }

  String? _cueKeyFor(String sectionName) {
    final n = sectionName.toLowerCase();
    if (n.contains('pre') && (n.contains('chorus') || n.contains('reff'))) return 'pre_chorus';
    if (n.contains('chorus') || n.contains('reff')) return 'chorus';
    if (n.contains('verse') || n.contains('bait')) return 'verse';
    if (n.contains('bridge')) return 'bridge';
    if (n.contains('intro')) return 'intro';
    if (n.contains('outro')) return 'outro';
    if (n.contains('instrumen') || n.contains('solo')) return 'instrumental';
    if (n.contains('interlude') || n.contains('musik')) return 'interlude';
    if (n.contains('tag')) return 'tag';
    if (n.contains('ending') || n.contains('coda')) return 'ending';
    return null;
  }

  void _seekAll(int beat) {
    var sec = _audioSecForBeat(beat);
    if (sec < 0) sec = 0;
    final t = Duration(microseconds: (sec * 1e6).round());
    for (final h in _handles.values) {
      _sl.seek(h, t);
    }
  }

  /// Bandingkan posisi audio asli dengan posisi yang seharusnya, lalu geser
  /// jadwal click sedikit (30%) supaya pelan-pelan nempel ke audio.
  void _correctDrift() {
    if (!lockToAudio || !_audioRunning || _handles.isEmpty) return;
    try {
      final h = _handles.values.first;
      final pos = _sl.getPosition(h).inMicroseconds / 1e6;
      final lenSec = audioLength.inMicroseconds / 1e6;
      if (pos <= 0.05 || pos >= lenSec - 0.3) return;
      final now = _sw.elapsedMicroseconds;
      final expected = _audioSecForBeat(posBeat) + (now - _nextUs) * tempo / 1e6;
      if (expected <= 0.05) return;
      final driftUs = (pos - expected) * 1e6 / tempo;
      final absUs = driftUs.abs();
      // < 4 ms: anggap pas. > 250 ms: kemungkinan seek/loop, abaikan.
      if (absUs < 4000 || absUs > 250000) return;
      _nextUs -= driftUs * 0.3;
    } catch (_) {
      // Handle audio sudah selesai/invalid: abaikan.
    }
  }

  void _onBeat() {
    final s = song;
    if (s == null) return;

    if (state == EngineState.countIn) {
      final totalCount = s.countInBars * bpb;
      final inBar = countInIndex % bpb;
      beatShown = inBar + 1;
      _playClick(inBar == 0);
      final lastBar = countInIndex >= totalCount - bpb;
      if (!s.clickBefore1 && lastBar && inBar < 4) {
        _playCue(const ['one', 'two', 'three', 'four'][inBar]);
      }
      countInIndex++;
      if (countInIndex >= totalCount) state = EngineState.playing;
      notifyListeners();
      return;
    }

    var jumped = false;
    final wasFirst = _firstSongBeat;
    if (_firstSongBeat) {
      _firstSongBeat = false;
    } else {
      final cur = sectionOf(posBeat);
      var next = posBeat + 1;

      if (loopOn && next == sectionEnd(cur)) {
        next = sectionStart[cur];
        jumped = true;
      } else if (pendingJump != null && next % bpb == 0) {
        final target = pendingJump!;
        pendingJump = null;
        next = target < sectionStart.length ? sectionStart[target] : totalBeats;
        jumped = next != posBeat + 1;
      } else if (next == sectionEnd(cur) && next < totalBeats) {
        // Masuk section berikutnya secara normal: lewati section yang di-skip.
        final target = _nextPlayable(cur);
        if (target != cur + 1) {
          next = target < sectionStart.length ? sectionStart[target] : totalBeats;
          jumped = true;
        }
      }

      if (next >= totalBeats) {
        stop();
        startBeat = 0;
        return;
      }
      posBeat = next;
      if (jumped) _seekAll(posBeat);
    }

    final inBar = posBeat % bpb;
    beatShown = inBar + 1;
    _playClick(inBar == 0);

    // Koreksi drift tiap awal bar (bukan saat baru saja lompat).
    if (inBar == 0 && !jumped && !wasFirst) _correctDrift();

    // Cue suara di awal bar terakhir sebelum pindah section.
    if (inBar == 0 && !loopOn) {
      final cur = sectionOf(posBeat);
      final barsLeft = (sectionEnd(cur) - posBeat) ~/ bpb;
      final target = _nextTarget(cur);
      if (barsLeft == 1 && target < sections.length) {
        final key = _cueKeyFor(sections[target].name);
        if (key != null) _playCue(key);
      }
    }
    notifyListeners();
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}
