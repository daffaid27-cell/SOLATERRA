import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/splash/widgets/solaterra_brand_palette.dart';

/// Ilustrasi utama pertanian modern SOLATERRA yang colorful, rounded,
/// minimalis, dan playful untuk Welcome Screen.
///
/// Menampilkan bedengan tanah subur, komoditas Solanaceae (tomat merah,
/// terong ungu, tunas cabai/daun botani), matahari hangat, serta elemen
/// irigasi & pantauan pintar yang melayang halus sesuai [floatAnimation].
class SolaterraWelcomeIllustration extends StatelessWidget {
  final Animation<double> floatAnimation;
  final double maxHeight;

  const SolaterraWelcomeIllustration({
    super.key,
    required this.floatAnimation,
    this.maxHeight = 250,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Ilustrasi pertanian pintar SOLATERRA',
      image: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 360, maxHeight: maxHeight),
        child: AspectRatio(
          aspectRatio: 1.25,
          child: Container(
            decoration: BoxDecoration(
              color: SolaterraBrandPalette.offWhite,
              borderRadius: BorderRadius.circular(32),
              border: Border.all(
                color: SolaterraBrandPalette.softSand,
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: SolaterraBrandPalette.soilBrown.withValues(alpha: 0.08),
                  blurRadius: 28,
                  offset: const Offset(0, 14),
                ),
                BoxShadow(
                  color: SolaterraBrandPalette.goldenYellow.withValues(
                    alpha: 0.10,
                  ),
                  blurRadius: 18,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(30),
              child: AnimatedBuilder(
                animation: floatAnimation,
                builder: (context, _) {
                  return CustomPaint(
                    painter: _ModernFarmingIllustrationPainter(
                      progress: floatAnimation.value,
                    ),
                    child: const SizedBox.expand(),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ModernFarmingIllustrationPainter extends CustomPainter {
  final double progress;

  const _ModernFarmingIllustrationPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final theta = progress * 2 * math.pi;

    // 1. Latar langit hangat & aura lembut (tidak didominasi hijau)
    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          SolaterraBrandPalette.offWhite,
          SolaterraBrandPalette.warmCream,
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), bgPaint);

    // Aura lingkaran biru lembut & kuning hangat di latar belakang
    canvas.drawCircle(
      Offset(w * 0.22, h * 0.28 + math.sin(theta) * 3),
      w * 0.18,
      Paint()..color = SolaterraBrandPalette.waterBlue.withValues(alpha: 0.10),
    );
    canvas.drawCircle(
      Offset(w * 0.78, h * 0.24 + math.cos(theta) * 3),
      w * 0.20,
      Paint()
        ..color = SolaterraBrandPalette.goldenYellow.withValues(alpha: 0.16),
    );

    // 2. Matahari emas dengan cincin hangat di kanan atas
    final sunCenter = Offset(w * 0.77, h * 0.24 + math.sin(theta + 0.5) * 3);
    canvas.drawCircle(
      sunCenter,
      w * 0.105,
      Paint()
        ..color = SolaterraBrandPalette.goldenYellow.withValues(alpha: 0.26),
    );
    canvas.drawCircle(
      sunCenter,
      w * 0.072,
      Paint()..color = SolaterraBrandPalette.goldenYellow,
    );

    // 3. Awan rounded minimalis melayang halus
    _drawSoftCloud(
      canvas,
      center: Offset(w * 0.26 + math.sin(theta) * 4, h * 0.22),
      scale: w * 0.0028,
    );
    _drawSoftCloud(
      canvas,
      center: Offset(w * 0.55 + math.cos(theta + 1.0) * 3, h * 0.16),
      scale: w * 0.0020,
    );

    // 4. Tetes air biru irigasi pintar melayang di kiri-tengah
    _drawWaterDrop(
      canvas,
      center: Offset(w * 0.16, h * 0.44 + math.sin(theta + 1.2) * 5),
      size: w * 0.036,
      color: SolaterraBrandPalette.waterBlue,
    );
    _drawWaterDrop(
      canvas,
      center: Offset(w * 0.23, h * 0.36 + math.cos(theta + 0.4) * 4),
      size: w * 0.022,
      color: SolaterraBrandPalette.waterBlue.withValues(alpha: 0.65),
    );

    // 5. Lengkung bukit lembut di cakrawala
    final hillPath = Path()
      ..moveTo(0, h * 0.72)
      ..quadraticBezierTo(w * 0.28, h * 0.58, w * 0.58, h * 0.68)
      ..quadraticBezierTo(w * 0.80, h * 0.75, w, h * 0.63)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      hillPath,
      Paint()
        ..color = SolaterraBrandPalette.botanicalGreen.withValues(alpha: 0.18),
    );

    // 6. Tanaman Solanaceae modern di bedengan tengah
    // 6a. Tanaman Terong Ungu (kiri)
    _drawEggplantPlant(
      canvas,
      base: Offset(w * 0.27, h * 0.72),
      scale: w * 0.0030,
      sway: math.sin(theta + 0.8) * 0.04,
    );

    // 6b. Tanaman Tomat Utama (tengah - fokus hero)
    _drawTomatoPlant(
      canvas,
      base: Offset(w * 0.51, h * 0.72),
      scale: w * 0.0035,
      sway: math.sin(theta) * 0.03,
    );

    // 6c. Tunas Cabai & Daun Muda (kanan)
    _drawChiliSprout(
      canvas,
      base: Offset(w * 0.75, h * 0.73),
      scale: w * 0.0029,
      sway: math.cos(theta + 1.4) * 0.04,
    );

    // 7. Bedengan tanah subur (soil brown) + aksen lapisan tanah rounded
    final soilBedPath = Path()
      ..moveTo(w * 0.06, h * 0.75)
      ..quadraticBezierTo(w * 0.50, h * 0.66, w * 0.94, h * 0.75)
      ..lineTo(w * 0.94, h)
      ..lineTo(w * 0.06, h)
      ..close();
    canvas.drawPath(
      soilBedPath,
      Paint()..color = SolaterraBrandPalette.soilBrown,
    );

    final soilHighlightPath = Path()
      ..moveTo(w * 0.12, h * 0.79)
      ..quadraticBezierTo(w * 0.50, h * 0.72, w * 0.88, h * 0.79)
      ..quadraticBezierTo(w * 0.89, h * 0.83, w * 0.84, h * 0.83)
      ..quadraticBezierTo(w * 0.50, h * 0.77, w * 0.16, h * 0.83)
      ..close();
    canvas.drawPath(
      soilHighlightPath,
      Paint()..color = SolaterraBrandPalette.offWhite.withValues(alpha: 0.14),
    );

    // 8. Batu & butir nutrisi tanah kecil playful
    canvas.drawCircle(
      Offset(w * 0.30, h * 0.87),
      w * 0.015,
      Paint()..color = SolaterraBrandPalette.goldenYellow.withValues(alpha: 0.55),
    );
    canvas.drawCircle(
      Offset(w * 0.68, h * 0.85),
      w * 0.018,
      Paint()..color = SolaterraBrandPalette.softSand.withValues(alpha: 0.45),
    );
    canvas.drawCircle(
      Offset(w * 0.49, h * 0.89),
      w * 0.012,
      Paint()..color = SolaterraBrandPalette.botanicalGreen.withValues(alpha: 0.55),
    );

    // 9. Sparkle / indikator AI pintar kecil yang melayang di atas tanaman
    _drawSparkle(
      canvas,
      center: Offset(w * 0.64, h * 0.38 + math.sin(theta + 2.0) * 4),
      radius: w * 0.025,
      color: SolaterraBrandPalette.goldenYellow,
    );
    _drawSparkle(
      canvas,
      center: Offset(w * 0.38, h * 0.34 + math.cos(theta + 0.9) * 4),
      radius: w * 0.018,
      color: SolaterraBrandPalette.tomatoRed.withValues(alpha: 0.85),
    );
  }

  void _drawSoftCloud(
    Canvas canvas, {
    required Offset center,
    required double scale,
  }) {
    final paint = Paint()
      ..color = SolaterraBrandPalette.softSand.withValues(alpha: 0.72);
    final rrect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(center.dx, center.dy + 4 * scale),
        width: 44 * scale,
        height: 16 * scale,
      ),
      Radius.circular(8 * scale),
    );
    canvas.drawRRect(rrect, paint);
    canvas.drawCircle(
      Offset(center.dx - 7 * scale, center.dy - 2 * scale),
      10 * scale,
      paint,
    );
    canvas.drawCircle(
      Offset(center.dx + 6 * scale, center.dy),
      8 * scale,
      paint,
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
        center.dx + size * 0.56,
        center.dy + size * 0.42,
      )
      ..arcToPoint(
        Offset(center.dx - size * 0.56, center.dy + size * 0.42),
        radius: Radius.circular(size * 0.60),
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

  void _drawTomatoPlant(
    Canvas canvas, {
    required Offset base,
    required double scale,
    required double sway,
  }) {
    canvas.save();
    canvas.translate(base.dx, base.dy);
    canvas.rotate(sway);

    // Batang utama
    final stemPaint = Paint()
      ..color = SolaterraBrandPalette.forestGreen
      ..strokeWidth = 4.5 * scale
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final stemPath = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(-3 * scale, -26 * scale, 0, -56 * scale);
    canvas.drawPath(stemPath, stemPaint);

    // Daun kiri & kanan & puncak
    _drawLeaf(
      canvas,
      origin: Offset(-1 * scale, -22 * scale),
      tip: Offset(-28 * scale, -34 * scale),
      width: 14 * scale,
      color: SolaterraBrandPalette.botanicalGreen,
    );
    _drawLeaf(
      canvas,
      origin: Offset(1 * scale, -32 * scale),
      tip: Offset(28 * scale, -44 * scale),
      width: 14 * scale,
      color: SolaterraBrandPalette.forestGreen,
    );
    _drawLeaf(
      canvas,
      origin: Offset(0, -48 * scale),
      tip: Offset(0, -72 * scale),
      width: 13 * scale,
      color: SolaterraBrandPalette.botanicalGreen,
    );

    // Dua buah tomat merah cerah
    _drawTomatoFruit(
      canvas,
      center: Offset(-15 * scale, -18 * scale),
      radius: 10.5 * scale,
    );
    _drawTomatoFruit(
      canvas,
      center: Offset(16 * scale, -25 * scale),
      radius: 9.0 * scale,
    );

    canvas.restore();
  }

  void _drawTomatoFruit(
    Canvas canvas, {
    required Offset center,
    required double radius,
  }) {
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = SolaterraBrandPalette.tomatoRed,
    );
    canvas.drawCircle(
      Offset(center.dx - radius * 0.30, center.dy - radius * 0.28),
      radius * 0.24,
      Paint()..color = SolaterraBrandPalette.offWhite.withValues(alpha: 0.65),
    );
    // Kelopak hijau kecil
    canvas.drawCircle(
      Offset(center.dx, center.dy - radius * 0.85),
      radius * 0.22,
      Paint()..color = SolaterraBrandPalette.forestGreen,
    );
  }

  void _drawEggplantPlant(
    Canvas canvas, {
    required Offset base,
    required double scale,
    required double sway,
  }) {
    canvas.save();
    canvas.translate(base.dx, base.dy);
    canvas.rotate(sway);

    final stemPaint = Paint()
      ..color = SolaterraBrandPalette.forestGreen
      ..strokeWidth = 3.8 * scale
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset.zero, Offset(0, -44 * scale), stemPaint);

    _drawLeaf(
      canvas,
      origin: Offset(0, -28 * scale),
      tip: Offset(-22 * scale, -42 * scale),
      width: 12 * scale,
      color: SolaterraBrandPalette.botanicalGreen,
    );
    _drawLeaf(
      canvas,
      origin: Offset(0, -34 * scale),
      tip: Offset(18 * scale, -50 * scale),
      width: 11 * scale,
      color: SolaterraBrandPalette.forestGreen,
    );

    // Buah terong ungu rounded menggantung
    canvas.save();
    canvas.translate(-9 * scale, -18 * scale);
    canvas.rotate(0.24);
    final eggplantRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: 13 * scale, height: 22 * scale),
      Radius.circular(6.5 * scale),
    );
    canvas.drawRRect(
      eggplantRect,
      Paint()..color = SolaterraBrandPalette.eggplantPurple,
    );
    canvas.drawCircle(
      Offset(-2.2 * scale, -4 * scale),
      2.2 * scale,
      Paint()..color = SolaterraBrandPalette.offWhite.withValues(alpha: 0.45),
    );
    canvas.restore();

    canvas.restore();
  }

  void _drawChiliSprout(
    Canvas canvas, {
    required Offset base,
    required double scale,
    required double sway,
  }) {
    canvas.save();
    canvas.translate(base.dx, base.dy);
    canvas.rotate(sway);

    final stemPaint = Paint()
      ..color = SolaterraBrandPalette.forestGreen
      ..strokeWidth = 3.6 * scale
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset.zero, Offset(0, -40 * scale), stemPaint);

    _drawLeaf(
      canvas,
      origin: Offset(0, -24 * scale),
      tip: Offset(-20 * scale, -38 * scale),
      width: 11 * scale,
      color: SolaterraBrandPalette.botanicalGreen,
    );
    _drawLeaf(
      canvas,
      origin: Offset(0, -28 * scale),
      tip: Offset(22 * scale, -40 * scale),
      width: 11 * scale,
      color: SolaterraBrandPalette.forestGreen,
    );

    // Cabai / paprika kuning-merah cerah
    canvas.save();
    canvas.translate(10 * scale, -16 * scale);
    canvas.rotate(-0.32);
    final pepper = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: 9 * scale, height: 18 * scale),
      Radius.circular(4.5 * scale),
    );
    canvas.drawRRect(
      pepper,
      Paint()..color = SolaterraBrandPalette.goldenYellow,
    );
    canvas.restore();

    canvas.restore();
  }

  void _drawLeaf(
    Canvas canvas, {
    required Offset origin,
    required Offset tip,
    required double width,
    required Color color,
  }) {
    final mid = Offset((origin.dx + tip.dx) / 2, (origin.dy + tip.dy) / 2);
    final dx = tip.dx - origin.dx;
    final dy = tip.dy - origin.dy;
    final len = math.sqrt(dx * dx + dy * dy);
    if (len == 0) return;
    final nx = -dy / len * width;
    final ny = dx / len * width;

    final path = Path()
      ..moveTo(origin.dx, origin.dy)
      ..quadraticBezierTo(mid.dx + nx, mid.dy + ny, tip.dx, tip.dy)
      ..quadraticBezierTo(mid.dx - nx, mid.dy - ny, origin.dx, origin.dy)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void _drawSparkle(
    Canvas canvas, {
    required Offset center,
    required double radius,
    required Color color,
  }) {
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
  bool shouldRepaint(covariant _ModernFarmingIllustrationPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
