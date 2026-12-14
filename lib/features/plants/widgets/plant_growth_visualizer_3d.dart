// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/cultivation_flow/models/solaterra_crop_catalog.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';

/// Utilitas skala proporsional & pemetaan aset 3D untuk 7 komoditas standar.
///
/// Menjamin:
/// - Skala ilustrasi tumbuh secara proporsional mengikuti tinggi aktual (cm).
/// - Skala dibatasi dalam rentang aman `[minScale, maxScale]` agar ilustrasi
///   tidak pernah meluber keluar dari kontainer layout.
/// - Setiap komoditas memiliki tinggi referensi visual yang mencerminkan
///   karakter tumbuhnya (mis. Tomat Indeterminate lebih tinggi dari Kentang).
class PlantGrowthScaleModel {
  PlantGrowthScaleModel._();

  static const double minScale = 0.52;
  static const double maxScale = 1.00;
  static const double unrecordedScale = 0.58;

  /// Path aset ilustrasi 3D transparan (PNG) untuk masing-masing 7 komoditas standar.
  static String illustration3dAssetFor(SpaceCropId cropId) {
    switch (cropId) {
      case SpaceCropId.cabaiMerahBesar:
        return 'assets/images/crops_3d/cabai_merah_besar_3d.png';
      case SpaceCropId.cabaiRawit:
        return 'assets/images/crops_3d/cabai_rawit_3d.png';
      case SpaceCropId.tomatDeterminate:
        return 'assets/images/crops_3d/tomat_determinate_3d.png';
      case SpaceCropId.tomatIndeterminate:
        return 'assets/images/crops_3d/tomat_indeterminate_3d.png';
      case SpaceCropId.terongUngu:
        return 'assets/images/crops_3d/terong_ungu_3d.png';
      case SpaceCropId.kentangKonsumsi:
        return 'assets/images/crops_3d/kentang_konsumsi_3d.png';
      case SpaceCropId.paprika:
        return 'assets/images/crops_3d/paprika_3d.png';
    }
  }

  /// Tinggi referensi visual (cm) untuk skala penuh (`maxScale = 1.0`) per komoditas.
  static double referenceMaxHeightCm(SpaceCropId cropId) {
    switch (cropId) {
      case SpaceCropId.cabaiMerahBesar:
        return 60.0;
      case SpaceCropId.cabaiRawit:
        return 70.0;
      case SpaceCropId.tomatDeterminate:
        return 55.0;
      case SpaceCropId.tomatIndeterminate:
        return 110.0;
      case SpaceCropId.terongUngu:
        return 65.0;
      case SpaceCropId.kentangKonsumsi:
        return 45.0;
      case SpaceCropId.paprika:
        return 55.0;
    }
  }

  /// Menghitung faktor skala proporsional `[minScale..maxScale]` dari tinggi
  /// aktual (cm). Bila [heightCm] null atau <= 0, mengembalikan [unrecordedScale]
  /// (ilustrasi fase awal tanpa mengubah data tinggi).
  static double computeScale({
    required SpaceCropId cropId,
    required double? heightCm,
  }) {
    if (heightCm == null || heightCm <= 0) {
      return unrecordedScale;
    }
    final maxRef = referenceMaxHeightCm(cropId);
    // Kurva sedikit sub-linear agar perbedaan tinggi kecil (5 cm -> 10 cm -> 20 cm)
    // langsung tampak nyata secara visual sambil tetap proporsional sampai dewasa.
    final normalized = (heightCm / maxRef).clamp(0.0, 1.0);
    final curved = normalized <= 0 ? 0.0 : _sqrt(normalized);
    return (minScale + (maxScale - minScale) * curved).clamp(minScale, maxScale);
  }

  /// Label fase visual berdasarkan tinggi aktual (hanya untuk visualisasi;
  /// tidak menimpa umur atau tinggi aktual pengguna).
  static String visualStageLabel({
    required SpaceCropId cropId,
    required double? heightCm,
  }) {
    if (heightCm == null || heightCm <= 0) {
      return 'Fase Awal (Tinggi Belum Dicatat)';
    }
    final ratio = (heightCm / referenceMaxHeightCm(cropId)).clamp(0.0, 1.0);
    if (ratio < 0.15) return 'Bibit Muda';
    if (ratio < 0.35) return 'Vegetatif Awal';
    if (ratio < 0.70) return 'Tumbuh Aktif';
    return 'Tajuk Berkembang Penuh';
  }

