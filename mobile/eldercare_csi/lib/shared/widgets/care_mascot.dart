import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

enum MascotMood { happy, resting, alert }

/// Cute rounded blue companion mascot inspired by the Foku UI style.
class CareMascot extends StatelessWidget {
  final MascotMood mood;
  final double size;

  const CareMascot({
    super.key,
    this.mood = MascotMood.happy,
    this.size = 112,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size * 1.25,
      height: size,
      child: CustomPaint(
        painter: _CareMascotPainter(mood: mood),
      ),
    );
  }
}

class _CareMascotPainter extends CustomPainter {
  final MascotMood mood;

  _CareMascotPainter({required this.mood});

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height * 0.56;
    final bodyW = size.height * 0.72;
    final bodyH = size.height * 0.68;

    final primary = mood == MascotMood.alert
        ? const Color(0xFFEF6B5B)
        : AppColors.primaryBlue;
    final highlight = mood == MascotMood.alert
        ? const Color(0xFFFF9A8B)
        : const Color(0xFF6DA3FF);
    final deep = mood == MascotMood.alert
        ? const Color(0xFFD94A38)
        : const Color(0xFF2860D8);

    // Sparkles around mascot
    _drawSparkle(canvas, Offset(size.width * 0.14, size.height * 0.25), 7,
        Colors.white.withValues(alpha: 0.9));
    _drawSparkle(canvas, Offset(size.width * 0.87, size.height * 0.62), 9,
        Colors.white.withValues(alpha: 0.95));
    _drawSparkle(canvas, Offset(size.width * 0.82, size.height * 0.18), 5,
        Colors.white.withValues(alpha: 0.7));

    final bodyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [highlight, primary, deep],
      ).createShader(Rect.fromCenter(center: Offset(cx, cy), width: bodyW, height: bodyH));

    // Little feet
    final footPaint = Paint()..color = deep;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx - bodyW * 0.22, cy + bodyH * 0.46),
          width: bodyW * 0.2,
          height: bodyH * 0.16,
        ),
        const Radius.circular(10),
      ),
      footPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx + bodyW * 0.22, cy + bodyH * 0.46),
          width: bodyW * 0.2,
          height: bodyH * 0.16,
        ),
        const Radius.circular(10),
      ),
      footPaint,
    );

    // Little arms
    canvas.save();
    canvas.translate(cx - bodyW * 0.48, cy + bodyH * 0.05);
    canvas.rotate(0.45);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: bodyW * 0.16, height: bodyH * 0.28),
        const Radius.circular(12),
      ),
      bodyPaint,
    );
    canvas.restore();

    canvas.save();
    canvas.translate(cx + bodyW * 0.48, cy + bodyH * 0.05);
    canvas.rotate(-0.45);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: bodyW * 0.16, height: bodyH * 0.28),
        const Radius.circular(12),
      ),
      bodyPaint,
    );
    canvas.restore();

    // Cute rounded ears
    final earR = bodyW * 0.16;
    canvas.drawCircle(Offset(cx - bodyW * 0.30, cy - bodyH * 0.40), earR, bodyPaint);
    canvas.drawCircle(Offset(cx + bodyW * 0.30, cy - bodyH * 0.40), earR, bodyPaint);

    // Main plump body
    final bodyRect = Rect.fromCenter(
      center: Offset(cx, cy),
      width: bodyW,
      height: bodyH,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(bodyRect, Radius.circular(bodyW * 0.44)),
      bodyPaint,
    );

    // Soft belly highlight
    final bellyPaint = Paint()..color = Colors.white.withValues(alpha: 0.14);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, cy + bodyH * 0.14),
        width: bodyW * 0.56,
        height: bodyH * 0.42,
      ),
      bellyPaint,
    );

    // Eyes (white sclera + dark iris + sparkle dot)
    final eyeY = cy - bodyH * 0.07;
    final eyeOffsetX = bodyW * 0.20;
    final eyeR = bodyW * 0.145;
    final whitePaint = Paint()..color = Colors.white;
    final darkPaint = Paint()..color = const Color(0xFF0E1B3A);

    canvas.drawCircle(Offset(cx - eyeOffsetX, eyeY), eyeR, whitePaint);
    canvas.drawCircle(Offset(cx + eyeOffsetX, eyeY), eyeR, whitePaint);

    if (mood == MascotMood.resting) {
      // Calm closed happy eyes
      final arcPaint = Paint()
        ..color = const Color(0xFF0E1B3A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(center: Offset(cx - eyeOffsetX, eyeY), radius: eyeR * 0.55),
        math.pi * 0.15,
        math.pi * 0.7,
        false,
        arcPaint,
      );
      canvas.drawArc(
        Rect.fromCircle(center: Offset(cx + eyeOffsetX, eyeY), radius: eyeR * 0.55),
        math.pi * 0.15,
        math.pi * 0.7,
        false,
        arcPaint,
      );
    } else {
      final pupilR = eyeR * 0.72;
      canvas.drawCircle(Offset(cx - eyeOffsetX + 1.5, eyeY), pupilR, darkPaint);
      canvas.drawCircle(Offset(cx + eyeOffsetX - 1.5, eyeY), pupilR, darkPaint);

      final glintR = pupilR * 0.34;
      canvas.drawCircle(
        Offset(cx - eyeOffsetX - 1.5, eyeY - pupilR * 0.35),
        glintR,
        whitePaint,
      );
      canvas.drawCircle(
        Offset(cx + eyeOffsetX - 4.0, eyeY - pupilR * 0.35),
        glintR,
        whitePaint,
      );
    }

    // Mouth
    final mouthPaint = Paint()
      ..color = const Color(0xFF0E1B3A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;

    if (mood == MascotMood.alert) {
      canvas.drawCircle(
        Offset(cx, cy + bodyH * 0.10),
        bodyW * 0.055,
        mouthPaint,
      );
    } else {
      canvas.drawArc(
        Rect.fromCenter(
          center: Offset(cx, cy + bodyH * 0.04),
          width: bodyW * 0.16,
          height: bodyH * 0.10,
        ),
        0.15,
        math.pi - 0.3,
        false,
        mouthPaint,
      );
    }
  }

  void _drawSparkle(Canvas canvas, Offset center, double radius, Color color) {
    final path = Path()
      ..moveTo(center.dx, center.dy - radius)
      ..quadraticBezierTo(center.dx, center.dy, center.dx + radius, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy + radius)
      ..quadraticBezierTo(center.dx, center.dy, center.dx - radius, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy - radius)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _CareMascotPainter oldDelegate) =>
      oldDelegate.mood != mood;
}

/// Speech bubble card placed above the companion mascot.
class MascotSpeechBubble extends StatelessWidget {
  final String text;
  final bool isAlert;

  const MascotSpeechBubble({
    super.key,
    required this.text,
    this.isAlert = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: isAlert ? AppColors.dangerRedSoft : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryBlue.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: isAlert ? AppColors.dangerRed : AppColors.textPrimary,
          height: 1.3,
        ),
      ),
    );
  }
}
