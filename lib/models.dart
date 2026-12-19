import 'dart:math';

/// Satu bagian lagu, misal "Verse 1" selama 8 bar.
class Section {
  Section(this.name, this.bars, this.lines, {this.auto = false});
  final String name;
  final int bars;
  final List<String> lines;

  /// true = section dibuat otomatis untuk menutup sisa durasi audio.
  final bool auto;
}

/// Satu track audio (backing track / stem).
class Track {
  Track({
    required this.name,
    required this.path,
    this.volume = 1.0,
    this.pan = 0.0,
    this.muted = false,
    this.solo = false,
    this.toInEar = false,
  });

  String name;
  String path;
  double volume;

  /// Dipakai hanya di mode "Stereo latihan" (-1 kiri, 0 tengah, 1 kanan).
  double pan;
  bool muted;
  bool solo;

  /// true = dikirim ke sisi In-Ear (misal guide vocal), false = ke PA.
  bool toInEar;

  Map<String, dynamic> toJson() => {
        'name': name,
        'path': path,
        'volume': volume,
        'pan': pan,
        'muted': muted,
        'solo': solo,
        'toInEar': toInEar,
      };

  factory Track.fromJson(Map<String, dynamic> j) => Track(
        name: j['name'] as String? ?? 'Track',
        path: j['path'] as String? ?? '',
        volume: (j['volume'] as num?)?.toDouble() ?? 1.0,
        pan: (j['pan'] as num?)?.toDouble() ?? 0.0,
        muted: j['muted'] as bool? ?? false,
        solo: j['solo'] as bool? ?? false,
        toInEar: j['toInEar'] as bool? ?? false,
      );
}

/// Pilihan subdivisi click.
const subdivisionLabels = {
  1: '1/4 (ketukan saja)',
  2: '1/8',
  3: 'Triplet (1/8T)',
  4: '1/16',
};

class Song {
  Song({
    required this.id,
    required this.title,
    this.artist = '',
    this.songKey = 'C',
    this.capo = 0,
    num bpm = 80,
    this.beatsPerBar = 4,
    this.countInBars = 1,
    this.clickBefore1 = false,
    this.subdivision = 1,
    this.offsetMs = 0,
    this.chart = '',
    this.notes = '',
    List<Track>? tracks,
  })  : bpmExact = bpm.toDouble(),
        tracks = tracks ?? [];

  String id;
  String title;
  String artist;
  String songKey;
  int capo;

  /// Tempo presisi (boleh desimal, mis. 68.25).
  double bpmExact;

  /// Tempo dibulatkan, untuk tampilan.
  int get bpm => bpmExact.round();
  set bpm(int v) => bpmExact = v.toDouble();

  int beatsPerBar;
  int countInBars;

  /// Count-in hanya click (tanpa hitungan suara "one two three four").
  bool clickBefore1;

  /// 1 = 1/4, 2 = 1/8, 3 = triplet, 4 = 1/16.
  int subdivision;

  /// Posisi ketukan 1 di file audio (ms). 0 = audio langsung mulai di ketukan 1.
  int offsetMs;

  /// Format chart:
  ///   # Verse 1 | 8
  ///   [G]Ini lirik [C]dengan chord
  String chart;
  String notes;
  List<Track> tracks;

  List<Section> get sections => parseChart(chart);

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'artist': artist,
        'songKey': songKey,
        'capo': capo,
        'bpm': bpmExact,
        'beatsPerBar': beatsPerBar,
        'countInBars': countInBars,
        'clickBefore1': clickBefore1,
        'subdivision': subdivision,
        'offsetMs': offsetMs,
        'chart': chart,
        'notes': notes,
        'tracks': tracks.map((t) => t.toJson()).toList(),
      };

  factory Song.fromJson(Map<String, dynamic> j) => Song(
        id: j['id'] as String? ?? newId(),
        title: j['title'] as String? ?? 'Tanpa Judul',
        artist: j['artist'] as String? ?? '',
        songKey: j['songKey'] as String? ?? 'C',
        capo: (j['capo'] as num?)?.toInt() ?? 0,
        bpm: (j['bpm'] as num?)?.toDouble() ?? 80,
        beatsPerBar: (j['beatsPerBar'] as num?)?.toInt() ?? 4,
        countInBars: (j['countInBars'] as num?)?.toInt() ?? 1,
        clickBefore1: j['clickBefore1'] as bool? ?? false,
        subdivision: ((j['subdivision'] as num?)?.toInt() ?? 1).clamp(1, 4),
        offsetMs: (j['offsetMs'] as num?)?.toInt() ?? 0,
        chart: j['chart'] as String? ?? '',
        notes: j['notes'] as String? ?? '',
        tracks: ((j['tracks'] as List?) ?? [])
            .map((e) => Track.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
}

/// Setlist: Ibadah Minggu, Latihan Kamis, Gig Sabtu, dll.
class Setlist {
  Setlist({required this.id, required this.name, this.date = '', List<String>? songIds})
      : songIds = songIds ?? [];

  String id;
  String name;
  String date;
  List<String> songIds;

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'date': date, 'songIds': songIds};

  factory Setlist.fromJson(Map<String, dynamic> j) => Setlist(
        id: j['id'] as String? ?? newId(),
        name: j['name'] as String? ?? 'Setlist',
        date: j['date'] as String? ?? '',
        songIds: ((j['songIds'] as List?) ?? []).map((e) => e.toString()).toList(),
      );
}

