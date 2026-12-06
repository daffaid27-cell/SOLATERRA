import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/cultivation_flow/models/solaterra_crop_catalog.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';

/// Metrik pertumbuhan proporsional berbasis tinggi aktual (cm) untuk visualisasi
/// semi-3D berlapis di SOLAGROW. Tidak mengarang tinggi jika belum diukur.
class SolagrowGrowthVisualMetrics {
  final SpaceCropId cropId;
  final double? recordedHeightCm;
  final double referenceMaxCm;
  final double stemHeightRatio;
  final int leafPairs;
  final int branchLevel;
  final double fruitMaturity;
  final String stageLabel;

  const SolagrowGrowthVisualMetrics({
    required this.cropId,
    required this.recordedHeightCm,
    required this.referenceMaxCm,
    required this.stemHeightRatio,
    required this.leafPairs,
    required this.branchLevel,
    required this.fruitMaturity,
    required this.stageLabel,
  });

  bool get isMeasured => recordedHeightCm != null && recordedHeightCm! > 0;

  static double referenceMaxHeightFor(SpaceCropId cropId) {
    switch (cropId) {
      case SpaceCropId.cabaiMerahBesar:
        return 80.0;
      case SpaceCropId.cabaiRawit:
        return 65.0;
      case SpaceCropId.tomatDeterminate:
        return 75.0;
      case SpaceCropId.tomatIndeterminate:
        return 120.0;
      case SpaceCropId.terongUngu:
        return 85.0;
      case SpaceCropId.kentangKonsumsi:
        return 55.0;
      case SpaceCropId.paprika:
        return 70.0;
    }
  }

  static SolagrowGrowthVisualMetrics compute(
    SpaceCropId cropId,
    double? heightCm,
  ) {
    final maxCm = referenceMaxHeightFor(cropId);
    if (heightCm == null || heightCm <= 0) {
      return SolagrowGrowthVisualMetrics(
        cropId: cropId,
        recordedHeightCm: null,
        referenceMaxCm: maxCm,
        stemHeightRatio: 0.0,
        leafPairs: 0,
        branchLevel: 0,
        fruitMaturity: 0.0,
        stageLabel: 'Belum diukur',
      );
    }

    final linear = (heightCm / maxCm).clamp(0.03, 1.0);
    // Kurva sub-linear lembut agar pertumbuhan awal 5 cm -> 10 cm -> 20 cm
    // langsung terlihat jelas dan proporsional tanpa distorsi.
    final stemRatio = (0.14 + 0.84 * math.pow(linear, 0.72)).clamp(0.14, 0.98);

    final leafPairs = heightCm < 7
        ? 2
        : heightCm < 14
        ? 4
        : heightCm < 24
        ? 6
        : heightCm < 40
        ? 8
        : 10;

    final branchLevel = heightCm < 10
        ? 0
        : heightCm < 20
        ? 1
        : heightCm < 35
        ? 2
        : 3;

    final fruitStart = maxCm * 0.34;
    final fruitMaturity = heightCm <= fruitStart
        ? 0.0
        : ((heightCm - fruitStart) / (maxCm * 0.45)).clamp(0.0, 1.0);

    final stageLabel = heightCm < 8
        ? 'Bibit Awal'
        : heightCm < 18
        ? 'Vegetatif Muda'
        : heightCm < 35
        ? 'Vegetatif Aktif'
        : fruitMaturity > 0.35
        ? 'Generatif / Berbuah'
        : 'Tajuk Berkembang';

    return SolagrowGrowthVisualMetrics(
      cropId: cropId,
      recordedHeightCm: heightCm,
      referenceMaxCm: maxCm,
      stemHeightRatio: stemRatio,
      leafPairs: leafPairs,
      branchLevel: branchLevel,
      fruitMaturity: fruitMaturity,
      stageLabel: stageLabel,
    );
  }
}

/// Visualisasi tanaman semi-3D berlapis untuk SOLAGROW yang tumbuh secara
/// proporsional mengikuti tinggi tanaman aktual (cm) dengan transisi halus
/// dan morfologi khas untuk seluruh 7 komoditas utama SOLATERRA.
class SolagrowRealisticPlantWidget extends StatelessWidget {
  final SpaceCropId cropId;
  final double? heightCm;
  final double height;
  final bool showRuler;
  final bool showHeightBadge;
  final bool compact;

