import 'package:flutter/material.dart';

import '../engine.dart';
import '../models.dart';
import '../storage.dart';
import '../theme.dart';

/// Mixer: click/cue + volume, pan, mute, solo dan routing PA/In-Ear per track.
class MixerPanel extends StatelessWidget {
  const MixerPanel({super.key, required this.engine, required this.lib});
  final StageEngine engine;
  final Library lib;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([engine, lib]),
      builder: (context, _) {
        final st = lib.settings;
        final tracks = engine.song?.tracks ?? const <Track>[];
        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Row(children: [
              const Text('MIXER', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const Spacer(),
              Text(st.stereoPractice ? 'Mode: Stereo latihan' : 'Mode: Split In-Ear/PA',
                  style: const TextStyle(fontSize: 12, color: Colors.white60)),
            ]),
            const SizedBox(height: 8),
            _clickStrip(st),
            const SizedBox(height: 8),
            if (tracks.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Lagu ini belum punya track audio.\nTambahkan lewat Edit lagu.',
                    style: TextStyle(color: Colors.white60)),
              ),
            for (final t in tracks) _trackStrip(t, st),
          ],
        );
      },
    );
  }

  Widget _clickStrip(AppSettings st) {
    return Card(
      color: kPanel,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(children: [
          Row(children: [
            const Icon(Icons.timer, color: kAccent),
            const SizedBox(width: 8),
            const Expanded(child: Text('CLICK', style: TextStyle(fontWeight: FontWeight.bold))),
            Switch(
              value: st.clickOn,
              onChanged: (v) {
                st.clickOn = v;
                lib.save();
              },
            ),
          ]),
          _slider('Vol', st.clickVolume, 0, 1.5, (v) => st.clickVolume = v),
          Row(children: [
            const Expanded(child: Text('Cue suara (Verse, Chorus...)')),
            Switch(
              value: st.cuesOn,
              onChanged: (v) {
                st.cuesOn = v;
                lib.save();
              },
            ),
          ]),
          _slider('Cue', st.cueVolume, 0, 1.5, (v) => st.cueVolume = v),
        ]),
      ),
    );
  }

  Widget _trackStrip(Track t, AppSettings st) {
    return Card(
      color: kPanel,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(children: [
          Row(children: [
            Expanded(
              child: Text(t.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
            if (!st.stereoPractice)
              ActionChip(
                label: Text(t.toInEar ? 'IN-EAR' : 'PA'),
                backgroundColor: t.toInEar ? kWarn.withValues(alpha: 0.4) : null,
                onPressed: () {
                  t.toInEar = !t.toInEar;
                  _changed();
                },
              ),
          ]),
          _slider('Vol', t.volume, 0, 1.5, (v) => t.volume = v),
          if (st.stereoPractice) _slider('Pan', t.pan, -1, 1, (v) => t.pan = v, showPercent: false),
          Row(children: [
            FilterChip(
              label: const Text('M'),
              selected: t.muted,
              selectedColor: kDanger.withValues(alpha: 0.6),
              onSelected: (v) {
                t.muted = v;
                _changed();
              },
            ),
            const SizedBox(width: 8),
            FilterChip(
              label: const Text('S'),
              selected: t.solo,
              selectedColor: kWarn.withValues(alpha: 0.6),
              onSelected: (v) {
                t.solo = v;
                _changed();
              },
            ),
          ]),
        ]),
      ),
    );
  }

  void _changed() {
    engine.applyMix();
    lib.save();
  }

  Widget _slider(String label, double value, double min, double max, void Function(double) set,
      {bool showPercent = true}) {
    final v = value.clamp(min, max).toDouble();
    return Row(children: [
      SizedBox(width: 36, child: Text(label, style: const TextStyle(fontSize: 12))),
      Expanded(
        child: Slider(
          value: v,
          min: min,
          max: max,
          onChanged: (x) {
            set(x);
            engine.applyMix();
          },
          onChangeEnd: (_) => lib.save(),
        ),
      ),
      SizedBox(
        width: 44,
        child: Text(
          showPercent ? '${(v * 100).round()}%' : v.toStringAsFixed(1),
          textAlign: TextAlign.right,
          style: const TextStyle(fontSize: 12),
        ),
      ),
    ]);
  }
}