  static double _sqrt(double x) {
    // Newton-Raphson sederhana tanpa perlu import dart:math tambahan.
    if (x <= 0) return 0;
    var guess = x;
    for (var i = 0; i < 8; i++) {
      guess = 0.5 * (guess + x / guess);
    }
    return guess;
  }
}

/// Widget visualisasi ilustrasi 3D tanaman yang ukurannya berubah secara halus
/// (`AnimatedScale`) mengikuti tinggi tanaman aktual (cm) dari SOLAGROW.
class PlantGrowthVisualizer3D extends StatelessWidget {
  final SolaterraCropProfile profile;
  final double? actualHeightCm;
  final double stageHeight;
  final bool showRuler;
  final bool showHeightBadge;
  final bool onVibrantBackground;

  const PlantGrowthVisualizer3D({
    super.key,
    required this.profile,
    required this.actualHeightCm,
    this.stageHeight = 200,
    this.showRuler = true,
    this.showHeightBadge = true,
    this.onVibrantBackground = true,
  });

  @override
  Widget build(BuildContext context) {
    final scale = PlantGrowthScaleModel.computeScale(
      cropId: profile.cropId,
      heightCm: actualHeightCm,
    );
    final hasHeight = actualHeightCm != null && actualHeightCm! > 0;
    final assetPath = PlantGrowthScaleModel.illustration3dAssetFor(
      profile.cropId,
    );

    return SizedBox(
      height: stageHeight,
      width: double.infinity,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          // Bayangan lembut melayang di bawah objek 3D (colourful minimalist drop shadow).
          Positioned(
            bottom: 6,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 550),
              curve: Curves.easeOutCubic,
              width: stageHeight * (0.36 + 0.18 * scale),
              height: 20,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                gradient: RadialGradient(
                  colors: [
                    Colors.black.withValues(alpha: onVibrantBackground ? 0.26 : 0.18),
                    Colors.black.withValues(alpha: onVibrantBackground ? 0.08 : 0.05),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.55, 1.0],
                ),
              ),
            ),
          ),
          // Penggaris tinggi di sisi kanan untuk memberi konteks proporsi cm.
          if (showRuler)
            Positioned(
              right: 10,
              top: 14,
              bottom: 18,
              child: _HeightRulerIndicator(
                accentColor: onVibrantBackground ? Colors.white : profile.accentColor,
                fillFraction:
                    ((scale - PlantGrowthScaleModel.minScale) /
                            (PlantGrowthScaleModel.maxScale -
                                PlantGrowthScaleModel.minScale))
                        .clamp(0.0, 1.0),
                hasHeight: hasHeight,
                onVibrantBackground: onVibrantBackground,
              ),
            ),
          // Ilustrasi 3D dengan skala proporsional berpusat di dasar pot (bottomCenter).
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: AnimatedScale(
              key: Key('plant_3d_scale_${profile.cropId.name}'),
              scale: scale,
              alignment: Alignment.bottomCenter,
              duration: const Duration(milliseconds: 550),
              curve: Curves.easeOutCubic,
              child: Image.asset(
                assetPath,
                height: stageHeight - 22,
                width: stageHeight - 22,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => SizedBox(
                  height: stageHeight - 22,
                  width: stageHeight - 22,
                  child: CustomPaint(
                    painter: _Shaded3DPlantPainter(
                      cropId: profile.cropId,
                      accentColor: profile.accentColor,
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Badge tinggi aktual (cm) atau status belum dicatat.
          if (showHeightBadge)
            Positioned(
              left: 10,
              top: 10,
              child: Container(
                key: Key('plant_3d_height_badge_${profile.cropId.name}'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: onVibrantBackground
                      ? Colors.white.withValues(alpha: 0.22)
                      : Colors.white.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: onVibrantBackground
                        ? Colors.white.withValues(alpha: 0.35)
                        : profile.accentColor.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.height_rounded,
                      size: 14,
                      color: onVibrantBackground
                          ? Colors.white
                          : profile.accentColor,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      hasHeight
                          ? '${actualHeightCm!.toStringAsFixed(1)} cm'
                          : 'Tinggi belum dicatat',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: onVibrantBackground
                            ? Colors.white
                            : (hasHeight
                                ? profile.accentColor
                                : Colors.black54),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _HeightRulerIndicator extends StatelessWidget {
  final Color accentColor;
  final double fillFraction;
  final bool hasHeight;
  final bool onVibrantBackground;

  const _HeightRulerIndicator({
    required this.accentColor,
    required this.fillFraction,
    required this.hasHeight,
    this.onVibrantBackground = true,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Expanded(
          child: Container(
            width: 5,
            decoration: BoxDecoration(
              color: onVibrantBackground
                  ? Colors.white.withValues(alpha: 0.22)
                  : Colors.black.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(999),
            ),
            alignment: Alignment.bottomCenter,
            child: AnimatedFractionallySizedBox(
              duration: const Duration(milliseconds: 550),
              curve: Curves.easeOutCubic,
              heightFactor: hasHeight ? fillFraction.clamp(0.12, 1.0) : 0.12,
              widthFactor: 1,
              child: Container(
                decoration: BoxDecoration(
                  color: hasHeight
                      ? accentColor
                      : (onVibrantBackground
                          ? Colors.white.withValues(alpha: 0.6)
                          : Colors.black.withValues(alpha: 0.25)),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'cm',
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            color: onVibrantBackground
                ? Colors.white.withValues(alpha: 0.85)
                : (hasHeight ? accentColor : Colors.black45),
          ),
        ),
      ],
    );
  }
}

/// Renderer ilustrasi tanaman bergaya 3D-shaded (pot terakota bergradasi,
/// batang/ajir, daun berlapis, dan buah spesifik komoditas) untuk komoditas
/// yang belum memiliki file raster 3D eksternal (seperti Tomat Indeterminate
/// & Paprika) agar tetap konsisten tanpa emoji atau foto biasa.
class _Shaded3DPlantPainter extends CustomPainter {
  final SpaceCropId cropId;
  final Color accentColor;

  const _Shaded3DPlantPainter({
    required this.cropId,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;

    // 1. Pot terakota 3D bergradasi
    final potTopY = h * 0.68;
    final potBottomY = h * 0.94;
    final potPath = Path()
      ..moveTo(cx - w * 0.22, potTopY)
      ..lineTo(cx + w * 0.22, potTopY)
      ..lineTo(cx + w * 0.16, potBottomY)
      ..lineTo(cx - w * 0.16, potBottomY)
      ..close();

    final potPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFE08A61), Color(0xFFB55632)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(Rect.fromLTWH(cx - w * 0.24, potTopY, w * 0.48, h * 0.28));
    canvas.drawPath(potPath, potPaint);

    final rimRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, potTopY),
        width: w * 0.50,
        height: h * 0.08,
      ),
      const Radius.circular(10),
    );
    canvas.drawRRect(rimRect, Paint()..color = const Color(0xFFD6784F));

    // Media tanah gelap di bibir pot
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, potTopY - 2),
        width: w * 0.42,
        height: h * 0.045,
      ),
      Paint()..color = const Color(0xFF4E342E),
    );

    // 2. Ajir kayu khusus Tomat Indeterminate (tipe merambat tinggi)
    if (cropId == SpaceCropId.tomatIndeterminate) {
      final stakePaint = Paint()
        ..color = const Color(0xFF8D6E63)
        ..strokeWidth = w * 0.035
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(cx + w * 0.05, potTopY - 2),
        Offset(cx + w * 0.05, h * 0.10),
        stakePaint,
      );
    }

    // 3. Batang utama
    final stemPaint = Paint()
      ..color = const Color(0xFF2E7D32)
      ..strokeWidth = w * 0.045
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(cx, potTopY - 2),
      Offset(cx, h * (cropId == SpaceCropId.tomatIndeterminate ? 0.16 : 0.26)),
      stemPaint,
    );

    // 4. Daun berlapis dengan gradasi 3D lembut
    void drawLeaf(Offset center, double rx, double ry, double angle, Color c) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(angle);
      final leafPaint = Paint()
        ..shader = LinearGradient(
          colors: [c, const Color(0xFF1B5E20)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2));
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2),
        leafPaint,
      );
      canvas.restore();
    }

    drawLeaf(Offset(cx - w * 0.16, h * 0.50), w * 0.15, h * 0.075, -0.4, const Color(0xFF66BB6A));
    drawLeaf(Offset(cx + w * 0.16, h * 0.48), w * 0.15, h * 0.075, 0.4, const Color(0xFF4CAF50));
    drawLeaf(Offset(cx - w * 0.14, h * 0.34), w * 0.14, h * 0.07, -0.25, const Color(0xFF81C784));
    drawLeaf(Offset(cx + w * 0.14, h * 0.32), w * 0.14, h * 0.07, 0.25, const Color(0xFF66BB6A));
    drawLeaf(Offset(cx, h * 0.21), w * 0.12, h * 0.07, 0.0, const Color(0xFF81C784));

    // 5. Buah spesifik komoditas dengan highlight 3D mengilap
    void drawGlossyFruit(Offset center, double rx, double ry, Color base, Color dark) {
      final paint = Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.35),
          colors: [base, dark],
        ).createShader(Rect.fromCenter(center: center, width: rx * 2, height: ry * 2));
      canvas.drawOval(
        Rect.fromCenter(center: center, width: rx * 2, height: ry * 2),
        paint,
      );
      canvas.drawCircle(
        Offset(center.dx - rx * 0.3, center.dy - ry * 0.3),
        rx * 0.22,
        Paint()..color = Colors.white.withValues(alpha: 0.45),
      );
    }

    if (cropId == SpaceCropId.paprika) {
      // Paprika merah, kuning, hijau berdinding tebal
      drawGlossyFruit(Offset(cx - w * 0.13, h * 0.47), w * 0.095, h * 0.10, const Color(0xFFEF5350), const Color(0xFFB71C1C));
      drawGlossyFruit(Offset(cx + w * 0.12, h * 0.44), w * 0.09, h * 0.095, const Color(0xFFFFCA28), const Color(0xFFF57F17));
      drawGlossyFruit(Offset(cx, h * 0.34), w * 0.08, h * 0.085, const Color(0xFF66BB6A), const Color(0xFF2E7D32));
    } else if (cropId == SpaceCropId.tomatIndeterminate) {
      // Tandan tomat merah merambat vertikal di sepanjang ajir
      drawGlossyFruit(Offset(cx - w * 0.11, h * 0.50), w * 0.075, h * 0.075, const Color(0xFFE53935), const Color(0xFF8E0000));
      drawGlossyFruit(Offset(cx + w * 0.11, h * 0.42), w * 0.075, h * 0.075, const Color(0xFFEF5350), const Color(0xFFB71C1C));
      drawGlossyFruit(Offset(cx - w * 0.09, h * 0.30), w * 0.068, h * 0.068, const Color(0xFFE53935), const Color(0xFF8E0000));
      drawGlossyFruit(Offset(cx + w * 0.09, h * 0.22), w * 0.06, h * 0.06, const Color(0xFFFF7043), const Color(0xFFD84315));
    } else {
      drawGlossyFruit(Offset(cx - w * 0.10, h * 0.44), w * 0.08, h * 0.085, accentColor, accentColor.withValues(alpha: 0.75));
      drawGlossyFruit(Offset(cx + w * 0.11, h * 0.40), w * 0.075, h * 0.08, accentColor, accentColor.withValues(alpha: 0.75));
    }
  }

  @override
  bool shouldRepaint(covariant _Shaded3DPlantPainter oldDelegate) {
    return oldDelegate.cropId != cropId ||
        oldDelegate.accentColor != accentColor;
  }
}
