import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:gutbook/domain/models/diary_models.dart';
import 'package:gutbook/ui/core/theme/app_colors.dart';

class WaterGlassIcon extends StatelessWidget {
  const WaterGlassIcon({
    super.key,
    required this.filled,
    this.width = 18,
    this.height = 24,
  });

  final bool filled;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(width, height),
      painter: _WaterGlassPainter(filled: filled),
    );
  }
}

class _WaterGlassPainter extends CustomPainter {
  const _WaterGlassPainter({required this.filled});

  final bool filled;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final path = Path()
      ..moveTo(w * 0.12, h * 0.08)
      ..lineTo(w * 0.88, h * 0.08)
      ..lineTo(w * 0.76, h * 0.92)
      ..lineTo(w * 0.24, h * 0.92)
      ..close();

    final fillPaint = Paint()
      ..color = filled ? AppColors.waterGlassFill : AppColors.surface
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, fillPaint);

    if (filled) {
      final rimPath = Path()
        ..moveTo(w * 0.14, h * 0.16)
        ..lineTo(w * 0.86, h * 0.16);
      canvas.drawPath(
        rimPath,
        Paint()
          ..color = const Color(0xFF78B7F5)
          ..strokeWidth = 1.6
          ..style = PaintingStyle.stroke,
      );
    }

    final strokePaint = Paint()
      ..color = AppColors.ink
      ..strokeWidth = 1.7
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(path, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _WaterGlassPainter oldDelegate) =>
      oldDelegate.filled != filled;
}

class FeelingFaceIcon extends StatelessWidget {
  const FeelingFaceIcon({
    super.key,
    required this.feeling,
    this.size = 20,
  });

  final FeelingType feeling;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _FeelingFacePainter(feeling: feeling),
    );
  }
}

class _FeelingFacePainter extends CustomPainter {
  const _FeelingFacePainter({required this.feeling});

  final FeelingType feeling;

  Color get _bgColor {
    switch (feeling) {
      case FeelingType.good:
      case FeelingType.fine:
      case FeelingType.stillHungry:
        return const Color(0xFFFDE08D);
      case FeelingType.bloated:
      case FeelingType.heartburn:
        return const Color(0xFFFCD0C7);
      case FeelingType.tired:
        return const Color(0xFFECE3D7);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.45;

    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = _bgColor
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = AppColors.ink
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke,
    );

    final eyePaint = Paint()
      ..color = AppColors.ink
      ..style = PaintingStyle.fill;
    final linePaint = Paint()
      ..color = AppColors.ink
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final leftEye = Offset(c.dx - r * 0.34, c.dy - r * 0.16);
    final rightEye = Offset(c.dx + r * 0.34, c.dy - r * 0.16);

    if (feeling == FeelingType.tired) {
      canvas.drawLine(
        Offset(leftEye.dx - r * 0.14, leftEye.dy),
        Offset(leftEye.dx + r * 0.14, leftEye.dy),
        linePaint,
      );
      canvas.drawLine(
        Offset(rightEye.dx - r * 0.14, rightEye.dy),
        Offset(rightEye.dx + r * 0.14, rightEye.dy),
        linePaint,
      );
    } else {
      canvas.drawCircle(leftEye, r * 0.1, eyePaint);
      canvas.drawCircle(rightEye, r * 0.1, eyePaint);
    }

    switch (feeling) {
      case FeelingType.good:
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(c.dx, c.dy + r * 0.08),
            width: r * 0.78,
            height: r * 0.62,
          ),
          0.2,
          math.pi - 0.4,
          false,
          linePaint,
        );
      case FeelingType.fine:
      case FeelingType.tired:
        canvas.drawLine(
          Offset(c.dx - r * 0.3, c.dy + r * 0.34),
          Offset(c.dx + r * 0.3, c.dy + r * 0.34),
          linePaint,
        );
      case FeelingType.bloated:
        canvas.drawCircle(
          Offset(c.dx, c.dy + r * 0.34),
          r * 0.2,
          linePaint,
        );
      case FeelingType.heartburn:
        final wavy = Path()
          ..moveTo(c.dx - r * 0.36, c.dy + r * 0.36)
          ..quadraticBezierTo(
            c.dx - r * 0.18,
            c.dy + r * 0.2,
            c.dx,
            c.dy + r * 0.36,
          )
          ..quadraticBezierTo(
            c.dx + r * 0.18,
            c.dy + r * 0.52,
            c.dx + r * 0.36,
            c.dy + r * 0.36,
          );
        canvas.drawPath(wavy, linePaint);
      case FeelingType.stillHungry:
        final mouth = Rect.fromCenter(
          center: Offset(c.dx, c.dy + r * 0.22),
          width: r * 0.74,
          height: r * 0.52,
        );
        canvas.drawArc(mouth, 0, math.pi, true, linePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _FeelingFacePainter oldDelegate) =>
      oldDelegate.feeling != feeling;
}

