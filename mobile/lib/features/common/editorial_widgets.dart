import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Soft pill chip matching the warm organic reference design.
class EditorialChip extends StatelessWidget {
  final String label;
  final Color? dotColor;
  final bool selected;
  final VoidCallback? onTap;

  const EditorialChip({
    super.key,
    required this.label,
    this.dotColor,
    this.selected = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = selected ? AppColors.primary : AppColors.chip;
    final fg = selected ? Colors.white : AppColors.ink;
    final borderColor = selected ? AppColors.primary : AppColors.border;

    final chip = AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(9999),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dotColor != null) ...[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: selected ? Colors.white : dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 7),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: fg,
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return chip;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9999),
      child: chip,
    );
  }
}

/// Minimalist open-book hairline mark drawn in olive ink.
class MinimalOpenBookMark extends StatelessWidget {
  final double size;
  const MinimalOpenBookMark({super.key, this.size = 76});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.surface,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.border, width: 1),
      ),
      child: CustomPaint(
        painter: _EditorialBookPainter(),
      ),
    );
  }
}

class _EditorialBookPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final cy = h * 0.52;

    final stroke = Paint()
      ..color = AppColors.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fill = Paint()
      ..color = AppColors.well
      ..style = PaintingStyle.fill;

    final left = Path()
      ..moveTo(cx, cy - h * 0.13)
      ..quadraticBezierTo(cx - w * 0.14, cy - h * 0.21, cx - w * 0.29, cy - h * 0.13)
      ..lineTo(cx - w * 0.29, cy + h * 0.15)
      ..quadraticBezierTo(cx - w * 0.14, cy + h * 0.08, cx, cy + h * 0.17)
      ..close();

    final right = Path()
      ..moveTo(cx, cy - h * 0.13)
      ..quadraticBezierTo(cx + w * 0.14, cy - h * 0.21, cx + w * 0.29, cy - h * 0.13)
      ..lineTo(cx + w * 0.29, cy + h * 0.15)
      ..quadraticBezierTo(cx + w * 0.14, cy + h * 0.08, cx, cy + h * 0.17)
      ..close();

    canvas.drawPath(left, fill);
    canvas.drawPath(right, fill);
    canvas.drawPath(left, stroke);
    canvas.drawPath(right, stroke);

    final rule = Paint()
      ..color = AppColors.textMuted.withValues(alpha: 0.55)
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;

    for (final dy in [-0.03, 0.04]) {
      canvas.drawLine(
        Offset(cx - w * 0.22, cy + h * dy),
        Offset(cx - w * 0.08, cy + h * (dy + 0.015)),
        rule,
      );
      canvas.drawLine(
        Offset(cx + w * 0.08, cy + h * (dy + 0.015)),
        Offset(cx + w * 0.22, cy + h * dy),
        rule,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