  const SolagrowRealisticPlantWidget({
    super.key,
    required this.cropId,
    required this.heightCm,
    this.height = 220,
    this.showRuler = true,
    this.showHeightBadge = true,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final profile = SolaterraCropCatalog.byId(cropId);
    final actualHeight = (heightCm != null && heightCm! > 0) ? heightCm! : 0.0;
    final isMeasured = actualHeight > 0;
    final maxCm = SolagrowGrowthVisualMetrics.referenceMaxHeightFor(cropId);
    final metrics = SolagrowGrowthVisualMetrics.compute(cropId, heightCm);

    return Container(
      key: Key('solagrow_3d_stage_${cropId.name}'),
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            profile.accentColor.withValues(alpha: 0.12),
            Colors.white,
            const Color(0xFFF3F6F1),
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderRadius: BorderRadius.circular(compact ? 16 : 22),
        border: Border.all(
          color: profile.accentColor.withValues(alpha: 0.22),
          width: 1.1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: actualHeight),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (context, animatedCm, _) {
          final animMetrics = SolagrowGrowthVisualMetrics.compute(
            cropId,
            animatedCm > 0 ? animatedCm : null,
          );

          return Stack(
            children: [
              // Panggung tanaman semi-3D berlapis
              Positioned.fill(
                child: CustomPaint(
                  key: Key('solagrow_3d_canvas_${cropId.name}'),
                  painter: _Realistic3DPlantPainter(
                    cropId: cropId,
                    accentColor: profile.accentColor,
                    metrics: animMetrics,
                    compact: compact,
                  ),
                ),
              ),

              // Penggaris skala cm di sisi kiri (untuk tampilan detail)
              if (showRuler && !compact)
                Positioned(
                  left: 10,
                  top: 16,
                  bottom: 24,
                  child: _HeightScaleRuler(
                    maxCm: maxCm,
                    currentCm: animatedCm,
                    isMeasured: isMeasured,
                    accentColor: profile.accentColor,
                  ),
                ),

              // Badge fase pertumbuhan di kanan atas
              if (!compact)
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: profile.accentColor.withValues(alpha: 0.28),
                      ),
                    ),
                    child: Text(
                      metrics.stageLabel,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: profile.accentColor,
                      ),
                    ),
                  ),
                ),

              // Badge tinggi aktual (cm) di kanan bawah — tidak pernah mengarang tinggi
              if (showHeightBadge)
                Positioned(
                  bottom: 8,
                  right: 8,
                  child: Container(
                    key: Key('solagrow_height_badge_${cropId.name}'),
                    padding: EdgeInsets.symmetric(
                      horizontal: compact ? 7 : 10,
                      vertical: compact ? 3 : 5,
                    ),
                    decoration: BoxDecoration(
                      color: isMeasured
                          ? profile.accentColor
                          : Colors.black.withValues(alpha: 0.62),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      isMeasured
                          ? '${actualHeight.toStringAsFixed(actualHeight == actualHeight.roundToDouble() ? 0 : 1)} cm'
                          : 'Belum diukur',
                      style: TextStyle(
                        fontSize: compact ? 10 : 11.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _HeightScaleRuler extends StatelessWidget {
  final double maxCm;
  final double currentCm;
  final bool isMeasured;
  final Color accentColor;

  const _HeightScaleRuler({
    required this.maxCm,
    required this.currentCm,
    required this.isMeasured,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final ticks = [maxCm.round(), (maxCm * 0.5).round(), 0];
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final cm in ticks)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 1.5,
                color: accentColor.withValues(alpha: 0.45),
              ),
              const SizedBox(width: 4),
              Text(
                '$cm cm',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.black.withValues(alpha: 0.48),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _Realistic3DPlantPainter extends CustomPainter {
  final SpaceCropId cropId;
  final Color accentColor;
  final SolagrowGrowthVisualMetrics metrics;
  final bool compact;

  const _Realistic3DPlantPainter({
    required this.cropId,
    required this.accentColor,
    required this.metrics,
    required this.compact,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.52;
    final soilY = h * 0.84;

    // 1. Cahaya latar lembut 3D studio
    canvas.drawCircle(
      Offset(cx, h * 0.45),
      math.min(w, h) * 0.42,
      Paint()
        ..shader = RadialGradient(
          colors: [
            accentColor.withValues(alpha: 0.10),
            Colors.transparent,
          ],
        ).createShader(
          Rect.fromCircle(
            center: Offset(cx, h * 0.45),
            radius: math.min(w, h) * 0.42,
          ),
        ),
    );

    // 2. Bedengan tanah / media tanam 3D + bayangan kontak
    _paintSoilMound(canvas, w, h, cx, soilY);

    // Jika belum diukur, tampilkan penanda benih dorman di tanah tanpa mengarang tinggi
    if (!metrics.isMeasured) {
      _paintUnmeasuredSeedMarker(canvas, cx, soilY);
      return;
    }

    // 3. Hitung tinggi batang realistis dalam piksel
    final usableHeight = h * (compact ? 0.64 : 0.68);
    final stemHeight = usableHeight * metrics.stemHeightRatio;
    final topY = soilY - stemHeight;

    // 4. Gambar morfologi khas masing-masing dari 7 komoditas
    switch (cropId) {
      case SpaceCropId.cabaiMerahBesar:
        _paintChiliPlant(
          canvas,
          cx: cx,
          soilY: soilY,
          stemHeight: stemHeight,
          topY: topY,
          isRawit: false,
        );
        break;
      case SpaceCropId.cabaiRawit:
        _paintChiliPlant(
          canvas,
          cx: cx,
          soilY: soilY,
          stemHeight: stemHeight,
          topY: topY,
          isRawit: true,
        );
        break;
      case SpaceCropId.tomatDeterminate:
        _paintTomatoPlant(
          canvas,
          cx: cx,
          soilY: soilY,
          stemHeight: stemHeight,
          topY: topY,
          indeterminate: false,
        );
        break;
      case SpaceCropId.tomatIndeterminate:
        _paintTomatoPlant(
          canvas,
          cx: cx,
          soilY: soilY,
          stemHeight: stemHeight,
          topY: topY,
          indeterminate: true,
        );
        break;
      case SpaceCropId.terongUngu:
        _paintEggplant(
          canvas,
          cx: cx,
          soilY: soilY,
          stemHeight: stemHeight,
          topY: topY,
        );
        break;
      case SpaceCropId.kentangKonsumsi:
        _paintPotatoPlant(
          canvas,
          cx: cx,
          soilY: soilY,
          stemHeight: stemHeight,
          topY: topY,
        );
        break;
      case SpaceCropId.paprika:
        _paintPaprikaPlant(
          canvas,
          cx: cx,
          soilY: soilY,
          stemHeight: stemHeight,
          topY: topY,
        );
        break;
    }
  }

  void _paintSoilMound(
    Canvas canvas,
    double w,
    double h,
    double cx,
    double soilY,
  ) {
    final moundW = math.min(w * 0.62, compact ? 110.0 : 175.0);
    final moundH = compact ? 20.0 : 28.0;

    // Bayangan lembut di bawah gundukan tanah
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, soilY + moundH * 0.35),
        width: moundW * 1.08,
        height: moundH * 0.72,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.11),
    );

    // Gundukan tanah 3D dengan gradien pencahayaan atas-bawah
    final soilRect = Rect.fromCenter(
      center: Offset(cx, soilY + 2),
      width: moundW,
      height: moundH,
    );
    canvas.drawOval(
      soilRect,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF8D6E63), Color(0xFF5D4037)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(soilRect),
    );

    // Highlight tanah bagian atas
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx - moundW * 0.06, soilY - 2),
        width: moundW * 0.56,
        height: moundH * 0.34,
      ),
      Paint()..color = const Color(0xFFA1887F).withValues(alpha: 0.38),
    );

    // Untuk kentang matang, tampilkan indikator umbi bawah tanah halus
    if (cropId == SpaceCropId.kentangKonsumsi && metrics.fruitMaturity > 0.05) {
      final tuberScale = 0.5 + 0.5 * metrics.fruitMaturity;
      for (final dx in [-18.0, 4.0, 20.0]) {
        final rect = Rect.fromCenter(
          center: Offset(cx + dx, soilY + 4),
          width: 15 * tuberScale,
          height: 10 * tuberScale,
        );
        canvas.drawOval(
          rect,
          Paint()
            ..shader = const LinearGradient(
              colors: [Color(0xFFE5B87B), Color(0xFFB78343)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ).createShader(rect),
        );
      }
    }
  }

  void _paintUnmeasuredSeedMarker(Canvas canvas, double cx, double soilY) {
    final seedRect = Rect.fromCenter(
      center: Offset(cx, soilY - 4),
      width: 14,
      height: 10,
    );
    canvas.drawOval(
      seedRect,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFD7CCC8), Color(0xFF6D4C41)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(seedRect),
    );
  }

  /// Gambar batang silindris dengan gradien 3D (terang kiri, gelap kanan).
  void _drawShadedStem(
    Canvas canvas,
    Offset start,
    Offset end, {
    required double baseWidth,
    Color lightColor = const Color(0xFF66BB6A),
    Color darkColor = const Color(0xFF2E5D34),
  }) {
    final rect = Rect.fromPoints(start, end).inflate(baseWidth);
    final paint = Paint()
      ..shader = LinearGradient(
        colors: [lightColor, darkColor],
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
      ).createShader(rect)
      ..strokeWidth = baseWidth
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(start, end, paint);
  }

  /// Gambar daun 3D berlapis dengan gradien, tulang daun, dan kilau cahaya.
  void _drawShadedLeaf(
    Canvas canvas, {
    required Offset origin,
    required double angleRad,
    required double length,
    required double width,
    Color lightColor = const Color(0xFF5DBE66),
    Color darkColor = const Color(0xFF1F6A34),
  }) {
    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    canvas.rotate(angleRad);

    final leafPath = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(length * 0.42, -width, length, 0)
      ..quadraticBezierTo(length * 0.42, width, 0, 0)
      ..close();

    canvas.drawPath(
      leafPath,
      Paint()
        ..shader = LinearGradient(
          colors: [lightColor, darkColor],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Rect.fromLTWH(0, -width, length, width * 2)),
    );

    // Tulang daun tengah
    canvas.drawLine(
      Offset(2, 0),
      Offset(length * 0.85, 0),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.32)
        ..strokeWidth = 1.1,
    );

    canvas.restore();
  }

  /// 1 & 2. Cabai Merah Besar & Cabai Rawit
  void _paintChiliPlant(
    Canvas canvas, {
    required double cx,
    required double soilY,
    required double stemHeight,
    required double topY,
    required bool isRawit,
  }) {
    final stemWidth = (3.2 + metrics.stemHeightRatio * 3.8);
    final forkY = soilY - stemHeight * 0.56;

    // Batang utama
    _drawShadedStem(
      canvas,
      Offset(cx, soilY),
      Offset(cx, metrics.branchLevel >= 1 ? forkY : topY),
      baseWidth: stemWidth,
    );

    // Percabangan dikotom khas cabai saat tinggi >= 10 cm
    if (metrics.branchLevel >= 1) {
      final spread = (isRawit ? 26.0 : 32.0) * metrics.stemHeightRatio;
      final leftTop = Offset(cx - spread, topY + 6);
      final rightTop = Offset(cx + spread, topY + 4);
      final centerTop = Offset(cx, topY);

      _drawShadedStem(
        canvas,
        Offset(cx, forkY),
        leftTop,
        baseWidth: stemWidth * 0.72,
      );
      _drawShadedStem(
        canvas,
        Offset(cx, forkY),
        rightTop,
        baseWidth: stemWidth * 0.72,
      );
      if (metrics.branchLevel >= 2) {
        _drawShadedStem(
          canvas,
          Offset(cx, forkY),
          centerTop,
          baseWidth: stemWidth * 0.65,
        );
      }
    }

    // Daun runcing memanjang sepanjang nodus batang & cabang
    final pairs = metrics.leafPairs;
    for (var i = 0; i < pairs; i++) {
      final frac = (i + 1) / (pairs + 1);
      final nodeY = soilY - stemHeight * (0.22 + frac * 0.74);
      final spreadX = (metrics.branchLevel >= 1 && nodeY < forkY)
          ? (isRawit ? 16.0 : 20.0) * ((forkY - nodeY) / math.max(1, forkY - topY))
          : 0.0;
      final leafLen =
          (isRawit ? 15.0 : 20.0) * (0.58 + 0.52 * metrics.stemHeightRatio) * (1.0 - frac * 0.22);
      final leafW = leafLen * (isRawit ? 0.36 : 0.32);

      _drawShadedLeaf(
        canvas,
        origin: Offset(cx - spreadX, nodeY),
        angleRad: -math.pi + 0.38 + (i.isEven ? 0.08 : -0.08),
        length: leafLen,
        width: leafW,
      );
      _drawShadedLeaf(
        canvas,
        origin: Offset(cx + spreadX, nodeY),
        angleRad: -0.38 + (i.isEven ? -0.08 : 0.08),
        length: leafLen,
        width: leafW,
      );
    }

    // Buah cabai 3D saat memasuki fase generatif
    if (metrics.fruitMaturity > 0.05) {
      final fScale = 0.45 + 0.55 * metrics.fruitMaturity;
      final fruitPositions = [
        Offset(cx - 16 * metrics.stemHeightRatio, topY + 24),
        Offset(cx + 18 * metrics.stemHeightRatio, topY + 28),
        if (metrics.fruitMaturity > 0.45)
          Offset(cx - 4, topY + 18),
      ];
      for (final pos in fruitPositions) {
        _drawChiliFruit(
          canvas,
          pos,
          scale: fScale,
          upright: isRawit,
          color: isRawit ? const Color(0xFFFF5722) : const Color(0xFFD32F2F),
        );
      }
    }
  }

  void _drawChiliFruit(
    Canvas canvas,
    Offset origin, {
    required double scale,
    required bool upright,
    required Color color,
  }) {
    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    if (upright) {
      canvas.rotate(-math.pi * 0.92);
    } else {
      canvas.rotate(0.18);
    }
    final len = (upright ? 16.0 : 26.0) * scale;
    final wid = (upright ? 4.2 : 5.4) * scale;
    final path = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(wid, len * 0.45, 0, len)
      ..quadraticBezierTo(-wid, len * 0.45, 0, 0)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          colors: [color.withValues(alpha: 0.92), color],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(Rect.fromLTWH(-wid, 0, wid * 2, len)),
    );
    // Kilau glossy
    canvas.drawLine(
      Offset(-wid * 0.25, len * 0.2),
      Offset(-wid * 0.15, len * 0.65),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.45)
        ..strokeWidth = 1.3
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();
  }

