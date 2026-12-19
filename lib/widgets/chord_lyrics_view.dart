import 'package:flutter/material.dart';

import '../chord.dart';
import '../models.dart';
import '../theme.dart';

/// Lirik + chord per section. Section aktif disorot dan otomatis di-scroll
/// (scroll diatur oleh StageScreen lewat [sectionKeys]).
class ChordLyricsView extends StatelessWidget {
  const ChordLyricsView({
    super.key,
    required this.sections,
    required this.sectionKeys,
    required this.current,
    required this.skipped,
    required this.transpose,
    required this.showChords,
    required this.fontSize,
    required this.onTapSection,
    required this.controller,
  });

  final List<Section> sections;
  final List<GlobalKey> sectionKeys;
  final int current;
  final Set<int> skipped;
  final int transpose;
  final bool showChords;
  final double fontSize;
  final void Function(int) onTapSection;
  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 200),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < sections.length; i++)
            KeyedSubtree(
              key: i < sectionKeys.length ? sectionKeys[i] : null,
              child: _section(i),
            ),
        ],
      ),
    );
  }

  Widget _section(int i) {
    final sec = sections[i];
    final isCur = i == current;
    final skip = skipped.contains(i);
    final color = sectionColor(sec.name);
    return Opacity(
      opacity: skip ? 0.35 : 1.0,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isCur ? color.withValues(alpha: 0.18) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border(left: BorderSide(color: color, width: isCur ? 6.0 : 3.0)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: () => onTapSection(i),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  '${sec.name.toUpperCase()}  ·  ${sec.bars} bar${skip ? '  ·  SKIP' : ''}',
                  style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: fontSize * 0.6),
                ),
              ),
            ),
            for (final line in sec.lines) _line(line),
          ],
        ),
      ),
    );
  }

  Widget _line(String line) {
    final lyricStyle = TextStyle(fontSize: fontSize, height: 1.15);
    final chordStyle = TextStyle(fontSize: fontSize * 0.8, color: kChord, fontWeight: FontWeight.bold);
    if (line.trim().isEmpty) return SizedBox(height: fontSize * 0.5);
    final segs = parseChordLine(line, transpose);
    final hasChord = segs.any((s) => s.chord.isNotEmpty);
    if (!showChords || !hasChord) {
      final text = segs.map((s) => s.lyric).join();
      if (text.trim().isEmpty) return const SizedBox.shrink();
      return Text(text, style: lyricStyle);
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.end,
        children: [
          for (final s in segs)
            Padding(
              padding: EdgeInsets.only(right: s.lyric.trim().isEmpty ? 14.0 : 0.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.chord.isEmpty ? ' ' : s.chord, style: chordStyle),
                  Text(s.lyric.isEmpty ? ' ' : s.lyric, style: lyricStyle),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
