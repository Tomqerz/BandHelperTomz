import 'package:flutter/material.dart';

const kAccent = Color(0xFF2EC4B6);
const kWarn = Color(0xFFFF9F1C);
const kDanger = Color(0xFFE63946);
const kBg = Color(0xFF0B0F14);
const kPanel = Color(0xFF151B23);
const kChord = Color(0xFFFFC857);

ThemeData buildTheme() => ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: kAccent, brightness: Brightness.dark),
      scaffoldBackgroundColor: kBg,
    );

/// Warna otomatis per jenis section (dipakai section bar & lirik).
Color sectionColor(String name) {
  final n = name.toLowerCase();
  if (n.contains('pre')) return const Color(0xFFF4A261);
  if (n.contains('chorus') || n.contains('reff')) return const Color(0xFF2A9D8F);
  if (n.contains('verse') || n.contains('bait')) return const Color(0xFF3A86FF);
  if (n.contains('bridge')) return const Color(0xFF9B5DE5);
  if (n.contains('instru') || n.contains('solo') || n.contains('interlude')) {
    return const Color(0xFFE76F51);
  }
  if (n.contains('intro') || n.contains('outro') || n.contains('ending') || n.contains('tag')) {
    return const Color(0xFF6C757D);
  }
  return const Color(0xFF495057);
}
