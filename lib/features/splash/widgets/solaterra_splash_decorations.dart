import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/splash/widgets/solaterra_brand_palette.dart';

/// Elemen organik & ilustrasi botani rounded yang melayang halus di latar
/// Splash Screen tanpa mendominasi ruang negatif warm cream/off-white.
class SolaterraFloatingDecorations extends StatelessWidget {
  final Animation<double> floatAnimation;

  const SolaterraFloatingDecorations({
    super.key,
    required this.floatAnimation,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: floatAnimation,
        builder: (context, _) {
          return CustomPaint(
            painter: _FloatingBotanicalPainter(progress: floatAnimation.value),
            size: Size.infinite,
          );
        },
      ),
    );
  }
}

class _FloatingBotanicalPainter extends CustomPainter {
  final double progress;

  const _FloatingBotanicalPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final minDim = math.min(w, h);
    final scale = (minDim / 390).clamp(0.82, 1.35);
    final theta = progress * 2 * math.pi;

    // Lingkaran aura lembut (sangat tipis agar tetap minimalist & airy)
    canvas.drawCircle(
      Offset(w * 0.14, h * 0.18 + math.sin(theta) * 5),
      96 * scale,
      Paint()
        ..color = SolaterraBrandPalette.goldenYellow.withValues(alpha: 0.10),
    );
    canvas.drawCircle(
      Offset(w * 0.88, h * 0.82 + math.cos(theta) * 6),
      110 * scale,
      Paint()
        ..color = SolaterraBrandPalette.botanicalGreen.withValues(alpha: 0.09),
    );
    canvas.drawCircle(
      Offset(w * 0.86, h * 0.20 + math.sin(theta + 1.2) * 5),
      72 * scale,
      Paint()..color = SolaterraBrandPalette.waterBlue.withValues(alpha: 0.08),
    );

    // 1. Daun organik kiri atas (botanical green)
    _drawFloatingLeaf(
      canvas,
      center: Offset(w * 0.15, h * 0.20 + math.sin(theta) * 7 * scale),
      radius: 26 * scale,
      rotation: -0.45 + math.sin(theta) * 0.07,
      color: SolaterraBrandPalette.botanicalGreen.withValues(alpha: 0.82),
      veinColor: SolaterraBrandPalette.offWhite.withValues(alpha: 0.55),
    );

    // 2. Daun organik kanan bawah (forest green)
    _drawFloatingLeaf(
      canvas,
      center: Offset(w * 0.85, h * 0.78 + math.sin(theta + 2.1) * 8 * scale),
      radius: 28 * scale,
      rotation: 2.55 + math.cos(theta) * 0.06,
      color: SolaterraBrandPalette.forestGreen.withValues(alpha: 0.78),
      veinColor: SolaterraBrandPalette.offWhite.withValues(alpha: 0.45),
    );

    // 3. Daun kecil kanan atas (golden-tinted botanical accent)
    _drawFloatingLeaf(
      canvas,
      center: Offset(w * 0.83, h * 0.24 + math.cos(theta + 0.8) * 6 * scale),
      radius: 18 * scale,
      rotation: 0.65 + math.sin(theta + 1.0) * 0.08,
      color: SolaterraBrandPalette.botanicalGreen.withValues(alpha: 0.52),
      veinColor: SolaterraBrandPalette.offWhite.withValues(alpha: 0.45),
    );

    // 4. Buah tomat rounded kecil (tomato red) di kiri bawah
    _drawPlayfulBerry(
      canvas,
      center: Offset(w * 0.16, h * 0.77 + math.cos(theta + 1.4) * 6 * scale),
      radius: 13 * scale,
      color: SolaterraBrandPalette.tomatoRed.withValues(alpha: 0.85),
      stemColor: SolaterraBrandPalette.forestGreen,
    );

    // 5. Tetes air biru playful di kanan atas-tengah
    _drawWaterDrop(
      canvas,
      center: Offset(w * 0.88, h * 0.44 + math.sin(theta + 0.6) * 7 * scale),
      size: 15 * scale,
      color: SolaterraBrandPalette.waterBlue.withValues(alpha: 0.75),
    );

