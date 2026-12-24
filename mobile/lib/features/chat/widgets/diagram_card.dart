import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/study_models.dart';

class DiagramCard extends StatelessWidget {
  final String title;
  final String? imageBase64;
  final List<DiagramNodeItem> nodes;

  const DiagramCard({
    super.key,
    required this.title,
    this.imageBase64,
    this.nodes = const [],
  });

  Uint8List? _decodeImage() {
    if (imageBase64 == null || imageBase64!.isEmpty) return null;
    try {
      return base64Decode(imageBase64!);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final imgBytes = _decodeImage();
    final effectiveNodes = nodes.isNotEmpty
        ? nodes
        : const [
            DiagramNodeItem(label: 'Core Concept', subtitle: 'Key terms'),
            DiagramNodeItem(label: 'Structure', subtitle: 'Components'),
            DiagramNodeItem(label: 'Process', subtitle: 'How it links'),
            DiagramNodeItem(label: 'Takeaway', subtitle: 'Exam focus'),
          ];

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
                imgBytes != null ? 'Nano Banana diagram' : 'Concept flow',
                style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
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
          const SizedBox(height: 12),
          if (imgBytes != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.memory(
                imgBytes,
                width: double.infinity,
                fit: BoxFit.contain,
              ),
            )
          else
            SizedBox(
              height: 98,
              width: double.infinity,
              child: CustomPaint(
                painter: _DynamicFlowPainter(nodes: effectiveNodes),
              ),
            ),
        ],
      ),
    );
  }
}

class _DynamicFlowPainter extends CustomPainter {
  final List<DiagramNodeItem> nodes;
  _DynamicFlowPainter({required this.nodes});

  @override
  void paint(Canvas canvas, Size size) {
    final visible = nodes.take(4).toList();
    if (visible.isEmpty) return;

    final dots = [
      AppColors.dotTerracotta,
      AppColors.dotPlum,
      AppColors.dotBlue,
      AppColors.primary,
    ];

    final count = visible.length;
    final gap = size.width * 0.04;
    final nodeW = (size.width - gap * (count - 1)) / count;
    final nodeH = size.height * 0.86;
    final top = (size.height - nodeH) / 2;

    final arrow = Paint()
      ..color = AppColors.textMuted
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < count; i++) {
      final node = visible[i];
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

      canvas.drawCircle(
        Offset(left + nodeW / 2, top + 12),
        3.2,
        Paint()..color = dots[i % dots.length],
      );

      final titleTp = TextPainter(
        text: TextSpan(
          text: node.label,
          style: const TextStyle(
            fontSize: 11.2,
            fontWeight: FontWeight.w600,
            color: AppColors.ink,
            height: 1.2,
          ),
        ),
        textAlign: TextAlign.center,
        maxLines: 2,
        ellipsis: '…',
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: nodeW - 10);

      final subTp = TextPainter(
        text: TextSpan(
          text: node.subtitle,
          style: const TextStyle(
            fontSize: 9.8,
            color: AppColors.textSecondary,
            height: 1.2,
          ),
        ),
        textAlign: TextAlign.center,
        maxLines: 2,
        ellipsis: '…',
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: nodeW - 10);

      final totalH = titleTp.height + (node.subtitle.isNotEmpty ? 4 + subTp.height : 0);
      final startY = top + 18 + ((nodeH - 22) - totalH) / 2;

      titleTp.paint(
        canvas,
        Offset(left + (nodeW - titleTp.width) / 2, startY),
      );
      if (node.subtitle.isNotEmpty) {
        subTp.paint(
          canvas,
          Offset(left + (nodeW - subTp.width) / 2, startY + titleTp.height + 4),
        );
      }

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
  bool shouldRepaint(covariant _DynamicFlowPainter oldDelegate) =>
      oldDelegate.nodes != nodes;
}
