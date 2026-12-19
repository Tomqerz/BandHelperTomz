import 'package:flutter/material.dart';

import '../theme.dart';

/// Titik ketukan: titik pertama = ketukan 1 (aksen).
class BeatIndicator extends StatelessWidget {
  const BeatIndicator({super.key, required this.beats, required this.current, required this.countIn});

  final int beats;
  final int current; // 1..beats, 0 = diam
  final bool countIn;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= beats; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 60),
            width: 16,
            height: 16,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i == current
                  ? (i == 1 ? (countIn ? kWarn : kAccent) : Colors.white)
                  : Colors.white12,
            ),
          ),
      ],
    );
  }
}
