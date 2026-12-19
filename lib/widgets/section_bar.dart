import 'package:flutter/material.dart';

import '../engine.dart';
import '../theme.dart';

/// Bar section di bawah layar Stage.
/// Tap = lompat ke section (di bar berikutnya). Tekan lama = skip / batal skip.
class SectionBar extends StatelessWidget {
  const SectionBar({super.key, required this.engine});
  final StageEngine engine;

  @override
  Widget build(BuildContext context) {
    final cur = engine.currentSection;
    return SizedBox(
      height: 58,
      child: Row(
        children: [
          for (var i = 0; i < engine.sections.length; i++)
            Expanded(
              flex: engine.sections[i].bars.clamp(1, 64),
              child: GestureDetector(
                onTap: () => engine.selectSection(i),
                onLongPress: () => engine.toggleSkip(i),
                child: _box(engine, i, i == cur),
              ),
            ),
        ],
      ),
    );
  }

  Widget _box(StageEngine e, int i, bool isCurrent) {
    final sec = e.sections[i];
    final skipped = e.skipped.contains(i);
    final pending = e.pendingJump == i;
    final base = sectionColor(sec.name);
    final color = skipped ? base.withValues(alpha: 0.25) : base.withValues(alpha: isCurrent ? 1.0 : 0.6);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: pending ? kWarn : (isCurrent ? Colors.white : Colors.transparent),
          width: pending || isCurrent ? 3.0 : 0.0,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          if (isCurrent)
            FractionallySizedBox(
              widthFactor: e.sectionProgress,
              heightFactor: 1,
              alignment: Alignment.centerLeft,
              child: Container(color: Colors.white24),
            ),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                skipped ? 'SKIP\n${sec.name}' : '${sec.name}\n${sec.bars} bar',
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
                  decoration: skipped ? TextDecoration.lineThrough : null,
                ),
              ),
            ),
          ),
          if (isCurrent && e.loopOn)
            const Positioned(right: 4, top: 4, child: Icon(Icons.repeat, size: 16)),
        ],
      ),
    );
  }
}