class AppSettings {
  AppSettings({
    this.stereoPractice = false,
    this.inEarLeft = true,
    this.clickOn = true,
    this.clickVolume = 0.9,
    this.cuesOn = true,
    this.cueVolume = 1.0,
    this.beatFlash = true,
    this.showChords = true,
    this.fontSize = 24,
  });

  /// true = semua di tengah/stereo (latihan pakai headphone/speaker biasa).
  /// false = split: In-Ear (click, cue, guide) di satu sisi, PA di sisi lain.
  bool stereoPractice;
  bool inEarLeft;
  bool clickOn;
  double clickVolume;
  bool cuesOn;
  double cueVolume;
  bool beatFlash;
  bool showChords;
  double fontSize;

  double get inEarPan => stereoPractice ? 0.0 : (inEarLeft ? -1.0 : 1.0);
  double get paPan => stereoPractice ? 0.0 : (inEarLeft ? 1.0 : -1.0);

  Map<String, dynamic> toJson() => {
        'stereoPractice': stereoPractice,
        'inEarLeft': inEarLeft,
        'clickOn': clickOn,
        'clickVolume': clickVolume,
        'cuesOn': cuesOn,
        'cueVolume': cueVolume,
        'beatFlash': beatFlash,
        'showChords': showChords,
        'fontSize': fontSize,
      };

  factory AppSettings.fromJson(Map<String, dynamic> j) => AppSettings(
        stereoPractice: j['stereoPractice'] as bool? ?? false,
        inEarLeft: j['inEarLeft'] as bool? ?? true,
        clickOn: j['clickOn'] as bool? ?? true,
        clickVolume: (j['clickVolume'] as num?)?.toDouble() ?? 0.9,
        cuesOn: j['cuesOn'] as bool? ?? true,
        cueVolume: (j['cueVolume'] as num?)?.toDouble() ?? 1.0,
        beatFlash: j['beatFlash'] as bool? ?? true,
        showChords: j['showChords'] as bool? ?? true,
        fontSize: (j['fontSize'] as num?)?.toDouble() ?? 24,
      );
}

String newId() => '${DateTime.now().microsecondsSinceEpoch}${Random().nextInt(9999)}';

const defaultChart = '''# Intro | 4

# Verse 1 | 8

# Chorus | 8

# Outro | 4
''';

/// Parse chart menjadi daftar section.
List<Section> parseChart(String chart) {
  final result = <Section>[];
  String? name;
  var bars = 8;
  var lines = <String>[];
  final header = RegExp(r'^#\s*(.+?)\s*(?:\|\s*(\d+))?\s*$');

  for (final raw in chart.split('\n')) {
    final line = raw.trimRight();
    final m = header.firstMatch(line);
    if (m != null) {
      if (name != null) result.add(Section(name, bars, lines));
      name = m.group(1)!;
      bars = int.tryParse(m.group(2) ?? '') ?? 8;
      if (bars < 1) bars = 1;
      lines = <String>[];
    } else {
      if (name == null && line.trim().isEmpty) continue;
      name ??= 'Lagu';
      lines.add(line);
    }
  }
  if (name != null) result.add(Section(name, bars, lines));
  return result;
}

Song sampleSong() => Song(
      id: newId(),
      title: 'Contoh Lagu',
      artist: 'BandHelperTomz',
      songKey: 'G',
      bpm: 72,
      chart: '''# Intro | 4
[G] [D/F#] [Em] [C]

# Verse 1 | 8
[G]Ini adalah [D/F#]contoh lirik
[Em]Chord ditulis di [C]kurung siku

# Chorus | 8
[C]Bagian [G]chorus berwarna
[D]hijau saat di[Em]mainkan
[C]Tekan L untuk [G]loop
[D]Tekan V untuk ke[G]luar

# Outro | 4
[C] [D] [G]
''',
    );
