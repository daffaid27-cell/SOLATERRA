// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/core/constants/solaterra_assets.dart';
import 'package:solaterra/features/splash/widgets/solaterra_brand_palette.dart';

/// Logo vektor proporsional SOLATERRA (rasio 1:1) dengan elemen matahari emas,
/// lengkung tanah subur, tunas daun botani, dan aksen tetes air.
///
/// Dirancang modular agar mudah diganti apabila aset logo PNG/SVG resmi
/// ditambahkan ke folder `assets/images/brand/` di masa mendatang.
class SolaterraLogoMark extends StatelessWidget {
  final double size;

  const SolaterraLogoMark({
    super.key,
    this.size = 112,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Logo SOLATERRA',
      image: true,
      child: SizedBox(
        width: size,
        height: size,
        child: Container(
          decoration: BoxDecoration(
            color: SolaterraBrandPalette.offWhite,
            borderRadius: BorderRadius.circular(size * 0.29),
            border: Border.all(
              color: SolaterraBrandPalette.softSand,
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: SolaterraBrandPalette.soilBrown.withValues(alpha: 0.10),
                blurRadius: size * 0.28,
                offset: Offset(0, size * 0.10),
              ),
              BoxShadow(
                color: SolaterraBrandPalette.goldenYellow.withValues(
                  alpha: 0.12,
                ),
                blurRadius: size * 0.16,
                offset: Offset(0, -size * 0.02),
              ),
            ],
          ),
          padding: EdgeInsets.all(size * 0.14),
          child: Image.asset(
            SolaterraAssets.brandSymbol,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => CustomPaint(
              painter: _SolaterraLogoPainter(),
            ),
          ),
        ),
      ),
    );
  }
}

class _SolaterraLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Matahari emas hangat di bagian atas-kanan belakang tunas
    final sunCenter = Offset(w * 0.64, h * 0.27);
    final sunGlowPaint = Paint()
      ..color = SolaterraBrandPalette.goldenYellow.withValues(alpha: 0.24)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(sunCenter, w * 0.21, sunGlowPaint);

    final sunPaint = Paint()
      ..color = SolaterraBrandPalette.goldenYellow
      ..style = PaintingStyle.fill;
    canvas.drawCircle(sunCenter, w * 0.145, sunPaint);

    // 2. Tetes air biru segar di kiri atas
    final dropPath = Path()
      ..moveTo(w * 0.24, h * 0.17)
      ..quadraticBezierTo(w * 0.31, h * 0.26, w * 0.31, h * 0.31)
      ..arcToPoint(
        Offset(w * 0.17, h * 0.31),
        radius: Radius.circular(w * 0.07),
        clockwise: true,
      )
      ..quadraticBezierTo(w * 0.17, h * 0.26, w * 0.24, h * 0.17)
      ..close();
    canvas.drawPath(
      dropPath,
      Paint()
        ..color = SolaterraBrandPalette.waterBlue
        ..style = PaintingStyle.fill,
    );

    // 3. Daun kiri (botanical green - lebih cerah dan playful)
    final leftLeafPath = Path()
      ..moveTo(w * 0.49, h * 0.66)
      ..cubicTo(w * 0.22, h * 0.66, w * 0.15, h * 0.45, w * 0.24, h * 0.36)
      ..cubicTo(w * 0.39, h * 0.35, w * 0.50, h * 0.49, w * 0.49, h * 0.66)
      ..close();
    canvas.drawPath(
      leftLeafPath,
      Paint()
        ..color = SolaterraBrandPalette.botanicalGreen
        ..style = PaintingStyle.fill,
    );

    // 4. Daun kanan (forest green - tegas & modern)
    final rightLeafPath = Path()
      ..moveTo(w * 0.50, h * 0.67)
      ..cubicTo(w * 0.48, h * 0.45, w * 0.62, h * 0.31, w * 0.80, h * 0.34)
      ..cubicTo(w * 0.84, h * 0.52, w * 0.72, h * 0.68, w * 0.50, h * 0.67)
      ..close();
    canvas.drawPath(
      rightLeafPath,
      Paint()
        ..color = SolaterraBrandPalette.forestGreen
        ..style = PaintingStyle.fill,
    );

    // 5. Tulang daun halus di daun kanan & batang tengah
    final veinPaint = Paint()
      ..color = SolaterraBrandPalette.offWhite.withValues(alpha: 0.72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.026
      ..strokeCap = StrokeCap.round;

    final rightVein = Path()
      ..moveTo(w * 0.51, h * 0.66)
      ..quadraticBezierTo(w * 0.62, h * 0.52, w * 0.73, h * 0.41);
    canvas.drawPath(rightVein, veinPaint);

    final stemPaint = Paint()
      ..color = SolaterraBrandPalette.forestGreen
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.052
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(w * 0.50, h * 0.63),
      Offset(w * 0.50, h * 0.76),
      stemPaint,
    );

    // 6. Aksen buah/biji kecil warna tomat & terong (identitas Solanaceae)
    canvas.drawCircle(
      Offset(w * 0.76, h * 0.66),
      w * 0.055,
      Paint()..color = SolaterraBrandPalette.tomatoRed,
    );
    canvas.drawCircle(
      Offset(w * 0.25, h * 0.66),
      w * 0.044,
      Paint()..color = SolaterraBrandPalette.eggplantPurple,
    );

    // 7. Lengkung tanah subur (soil brown) di bagian bawah
    final soilPath = Path()
      ..moveTo(w * 0.15, h * 0.80)
      ..quadraticBezierTo(w * 0.50, h * 0.69, w * 0.85, h * 0.80)
      ..quadraticBezierTo(w * 0.87, h * 0.87, w * 0.80, h * 0.88)
      ..quadraticBezierTo(w * 0.50, h * 0.80, w * 0.20, h * 0.88)
      ..quadraticBezierTo(w * 0.13, h * 0.87, w * 0.15, h * 0.80)
      ..close();
    canvas.drawPath(
      soilPath,
      Paint()
        ..color = SolaterraBrandPalette.soilBrown
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
