import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../audio_import.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.scope});
  final AppScope scope;

  @override
  Widget build(BuildContext context) {
    final lib = scope.lib;
    final engine = scope.engine;
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListenableBuilder(
        listenable: lib,
        builder: (context, _) {
          final st = lib.settings;
          void changed() {
            lib.save();
            engine.applyMix();
          }

          return ListView(
            padding: const EdgeInsets.all(8),
            children: [
              const _Header('Output audio'),
              SwitchListTile(
                title: const Text('Mode stereo latihan'),
                subtitle: const Text(
                    'ON: semua suara di tengah (headphone/speaker biasa).\n'
                    'OFF: split — In-Ear (click, cue, guide) di satu sisi, PA di sisi lain.'),
                value: st.stereoPractice,
                onChanged: (v) {
                  st.stereoPractice = v;
                  changed();
                },
              ),
              SwitchListTile(
                title: const Text('In-Ear di kiri (PA di kanan)'),
                subtitle: const Text('Matikan untuk menukar: In-Ear kanan, PA kiri.'),
                value: st.inEarLeft,
                onChanged: st.stereoPractice
                    ? null
                    : (v) {
                        st.inEarLeft = v;
                        changed();
                      },
              ),
              const _Header('Click & cue'),
              SwitchListTile(
                title: const Text('Click aktif'),
                value: st.clickOn,
                onChanged: (v) {
                  st.clickOn = v;
                  changed();
                },
              ),
              ListTile(
                title: Text('Volume click: ${(st.clickVolume * 100).round()}%'),
                subtitle: Slider(
                  value: st.clickVolume.clamp(0.0, 1.5).toDouble(),
                  max: 1.5,
                  onChanged: (v) {
                    st.clickVolume = v;
                    lib.save();
                  },
                ),
              ),
              SwitchListTile(
                title: const Text('Cue suara (Verse, Chorus, one-two-three-four)'),
                value: st.cuesOn,
                onChanged: (v) {
                  st.cuesOn = v;
                  changed();
                },
              ),
              ListTile(
                title: Text('Volume cue: ${(st.cueVolume * 100).round()}%'),
                subtitle: Slider(
                  value: st.cueVolume.clamp(0.0, 1.5).toDouble(),
                  max: 1.5,
                  onChanged: (v) {
                    st.cueVolume = v;
                    lib.save();
                  },
                ),
              ),
              const _Header('Tampilan'),
              SwitchListTile(
                title: const Text('Kedip visual di ketukan 1'),
                value: st.beatFlash,
                onChanged: (v) {
                  st.beatFlash = v;
                  changed();
                },
              ),
              SwitchListTile(
                title: const Text('Tampilkan chord'),
                value: st.showChords,
                onChanged: (v) {
                  st.showChords = v;
                  changed();
                },
              ),
              ListTile(
                title: Text('Ukuran huruf lirik: ${st.fontSize.round()}'),
                subtitle: Slider(
                  value: st.fontSize.clamp(14.0, 48.0).toDouble(),
                  min: 14,
                  max: 48,
                  divisions: 34,
                  onChanged: (v) {
                    st.fontSize = v;
                    lib.save();
                  },
                ),
              ),
              const _Header('Info'),
              ListTile(
                title: const Text('Format audio yang didukung di perangkat ini'),
                subtitle: Text(pickableExt.join(', ')),
              ),
              ListTile(
                title: const Text('Folder data aplikasi'),
                subtitle: SelectableText(lib.baseDir.path),
              ),
              if (engine.initError != null)
                ListTile(
                  leading: const Icon(Icons.error, color: Colors.red),
                  title: const Text('Audio engine error'),
                  subtitle: Text(engine.initError!),
                ),
              const ListTile(title: Text('BandHelperTomz v1.0.0')),
            ],
          );
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
        child: Text(text.toUpperCase(),
            style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white60, fontSize: 12)),
      );
}