  /// 3 & 4. Tomat Determinate (kompak) & Tomat Indeterminate (memanjang + ajir)
  void _paintTomatoPlant(
    Canvas canvas, {
    required double cx,
    required double soilY,
    required double stemHeight,
    required double topY,
    required bool indeterminate,
  }) {
    final stemWidth = 3.4 + metrics.stemHeightRatio * 3.8;

    // Ajir bambu penyangga khas Tomat Indeterminate saat mulai meninggi
    if (indeterminate && metrics.stemHeightRatio > 0.25) {
      final stakeX = cx + 10;
      canvas.drawLine(
        Offset(stakeX, soilY + 2),
        Offset(stakeX, topY - 12),
        Paint()
          ..color = const Color(0xFFB08D57)
          ..strokeWidth = 3.5
          ..strokeCap = StrokeCap.round,
      );
    }

    // Batang utama (sedikit berliku alami untuk indeterminate)
    if (indeterminate) {
      final midY = (soilY + topY) * 0.5;
      _drawShadedStem(
        canvas,
        Offset(cx, soilY),
        Offset(cx - 4, midY),
        baseWidth: stemWidth,
      );
      _drawShadedStem(
        canvas,
        Offset(cx - 4, midY),
        Offset(cx + 3, topY),
        baseWidth: stemWidth * 0.82,
      );
    } else {
      // Determinate: tajuk lebih kompak & bercabang simetris di bagian tengah-atas
      _drawShadedStem(
        canvas,
        Offset(cx, soilY),
        Offset(cx, topY + 6),
        baseWidth: stemWidth,
      );
      if (metrics.branchLevel >= 1) {
        final branchY = soilY - stemHeight * 0.52;
        _drawShadedStem(
          canvas,
          Offset(cx, branchY),
          Offset(cx - 28 * metrics.stemHeightRatio, topY + 14),
          baseWidth: stemWidth * 0.72,
        );
        _drawShadedStem(
          canvas,
          Offset(cx, branchY),
          Offset(cx + 28 * metrics.stemHeightRatio, topY + 14),
          baseWidth: stemWidth * 0.72,
        );
      }
    }

    // Daun majemuk tomat
    final pairs = metrics.leafPairs;
    for (var i = 0; i < pairs; i++) {
      final frac = (i + 1) / (pairs + 1);
      final nodeY = soilY - stemHeight * (0.18 + frac * 0.78);
      final leafLen =
          (indeterminate ? 22.0 : 20.0) * (0.55 + 0.50 * metrics.stemHeightRatio);
      final leafW = leafLen * 0.44;
      _drawShadedLeaf(
        canvas,
        origin: Offset(cx, nodeY),
        angleRad: -math.pi + 0.30,
        length: leafLen,
        width: leafW,
        lightColor: const Color(0xFF4CAF50),
        darkColor: const Color(0xFF1B5E20),
      );
      _drawShadedLeaf(
        canvas,
        origin: Offset(cx, nodeY),
        angleRad: -0.30,
        length: leafLen,
        width: leafW,
        lightColor: const Color(0xFF4CAF50),
        darkColor: const Color(0xFF1B5E20),
      );
    }

    // Buah tomat bulat glossy 3D (tandan vertikal untuk indeterminate, klaster untuk determinate)
    if (metrics.fruitMaturity > 0.05) {
      final r = (5.0 + 4.5 * metrics.fruitMaturity);
      final positions = indeterminate
          ? [
              Offset(cx - 14, soilY - stemHeight * 0.42),
              Offset(cx - 8, soilY - stemHeight * 0.48),
              Offset(cx + 12, soilY - stemHeight * 0.68),
              if (metrics.fruitMaturity > 0.5)
                Offset(cx - 10, soilY - stemHeight * 0.78),
            ]
          : [
              Offset(cx - 16, topY + 26),
              Offset(cx + 15, topY + 24),
              Offset(cx, topY + 18),
            ];
      for (final pos in positions) {
        _drawRoundFruit3D(
          canvas,
          pos,
          radius: r,
          highlight: const Color(0xFFFF7043),
          base: const Color(0xFFD32F2F),
        );
      }
    }
  }

