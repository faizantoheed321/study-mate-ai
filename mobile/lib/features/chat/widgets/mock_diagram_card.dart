import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Calm flat flowchart card representing Nano Banana diagram output in Phase 1.
class MockDiagramCard extends StatelessWidget {
  final String title;
  const MockDiagramCard({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.well,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('VISUAL MAP', style: AppText.eyebrow()),
              const Spacer(),
              Text(
                'Diagram preview',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            title,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 88,
            width: double.infinity,
            child: CustomPaint(painter: _OrganicFlowPainter()),
          ),
          const SizedBox(height: 6),
          const Text(
            'Nano Banana diagram generation plugs in here during Phase 4.',
            style: TextStyle(fontSize: 11, color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}

class _OrganicFlowPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final labels = ['Raw\nTable', '1NF\nAtomic', '2NF\nFull Key', '3NF\nClean'];
    final dots = [
      AppColors.dotTerracotta,
      AppColors.dotPlum,
      AppColors.dotBlue,
      AppColors.primary,
    ];

    const count = 4;
    final gap = size.width * 0.045;
    final nodeW = (size.width - gap * (count - 1)) / count;
    final nodeH = size.height * 0.78;
    final top = (size.height - nodeH) / 2;

    final arrow = Paint()
      ..color = AppColors.textMuted
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < count; i++) {
      final left = i * (nodeW + gap);
      final rrect = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, top, nodeW, nodeH),
        const Radius.circular(12),
      );

      canvas.drawRRect(rrect, Paint()..color = AppColors.surface);
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = i == count - 1 ? AppColors.primary : AppColors.border
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );

      // Tiny colored dot marker at top center of each node
      canvas.drawCircle(
        Offset(left + nodeW / 2, top + 12),
        3.2,
        Paint()..color = dots[i],
      );

      final tp = TextPainter(
        text: TextSpan(
          text: labels[i],
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: AppColors.ink,
            height: 1.28,
          ),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: nodeW - 8);

      tp.paint(
        canvas,
        Offset(
          left + (nodeW - tp.width) / 2,
          top + 20 + ((nodeH - 22) - tp.height) / 2,
        ),
      );

      if (i < count - 1) {
        final x1 = left + nodeW + 3;
        final x2 = left + nodeW + gap - 3;
        final y = top + nodeH / 2;
        canvas.drawLine(Offset(x1, y), Offset(x2, y), arrow);
        canvas.drawLine(Offset(x2 - 4, y - 3.5), Offset(x2, y), arrow);
        canvas.drawLine(Offset(x2 - 4, y + 3.5), Offset(x2, y), arrow);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