    // 6. Aksen terong ungu (rounded capsule) di kiri tengah
    _drawRoundedSeed(
      canvas,
      center: Offset(w * 0.11, h * 0.50 + math.sin(theta + 2.6) * 6 * scale),
      width: 14 * scale,
      height: 22 * scale,
      rotation: -0.35 + math.cos(theta) * 0.06,
      color: SolaterraBrandPalette.eggplantPurple.withValues(alpha: 0.72),
    );

    // 7. Aksen matahari kecil (golden yellow) & batu tanah (soil brown)
    canvas.drawCircle(
      Offset(w * 0.28, h * 0.14 + math.cos(theta + 0.4) * 4 * scale),
      6.5 * scale,
      Paint()
        ..color = SolaterraBrandPalette.goldenYellow.withValues(alpha: 0.90),
    );
    canvas.drawCircle(
      Offset(w * 0.72, h * 0.84 + math.sin(theta + 1.8) * 4 * scale),
      5.5 * scale,
      Paint()..color = SolaterraBrandPalette.soilBrown.withValues(alpha: 0.55),
    );
  }

  void _drawFloatingLeaf(
    Canvas canvas, {
    required Offset center,
    required double radius,
    required double rotation,
    required Color color,
    required Color veinColor,
  }) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);

    final path = Path()
      ..moveTo(0, -radius)
      ..cubicTo(radius * 0.95, -radius * 0.55, radius * 0.90, radius * 0.55, 0, radius)
      ..cubicTo(-radius * 0.90, radius * 0.55, -radius * 0.95, -radius * 0.55, 0, -radius)
      ..close();

    canvas.drawPath(path, Paint()..color = color);
    canvas.drawLine(
      Offset(0, -radius * 0.68),
      Offset(0, radius * 0.78),
      Paint()
        ..color = veinColor
        ..strokeWidth = (radius * 0.09).clamp(1.2, 2.6)
        ..strokeCap = StrokeCap.round,
    );

    canvas.restore();
  }

  void _drawPlayfulBerry(
    Canvas canvas, {
    required Offset center,
    required double radius,
    required Color color,
    required Color stemColor,
  }) {
    canvas.drawCircle(center, radius, Paint()..color = color);
    // Highlight kecil untuk kesan ilustrasi clean & playful
    canvas.drawCircle(
      Offset(center.dx - radius * 0.32, center.dy - radius * 0.28),
      radius * 0.22,
      Paint()..color = SolaterraBrandPalette.offWhite.withValues(alpha: 0.55),
    );
    // Tangkai daun mungil di puncak buah
    final calyx = Path()
      ..moveTo(center.dx - radius * 0.35, center.dy - radius * 0.85)
      ..quadraticBezierTo(
        center.dx,
        center.dy - radius * 1.15,
        center.dx + radius * 0.35,
        center.dy - radius * 0.85,
      );
    canvas.drawPath(
      calyx,
      Paint()
        ..color = stemColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = (radius * 0.20).clamp(1.6, 3.0)
        ..strokeCap = StrokeCap.round,
    );
  }

  void _drawWaterDrop(
    Canvas canvas, {
    required Offset center,
    required double size,
    required Color color,
  }) {
    final path = Path()
      ..moveTo(center.dx, center.dy - size)
      ..quadraticBezierTo(
        center.dx + size * 0.72,
        center.dy - size * 0.05,
        center.dx + size * 0.58,
        center.dy + size * 0.42,
      )
      ..arcToPoint(
        Offset(center.dx - size * 0.58, center.dy + size * 0.42),
        radius: Radius.circular(size * 0.62),
        clockwise: true,
      )
      ..quadraticBezierTo(
        center.dx - size * 0.72,
        center.dy - size * 0.05,
        center.dx,
        center.dy - size,
      )
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void _drawRoundedSeed(
    Canvas canvas, {
    required Offset center,
    required double width,
    required double height,
    required double rotation,
    required Color color,
  }) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: width, height: height),
      Radius.circular(width * 0.5),
    );
    canvas.drawRRect(rect, Paint()..color = color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FloatingBotanicalPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