  /// 5. Terong Ungu: batang kokoh bersemu ungu, daun lebar, buah terong ungu glossy
  void _paintEggplant(
    Canvas canvas, {
    required double cx,
    required double soilY,
    required double stemHeight,
    required double topY,
  }) {
    final stemWidth = 4.2 + metrics.stemHeightRatio * 4.5;
    _drawShadedStem(
      canvas,
      Offset(cx, soilY),
      Offset(cx, topY + 6),
      baseWidth: stemWidth,
      lightColor: const Color(0xFF6A8E5F),
      darkColor: const Color(0xFF4A3359),
    );

    if (metrics.branchLevel >= 1) {
      final forkY = soilY - stemHeight * 0.55;
      _drawShadedStem(
        canvas,
        Offset(cx, forkY),
        Offset(cx - 26 * metrics.stemHeightRatio, topY + 12),
        baseWidth: stemWidth * 0.7,
        lightColor: const Color(0xFF6A8E5F),
        darkColor: const Color(0xFF4A3359),
      );
      _drawShadedStem(
        canvas,
        Offset(cx, forkY),
        Offset(cx + 26 * metrics.stemHeightRatio, topY + 12),
        baseWidth: stemWidth * 0.7,
        lightColor: const Color(0xFF6A8E5F),
        darkColor: const Color(0xFF4A3359),
      );
    }

    // Daun lebar khas terong
    final pairs = math.max(2, (metrics.leafPairs * 0.75).round());
    for (var i = 0; i < pairs; i++) {
      final frac = (i + 1) / (pairs + 1);
      final nodeY = soilY - stemHeight * (0.20 + frac * 0.74);
      final leafLen = 26.0 * (0.55 + 0.55 * metrics.stemHeightRatio);
      final leafW = leafLen * 0.58;
      _drawShadedLeaf(
        canvas,
        origin: Offset(cx, nodeY),
        angleRad: -math.pi + 0.35,
        length: leafLen,
        width: leafW,
        lightColor: const Color(0xFF4F9D5A),
        darkColor: const Color(0xFF235B32),
      );
      _drawShadedLeaf(
        canvas,
        origin: Offset(cx, nodeY),
        angleRad: -0.35,
        length: leafLen,
        width: leafW,
        lightColor: const Color(0xFF4F9D5A),
        darkColor: const Color(0xFF235B32),
      );
    }

    // Buah terong ungu lonjong 3D
    if (metrics.fruitMaturity > 0.05) {
      final scale = 0.5 + 0.5 * metrics.fruitMaturity;
      for (final pos in [
        Offset(cx - 18 * metrics.stemHeightRatio, topY + 34),
        Offset(cx + 16 * metrics.stemHeightRatio, topY + 30),
      ]) {
        final rect = Rect.fromCenter(
          center: pos,
          width: 13 * scale,
          height: 24 * scale,
        );
        canvas.drawOval(
          rect,
          Paint()
            ..shader = const LinearGradient(
              colors: [Color(0xFF8E24AA), Color(0xFF4A148C)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ).createShader(rect),
        );
        // Kilau glossy ungu
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(pos.dx - 2.5 * scale, pos.dy - 3 * scale),
            width: 3 * scale,
            height: 9 * scale,
          ),
          Paint()..color = Colors.white.withValues(alpha: 0.32),
        );
        // Kelopak hijau
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(pos.dx, pos.dy - 10 * scale),
            width: 11 * scale,
            height: 8 * scale,
          ),
          0,
          math.pi,
          true,
          Paint()..color = const Color(0xFF2E7D32),
        );
      }
    }
  }

  /// 6. Kentang Konsumsi: tajuk multi-batang rimbun di atas tanah + bunga kecil
  void _paintPotatoPlant(
    Canvas canvas, {
    required double cx,
    required double soilY,
    required double stemHeight,
    required double topY,
  }) {
    final stemWidth = 3.0 + metrics.stemHeightRatio * 3.0;
    final stemOffsets = metrics.branchLevel >= 1 ? [-12.0, 0.0, 12.0] : [0.0];

    for (final dx in stemOffsets) {
      final base = Offset(cx + dx * 0.4, soilY);
      final tip = Offset(cx + dx * (1.2 + metrics.stemHeightRatio), topY + dx.abs() * 0.45);
      _drawShadedStem(canvas, base, tip, baseWidth: stemWidth);

      final count = math.max(2, (metrics.leafPairs * 0.6).round());
      for (var i = 0; i < count; i++) {
        final frac = (i + 1) / (count + 1);
        final pos = Offset.lerp(base, tip, 0.25 + frac * 0.72)!;
        final leafLen = 17.0 * (0.55 + 0.5 * metrics.stemHeightRatio);
        _drawShadedLeaf(
          canvas,
          origin: pos,
          angleRad: -math.pi + 0.45,
          length: leafLen,
          width: leafLen * 0.56,
          lightColor: const Color(0xFF66BB6A),
          darkColor: const Color(0xFF2E7D32),
        );
        _drawShadedLeaf(
          canvas,
          origin: pos,
          angleRad: -0.45,
          length: leafLen,
          width: leafLen * 0.56,
          lightColor: const Color(0xFF66BB6A),
          darkColor: const Color(0xFF2E7D32),
        );
      }
    }

    // Bunga putih-ungu halus di puncak tajuk kentang saat dewasa
    if (metrics.fruitMaturity > 0.2) {
      for (final pos in [Offset(cx - 10, topY + 6), Offset(cx + 12, topY + 10)]) {
        canvas.drawCircle(pos, 5.5, Paint()..color = const Color(0xFFF3E5F5));
        canvas.drawCircle(pos, 2.2, Paint()..color = const Color(0xFFFFCA28));
      }
    }
  }

  /// 7. Paprika: batang bercabang kuat, daun lebar hijau zamrud, buah paprika blok 3D
  void _paintPaprikaPlant(
    Canvas canvas, {
    required double cx,
    required double soilY,
    required double stemHeight,
    required double topY,
  }) {
    final stemWidth = 3.8 + metrics.stemHeightRatio * 4.2;
    final forkY = soilY - stemHeight * 0.52;

    _drawShadedStem(
      canvas,
      Offset(cx, soilY),
      Offset(cx, metrics.branchLevel >= 1 ? forkY : topY),
      baseWidth: stemWidth,
    );

    if (metrics.branchLevel >= 1) {
      final spread = 28.0 * metrics.stemHeightRatio;
      _drawShadedStem(
        canvas,
        Offset(cx, forkY),
        Offset(cx - spread, topY + 8),
        baseWidth: stemWidth * 0.75,
      );
      _drawShadedStem(
        canvas,
        Offset(cx, forkY),
        Offset(cx + spread, topY + 8),
        baseWidth: stemWidth * 0.75,
      );
    }

    // Daun lebar mengilap khas paprika
    final pairs = math.max(2, (metrics.leafPairs * 0.8).round());
    for (var i = 0; i < pairs; i++) {
      final frac = (i + 1) / (pairs + 1);
      final nodeY = soilY - stemHeight * (0.22 + frac * 0.74);
      final leafLen = 23.0 * (0.58 + 0.48 * metrics.stemHeightRatio);
      _drawShadedLeaf(
        canvas,
        origin: Offset(cx, nodeY),
        angleRad: -math.pi + 0.34,
        length: leafLen,
        width: leafLen * 0.50,
        lightColor: const Color(0xFF43A047),
        darkColor: const Color(0xFF1B5E20),
      );
      _drawShadedLeaf(
        canvas,
        origin: Offset(cx, nodeY),
        angleRad: -0.34,
        length: leafLen,
        width: leafLen * 0.50,
        lightColor: const Color(0xFF43A047),
        darkColor: const Color(0xFF1B5E20),
      );
    }

    // Buah paprika blocky 3D (merah & kuning keemasan)
    if (metrics.fruitMaturity > 0.05) {
      final s = 0.5 + 0.5 * metrics.fruitMaturity;
      _drawPaprikaFruit(
        canvas,
        Offset(cx - 16 * metrics.stemHeightRatio, topY + 30),
        scale: s,
        light: const Color(0xFFEF5350),
        dark: const Color(0xFFC62828),
      );
      _drawPaprikaFruit(
        canvas,
        Offset(cx + 16 * metrics.stemHeightRatio, topY + 28),
        scale: s,
        light: const Color(0xFFFFCA28),
        dark: const Color(0xFFEF6C00),
      );
    }
  }

  void _drawPaprikaFruit(
    Canvas canvas,
    Offset center, {
    required double scale,
    required Color light,
    required Color dark,
  }) {
    final w = 18 * scale;
    final h = 19 * scale;
    final rrect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: w, height: h),
      Radius.circular(6 * scale),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = LinearGradient(
          colors: [light, dark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(rrect.outerRect),
    );
    // Garis lobus paprika & kilau
    canvas.drawLine(
      Offset(center.dx, center.dy - h * 0.35),
      Offset(center.dx, center.dy + h * 0.38),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.14)
        ..strokeWidth = 1.2,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx - w * 0.22, center.dy - h * 0.18),
        width: 3.5 * scale,
        height: 7.5 * scale,
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.36),
    );
  }

  void _drawRoundFruit3D(
    Canvas canvas,
    Offset center, {
    required double radius,
    required Color highlight,
    required Color base,
  }) {
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.35),
          colors: [highlight, base],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
    canvas.drawCircle(
      Offset(center.dx - radius * 0.32, center.dy - radius * 0.32),
      radius * 0.22,
      Paint()..color = Colors.white.withValues(alpha: 0.45),
    );
  }

  @override
  bool shouldRepaint(covariant _Realistic3DPlantPainter oldDelegate) {
    return oldDelegate.cropId != cropId ||
        oldDelegate.metrics.stemHeightRatio != metrics.stemHeightRatio ||
        oldDelegate.metrics.leafPairs != metrics.leafPairs ||
        oldDelegate.metrics.fruitMaturity != metrics.fruitMaturity ||
        oldDelegate.metrics.isMeasured != metrics.isMeasured ||
        oldDelegate.compact != compact;
  }
}
