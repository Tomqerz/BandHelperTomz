import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_soloud/flutter_soloud.dart';

/// Hasil deteksi tempo. Semua angka adalah ESTIMASI — selalu cek dengan telinga.
class BpmResult {
  const BpmResult({required this.bpm, required this.offsetMs, required this.confidence});

  /// Tempo hasil deteksi, 2 angka desimal (mis. 68.25).
  final double bpm;

  /// Waktu (ms) di file audio tempat ketukan pertama terdeteksi.
  final int offsetMs;

  /// 0..1. Di bawah ~0.3 artinya ritme kurang jelas (lagu rubato/ballad bebas).
  final double confidence;

  String get confidenceText {
    if (confidence >= 0.6) return 'tinggi';
    if (confidence >= 0.3) return 'sedang';
    return 'rendah';
  }
}

/// Resolusi envelope: 200 titik per detik (1 titik = 5 ms).
const double _fps = 200;

/// Maksimal durasi yang dianalisis (detik). Cukup untuk tempo yang presisi.
const double _maxSeconds = 240;

/// Deteksi BPM + ketukan pertama dari file audio di [path].
/// Mengembalikan null kalau file gagal dibaca atau terlalu pendek (< 8 detik).
Future<BpmResult?> detectBpm(String path) async {
  final sl = SoLoud.instance;
  if (!sl.isInitialized) await sl.init();

  // 1) Ambil durasi file.
  final src = await sl.loadFile(path);
  final lenSec = sl.getLength(src).inMicroseconds / 1e6;
  await sl.disposeSource(src);
  if (lenSec < 8) return null;

  final endSec = math.min(lenSec, _maxSeconds);
  final n = (endSec * _fps).floor();

  // 2) Envelope RMS (average: true = RMS semua channel per 5 ms).
  final Float32List rms = await sl.readSamplesFromFile(
    path,
    n,
    startTime: 0,
    endTime: endSec,
    average: true,
  );
  final fps = rms.length / endSec;

  // 3) Analisis di isolate terpisah supaya UI tidak macet.
  return compute(_analyze, _Job(rms, fps));
}

class _Job {
  _Job(this.rms, this.fps);
  final Float32List rms;
  final double fps;
}

BpmResult? _analyze(_Job job) {
  final rms = job.rms;
  final fps = job.fps;
  final n = rms.length;
  if (n < fps * 8) return null;

  // Onset strength: kenaikan energi (log) dibanding 2 frame sebelumnya.
  final l = Float64List(n);
  for (var i = 0; i < n; i++) {
    l[i] = math.log(1e-5 + rms[i].abs());
  }
  var o = Float64List(n);
  for (var i = 2; i < n; i++) {
    final d = l[i] - l[i - 2];
    o[i] = d > 0 ? d : 0;
  }

  // Buang rata-rata lokal (±0.25 s) supaya yang tersisa hanya "pukulan".
  final w = (fps * 0.25).round();
  final pref = Float64List(n + 1);
  for (var i = 0; i < n; i++) {
    pref[i + 1] = pref[i] + o[i];
  }
  final m = Float64List(n);
  for (var i = 0; i < n; i++) {
    final a = math.max(0, i - w);
    final b = math.min(n, i + w + 1);
    final v = o[i] - (pref[b] - pref[a]) / (b - a);
    m[i] = v > 0 ? v : 0;
  }
  // Haluskan 3-tap.
  o = Float64List(n);
  for (var i = 1; i < n - 1; i++) {
    o[i] = 0.25 * m[i - 1] + 0.5 * m[i] + 0.25 * m[i + 1];
  }

  // Autokorelasi untuk tempo 45..220 BPM.
  final minLag = (fps * 60 / 220).floor();
  final maxLag = (fps * 60 / 45).ceil();
  if (maxLag + 2 >= n) return null;
  final r = Float64List(maxLag + 2);
  for (var lag = minLag; lag <= maxLag + 1; lag++) {
    var acc = 0.0;
    for (var i = 0; i < n - lag; i++) {
      acc += o[i] * o[i + lag];
    }
    r[lag] = acc / (n - lag);
  }

  var best = -1;
  var bestV = -1.0;
  for (var lag = minLag + 1; lag <= maxLag; lag++) {
    if (r[lag] < r[lag - 1] || r[lag] < r[lag + 1]) continue;
    final bpm = 60 * fps / lag;
    final lg = math.log(bpm / 100) / math.ln2;
    final prior = math.exp(-0.5 * lg * lg);
    final v = r[lag] * prior;
    if (v > bestV) {
      bestV = v;
      best = lag;
    }
  }
  if (best < 0) return null;

  // Interpolasi parabola untuk lag pecahan.
  final a = r[best - 1], b = r[best], c = r[best + 1];
  final den = a - 2 * b + c;
  var d = den != 0 ? 0.5 * (a - c) / den : 0.0;
  d = d.clamp(-0.5, 0.5).toDouble();
  final bpm0 = 60 * fps / (best + d);

  // Penyempurnaan: cari BPM (±1.5, langkah 0.02) + fase yang paling pas dengan pukulan.
  double bestBpm = bpm0, bestScore = -1, bestPhase = 0, bestMean = 1;
  for (var cand = bpm0 - 1.5; cand <= bpm0 + 1.5; cand += 0.02) {
    final p = 60 * fps / cand;
    var tot = 0.0;
    var cnt = 0;
    for (var ph = 0.0; ph < p; ph += 1.0) {
      var sc = 0.0;
      var k = 0;
      for (var pos = ph; pos < n - 1; pos += p) {
        final i = pos.floor();
        final f = pos - i;
        sc += o[i] * (1 - f) + o[i + 1] * f;
        k++;
      }
      if (k > 0) sc /= k;
      tot += sc;
      cnt++;
      if (sc > bestScore) {
        bestScore = sc;
        bestBpm = cand;
        bestPhase = ph;
        bestMean = tot / cnt;
      }
    }
    if (cnt > 0 && bestBpm == cand) bestMean = tot / cnt;
  }

  // Ketukan pertama = titik grid pertama di sekitar pukulan kuat pertama.
  final p = 60 * fps / bestBpm;
  var mx = 0.0;
  for (final v in o) {
    if (v > mx) mx = v;
  }
  var start = 0;
  for (var i = 0; i < n; i++) {
    if (o[i] > mx * 0.3) {
      start = i;
      break;
    }
  }
  var first = bestPhase;
  while (first < start - 0.15 * p) {
    first += p;
  }

  final conf = bestMean > 0 ? ((bestScore / bestMean - 1) / 4).clamp(0.0, 1.0) : 0.0;
  return BpmResult(
    bpm: double.parse(bestBpm.toStringAsFixed(2)),
    offsetMs: (first / fps * 1000).round(),
    confidence: conf.toDouble(),
  );
}

/// Format BPM: 68 -> "68", 68.25 -> "68.25".
String fmtBpm(double v) {
  if ((v - v.roundToDouble()).abs() < 0.005) return v.round().toString();
  return v.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '');
}
