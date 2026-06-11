import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

/// Paints organic wave/blob shapes inspired by the reference design.
/// Creates flowing curves in the top-left corner with a decorative border line.
class TopLeftBlobPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // Main solid blob - top-left organic shape
    final mainPaint = Paint()
      ..color = AppColors.decorativeBlob1
      ..style = PaintingStyle.fill;

    final mainPath = Path();
    mainPath.moveTo(0, 0);
    mainPath.lineTo(size.width * 0.38, 0);
    mainPath.cubicTo(
      size.width * 0.32, size.height * 0.08,
      size.width * 0.28, size.height * 0.16,
      size.width * 0.22, size.height * 0.22,
    );
    mainPath.cubicTo(
      size.width * 0.14, size.height * 0.30,
      size.width * 0.08, size.height * 0.34,
      0, size.height * 0.42,
    );
    mainPath.close();
    canvas.drawPath(mainPath, mainPaint);

    // Decorative border/outline curve - slightly larger
    final borderPaint = Paint()
      ..color = AppColors.decorativeBorder.withValues(alpha: 0.4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;

    final borderPath = Path();
    borderPath.moveTo(0, size.height * 0.48);
    borderPath.cubicTo(
      size.width * 0.10, size.height * 0.38,
      size.width * 0.18, size.height * 0.32,
      size.width * 0.26, size.height * 0.24,
    );
    borderPath.cubicTo(
      size.width * 0.34, size.height * 0.14,
      size.width * 0.38, size.height * 0.06,
      size.width * 0.44, 0,
    );
    canvas.drawPath(borderPath, borderPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Paints organic wave/blob shapes for the bottom-left corner.
class BottomLeftBlobPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // Main solid blob - bottom-left organic shape
    final mainPaint = Paint()
      ..color = AppColors.decorativeBlob1
      ..style = PaintingStyle.fill;

    final mainPath = Path();
    mainPath.moveTo(0, size.height);
    mainPath.lineTo(size.width * 0.32, size.height);
    mainPath.cubicTo(
      size.width * 0.26, size.height * 0.92,
      size.width * 0.20, size.height * 0.86,
      size.width * 0.16, size.height * 0.80,
    );
    mainPath.cubicTo(
      size.width * 0.10, size.height * 0.72,
      size.width * 0.06, size.height * 0.66,
      0, size.height * 0.62,
    );
    mainPath.close();
    canvas.drawPath(mainPath, mainPaint);

    // Decorative border/outline curve
    final borderPaint = Paint()
      ..color = AppColors.decorativeBorder.withValues(alpha: 0.4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;

    final borderPath = Path();
    borderPath.moveTo(0, size.height * 0.56);
    borderPath.cubicTo(
      size.width * 0.08, size.height * 0.64,
      size.width * 0.14, size.height * 0.72,
      size.width * 0.20, size.height * 0.80,
    );
    borderPath.cubicTo(
      size.width * 0.28, size.height * 0.90,
      size.width * 0.34, size.height * 0.96,
      size.width * 0.40, size.height,
    );
    canvas.drawPath(borderPath, borderPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Paints organic wave/blob shapes for the bottom-right corner.
class BottomRightBlobPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final mainPaint = Paint()
      ..color = AppColors.decorativeBlob1
      ..style = PaintingStyle.fill;

    final mainPath = Path();
    mainPath.moveTo(size.width, size.height);
    mainPath.lineTo(size.width * 0.68, size.height);
    mainPath.cubicTo(
      size.width * 0.74, size.height * 0.92,
      size.width * 0.80, size.height * 0.86,
      size.width * 0.84, size.height * 0.80,
    );
    mainPath.cubicTo(
      size.width * 0.90, size.height * 0.72,
      size.width * 0.94, size.height * 0.66,
      size.width, size.height * 0.62,
    );
    mainPath.close();
    canvas.drawPath(mainPath, mainPaint);

    final borderPaint = Paint()
      ..color = AppColors.decorativeBorder.withValues(alpha: 0.4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;

    final borderPath = Path();
    borderPath.moveTo(size.width, size.height * 0.56);
    borderPath.cubicTo(
      size.width * 0.92, size.height * 0.64,
      size.width * 0.86, size.height * 0.72,
      size.width * 0.80, size.height * 0.80,
    );
    borderPath.cubicTo(
      size.width * 0.72, size.height * 0.90,
      size.width * 0.66, size.height * 0.96,
      size.width * 0.60, size.height,
    );
    canvas.drawPath(borderPath, borderPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
