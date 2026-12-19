const _sharps = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'];
const _flats = ['C', 'Db', 'D', 'Eb', 'E', 'F', 'Gb', 'G', 'Ab', 'A', 'Bb', 'B'];

int? _noteIndex(String n) {
  var i = _sharps.indexOf(n);
  if (i >= 0) return i;
  i = _flats.indexOf(n);
  if (i >= 0) return i;
  const extra = {'Cb': 11, 'Fb': 4, 'E#': 5, 'B#': 0};
  return extra[n];
}

String _shiftNote(String note, int semis, bool preferFlat) {
  final i = _noteIndex(note);
  if (i == null) return note;
  final j = ((i + semis) % 12 + 12) % 12;
  return preferFlat ? _flats[j] : _sharps[j];
}

final _chordRe = RegExp(r'^([A-G](?:#|b)?)([^/]*)(?:/([A-G](?:#|b)?))?$');

/// Transpose satu chord, contoh: "D/F#" +2 -> "E/G#".
String transposeChord(String chord, int semis) {
  if (semis % 12 == 0) return chord;
  final m = _chordRe.firstMatch(chord.trim());
  if (m == null) return chord;
  final root = m.group(1)!;
  final preferFlat = root.length > 1 && root.endsWith('b');
  final out = StringBuffer(_shiftNote(root, semis, preferFlat))..write(m.group(2) ?? '');
  final bass = m.group(3);
  if (bass != null) out.write('/${_shiftNote(bass, semis, preferFlat)}');
  return out.toString();
}

class ChordSegment {
  ChordSegment(this.chord, this.lyric);
  final String chord;
  final String lyric;
}

/// "[G]Amazing [C]grace" -> [(G, "Amazing "), (C, "grace")]
List<ChordSegment> parseChordLine(String line, int semis) {
  final segs = <ChordSegment>[];
  final re = RegExp(r'\[([^\]]+)\]');
  var last = 0;
  var pending = '';
  for (final m in re.allMatches(line)) {
    final text = line.substring(last, m.start);
    if (text.isNotEmpty || pending.isNotEmpty) segs.add(ChordSegment(pending, text));
    pending = transposeChord(m.group(1)!, semis);
    last = m.end;
  }
  final tail = line.substring(last);
  if (tail.isNotEmpty || pending.isNotEmpty) segs.add(ChordSegment(pending, tail));
  return segs;
}