class MealTypeIcon extends StatelessWidget {
  const MealTypeIcon({
    super.key,
    required this.mealType,
    this.size = 24,
  });

  final MealType mealType;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _MealTypeIconPainter(mealType: mealType),
    );
  }
}

class _MealTypeIconPainter extends CustomPainter {
  const _MealTypeIconPainter({required this.mealType});

  final MealType mealType;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.ink
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final c = Offset(size.width / 2, size.height / 2);
    final w = size.width;
    final h = size.height;

    switch (mealType) {
      case MealType.breakfast:
        final r = w * 0.2;
        canvas.drawCircle(c, r, paint);
        for (var i = 0; i < 8; i++) {
          final angle = i * math.pi / 4;
          final inner = Offset(
            c.dx + math.cos(angle) * (r + w * 0.1),
            c.dy + math.sin(angle) * (r + w * 0.1),
          );
          final outer = Offset(
            c.dx + math.cos(angle) * (r + w * 0.22),
            c.dy + math.sin(angle) * (r + w * 0.22),
          );
          canvas.drawLine(inner, outer, paint);
        }
      case MealType.lunch:
        // Steaming bowl
        final bowlRect = Rect.fromLTWH(w * 0.14, h * 0.44, w * 0.72, h * 0.42);
        canvas.drawArc(bowlRect, 0, math.pi, true, paint);
        canvas.drawLine(
          Offset(w * 0.14, h * 0.65),
          Offset(w * 0.86, h * 0.65),
          paint,
        );
        for (final dx in [w * 0.36, w * 0.5, w * 0.64]) {
          canvas.drawLine(
            Offset(dx, h * 0.2),
            Offset(dx, h * 0.34),
            paint,
          );
        }
      case MealType.snack:
        // Simple apple outline
        final apple = Path()
          ..moveTo(w * 0.5, h * 0.32)
          ..cubicTo(w * 0.24, h * 0.24, w * 0.16, h * 0.54, w * 0.28, h * 0.78)
          ..quadraticBezierTo(w * 0.4, h * 0.9, w * 0.5, h * 0.84)
          ..quadraticBezierTo(w * 0.6, h * 0.9, w * 0.72, h * 0.78)
          ..cubicTo(w * 0.84, h * 0.54, w * 0.76, h * 0.24, w * 0.5, h * 0.32);
        canvas.drawPath(apple, paint);
        canvas.drawLine(
          Offset(w * 0.5, h * 0.32),
          Offset(w * 0.55, h * 0.16),
          paint,
        );
      case MealType.dinner:
        // Crescent moon
        final moon = Path()
          ..moveTo(w * 0.62, h * 0.18)
          ..arcToPoint(
            Offset(w * 0.82, h * 0.68),
            radius: Radius.circular(w * 0.34),
            clockwise: false,
          )
          ..arcToPoint(
            Offset(w * 0.62, h * 0.18),
            radius: Radius.circular(w * 0.34),
            clockwise: true,
          );
        canvas.drawPath(moon, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _MealTypeIconPainter oldDelegate) =>
      oldDelegate.mealType != mealType;
}

class StreakFlameIcon extends StatelessWidget {
  const StreakFlameIcon({super.key, this.size = 18});

  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _StreakFlamePainter(),
    );
  }
}

class _StreakFlamePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final flame = Path()
      ..moveTo(w * 0.52, h * 0.08)
      ..cubicTo(w * 0.78, h * 0.32, w * 0.86, h * 0.58, w * 0.76, h * 0.78)
      ..quadraticBezierTo(w * 0.66, h * 0.94, w * 0.5, h * 0.94)
      ..quadraticBezierTo(w * 0.24, h * 0.94, w * 0.2, h * 0.66)
      ..cubicTo(w * 0.18, h * 0.48, w * 0.34, h * 0.34, w * 0.38, h * 0.24)
      ..quadraticBezierTo(w * 0.44, h * 0.38, w * 0.48, h * 0.38)
      ..quadraticBezierTo(w * 0.54, h * 0.24, w * 0.52, h * 0.08)
      ..close();

    canvas.drawPath(
      flame,
      Paint()
        ..color = AppColors.coral
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      flame,
      Paint()
        ..color = AppColors.ink
        ..strokeWidth = 1.5
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
