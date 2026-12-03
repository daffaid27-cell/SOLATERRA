import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';
import 'package:solaterra/features/solaspace/models/space_plan_record.dart';
import 'package:solaterra/features/solaspace/widgets/space_ui_formatters.dart';

/// Palet warna lokal SOLASPACE yang selaras dengan identitas visual SOLATERRA.
///
/// Didefinisikan secara mandiri di dalam fitur SOLASPACE agar tidak perlu
/// mengimpor `lib/main.dart` dan mencegah circular import.
class SpaceColors {
  SpaceColors._();

  static const Color forestGreen = Color(0xFF24543A);
  static const Color forestGreenLight = Color(0xFF39744D);
  static const Color leafGreen = Color(0xFF79A95B);
  static const Color tomatoRed = Color(0xFFD94B45);
  static const Color eggplantPurple = Color(0xFF80518D);
  static const Color potatoGold = Color(0xFFE6C77A);
  static const Color botanicalCream = Color(0xFFF4F1E7);
  static const Color infoBackground = Color(0xFFE8EDDF);
}

/// Visualisasi skematik tata letak lahan, wadah/polibag, atau bedengan
/// berbasis hasil aktual [SpacePlanResult] dari `SpacePlannerService`.
///
/// Prinsip integritas visual:
/// - Hanya menggambar berdasarkan parameter hasil kalkulasi (`layoutRows`,
///   `layoutColumns`, `bedCount`, `rowsPerBed`, `plantsPerRowInBed`,
///   `containerCount`, `estimatedPlantCapacity`).
/// - Tidak pernah menggambar lebih banyak elemen daripada kapasitas hasil.
/// - Disertai legenda dan catatan bahwa visualisasi bersifat skematik
///   (bukan gambar ukur lapangan presisi).
class SpaceLayoutCanvas extends StatelessWidget {
  final SpaceCultivationMethod? method;
  final SpaceDimensions? dimensions;
  final SpacePlanResult? result;
  final double height;

  const SpaceLayoutCanvas({
    super.key,
    this.method,
    this.dimensions,
    this.result,
    this.height = 230,
  });

  bool get _canRenderSchematic {
    final current = result;
    if (current == null) return false;
    final capacity = current.estimatedPlantCapacity ?? 0;
    if (capacity <= 0) return false;
    final hasBedLayout =
        method == SpaceCultivationMethod.bedengan && (current.bedCount ?? 0) > 0;
    final hasGridLayout =
        (current.layoutRows ?? 0) > 0 && (current.layoutColumns ?? 0) > 0;
    return hasBedLayout || hasGridLayout;
  }

  @override
  Widget build(BuildContext context) {
    if (!_canRenderSchematic) {
      return _buildPlaceholder();
    }

    final current = result!;
    final isBedMethod =
        method == SpaceCultivationMethod.bedengan && (current.bedCount ?? 0) > 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          height: height,
          decoration: BoxDecoration(
            color: SpaceColors.botanicalCream,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: SpaceColors.forestGreen.withValues(alpha: 0.25),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InteractiveViewer(
            minScale: 1.0,
            maxScale: 3.5,
            boundaryMargin: const EdgeInsets.all(16),
            child: LayoutBuilder(
              builder: (context, constraints) {
                return CustomPaint(
                  size: Size(constraints.maxWidth, constraints.maxHeight),
                  painter: _SpaceLayoutPainter(
                    method: method,
                    dimensions: dimensions,
                    result: current,
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 12,
          runSpacing: 6,
          children: [
            const _LegendItem(
              color: SpaceColors.infoBackground,
              borderColor: SpaceColors.forestGreen,
              label: 'Area Efektif',
            ),
            if (isBedMethod) ...[
              _LegendItem(
                color: SpaceColors.leafGreen.withValues(alpha: 0.28),
                borderColor: SpaceColors.forestGreen,
                label: 'Bedengan (${current.bedCount})',
              ),
              _LegendItem(
                color: SpaceColors.potatoGold.withValues(alpha: 0.45),
                borderColor: SpaceColors.potatoGold,
                label: 'Parit',
              ),
              const _LegendItem(
                color: SpaceColors.forestGreen,
                borderColor: SpaceColors.forestGreen,
                label: 'Titik Tanaman',
                isCircle: true,
              ),
            ] else ...[
              _LegendItem(
                color: SpaceColors.leafGreen.withValues(alpha: 0.75),
                borderColor: SpaceColors.forestGreen,
                label: current.containerCount != null
                    ? 'Wadah/Polibag (${SpaceUiFormatters.formatInteger(current.containerCount)})'
                    : 'Titik Tanaman',
                isCircle: true,
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Text(
          _buildSchematicSummary(current, isBedMethod),
          style: const TextStyle(
            color: Colors.black54,
            fontSize: 11,
            height: 1.4,
          ),
        ),
      ],
    );
  }

  String _buildSchematicSummary(SpacePlanResult current, bool isBedMethod) {
    final dimSummary = dimensions != null
        ? 'Lahan ${SpaceUiFormatters.formatDecimal(dimensions!.lengthCm / 100.0)} × '
            '${SpaceUiFormatters.formatDecimal(dimensions!.widthCm / 100.0)} m'
        : 'Lahan terukur';
    final layoutDetail = isBedMethod
        ? '${current.bedCount} bedengan (${current.bedOrientation?.displayName ?? 'orientasi baku'})'
        : '${current.layoutRows} baris × ${current.layoutColumns} kolom';
    final capDetail =
        '${SpaceUiFormatters.formatInteger(current.estimatedPlantCapacity)} tanaman';
    return '$dimSummary • Tata letak: $layoutDetail • Kapasitas: $capDetail. '
        'Cubit untuk memperbesar. Skema visual bersifat proporsional dari hasil '
        'kalkulasi dan bukan gambar ukur lapangan presisi.';
  }

  Widget _buildPlaceholder() {
    final capacity = result?.estimatedPlantCapacity;
    final title = capacity == 0
        ? 'Tidak ada kapasitas tanam untuk digambar'
        : 'Pratinjau tata letak belum tersedia';
    final caption = capacity == 0
        ? 'Dimensi area efektif tidak mencukupi untuk menempatkan wadah atau '
            'bedengan sesuai parameter yang dimasukkan.'
        : (method != null && dimensions != null && dimensions!.areaSqm > 0)
            ? 'Metode: ${method!.displayName} • '
                'Luas bidang: ${SpaceUiFormatters.formatAreaSqm(dimensions!.areaSqm)}.'
            : 'Denah polibag, bedengan, atau greenhouse akan digambar '
                'berdasarkan hasil kalkulasi kapasitas tervalidasi.';

    return Container(
      width: double.infinity,
      height: height,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: SpaceColors.botanicalCream,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: SpaceColors.forestGreen.withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.grid_view_outlined,
            size: 34,
            color: SpaceColors.forestGreen.withValues(alpha: 0.65),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: SpaceColors.forestGreen,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            caption,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.black54,
              fontSize: 11,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final Color borderColor;
  final String label;
  final bool isCircle;

  const _LegendItem({
    required this.color,
    required this.borderColor,
    required this.label,
    this.isCircle = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            shape: isCircle ? BoxShape.circle : BoxShape.rectangle,
            borderRadius: isCircle ? null : BorderRadius.circular(3),
            border: Border.all(color: borderColor, width: 1),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            color: SpaceColors.forestGreen,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _SpaceLayoutPainter extends CustomPainter {
  final SpaceCultivationMethod? method;
  final SpaceDimensions? dimensions;
  final SpacePlanResult result;

  /// Batas tampilan titik agar ponsel tetap responsif pada lahan sangat luas,
  /// tanpa pernah melebihi kapasitas aktual dari [result].
  static const int _maxVisualColsPerBand = 24;
  static const int _maxVisualRowsPerBand = 18;
  static const int _maxVisualBeds = 16;

  const _SpaceLayoutPainter({
    required this.method,
    required this.dimensions,
    required this.result,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const outerPad = 18.0;
    final availableW = math.max(20.0, size.width - outerPad * 2);
    final availableH = math.max(20.0, size.height - outerPad * 2);

    final rawLength = (dimensions?.lengthCm ?? result.effectiveLengthCm ?? 100.0)
        .clamp(1.0, 1000000.0);
    final rawWidth = (dimensions?.widthCm ?? result.effectiveWidthCm ?? 100.0)
        .clamp(1.0, 1000000.0);
    final aspect = (rawLength / rawWidth).clamp(0.45, 2.8);

    double plotW;
    double plotH;
    if (availableW / availableH > aspect) {
      plotH = availableH;
      plotW = plotH * aspect;
    } else {
      plotW = availableW;
      plotH = plotW / aspect;
    }

    final plotLeft = (size.width - plotW) / 2;
    final plotTop = (size.height - plotH) / 2;
    final plotRect = Rect.fromLTWH(plotLeft, plotTop, plotW, plotH);

    // Bidang lahan luar
    final landFill = Paint()..color = Colors.white;
    final landBorder = Paint()
      ..color = SpaceColors.forestGreen.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawRRect(
      RRect.fromRectAndRadius(plotRect, const Radius.circular(8)),
      landFill,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(plotRect, const Radius.circular(8)),
      landBorder,
    );

    // Area efektif proporsional
    final effRatioW =
        (result.effectiveLengthCm != null && dimensions != null && dimensions!.lengthCm > 0)
            ? (result.effectiveLengthCm! / dimensions!.lengthCm).clamp(0.2, 1.0)
            : 0.92;
    final effRatioH =
        (result.effectiveWidthCm != null && dimensions != null && dimensions!.widthCm > 0)
            ? (result.effectiveWidthCm! / dimensions!.widthCm).clamp(0.2, 1.0)
            : 0.92;

    final innerPadX = (plotW * (1 - effRatioW)) / 2;
    final innerPadY = (plotH * (1 - effRatioH)) / 2;
    final effRect = Rect.fromLTRB(
      plotRect.left + math.max(6.0, innerPadX),
      plotRect.top + math.max(6.0, innerPadY),
      plotRect.right - math.max(6.0, innerPadX),
      plotRect.bottom - math.max(6.0, innerPadY),
    );

    final effFill = Paint()..color = SpaceColors.infoBackground;
    final effBorder = Paint()
      ..color = SpaceColors.forestGreen.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawRect(effRect, effFill);
    canvas.drawRect(effRect, effBorder);

    final isBedMethod =
        method == SpaceCultivationMethod.bedengan && (result.bedCount ?? 0) > 0;
    if (isBedMethod) {
      _paintBeds(canvas, effRect);
    } else {
      _paintContainerOrPlantGrid(canvas, effRect);
    }
  }

  void _paintBeds(Canvas canvas, Rect effRect) {
    final totalBeds = result.bedCount ?? 0;
    final totalCapacity = result.estimatedPlantCapacity ?? 0;
    if (totalBeds <= 0 || totalCapacity <= 0) return;

    final bedsToDraw = math.min(totalBeds, _maxVisualBeds);
    final alongWidth = result.bedOrientation == SpaceBedOrientation.alongWidth;
    final includeOuter = result.includeOuterFurrows == true;
    final furrowCount = includeOuter ? bedsToDraw + 1 : math.max(0, bedsToDraw - 1);

    // Proporsi visual bedengan : parit = 3 : 1
    final totalUnits = bedsToDraw * 3.0 + furrowCount * 1.0;
    final unitPx =
        (alongWidth ? effRect.width : effRect.height) / totalUnits;
    final bedThick = unitPx * 3.0;
    final furrowThick = unitPx * 1.0;

    final bedFill = Paint()..color = SpaceColors.leafGreen.withValues(alpha: 0.28);
    final bedBorder = Paint()
      ..color = SpaceColors.forestGreen.withValues(alpha: 0.65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    final furrowFill = Paint()
      ..color = SpaceColors.potatoGold.withValues(alpha: 0.40);
    final plantPaint = Paint()..color = SpaceColors.forestGreen;

    final rowsPerBed = math.max(1, result.rowsPerBed ?? 1);
    final plantsPerRow = math.max(1, result.plantsPerRowInBed ?? 1);
    final drawnRowsPerBed = math.min(rowsPerBed, 4);
    final drawnPlantsPerRow = math.min(plantsPerRow, _maxVisualColsPerBand);

    var cursor = alongWidth ? effRect.left : effRect.top;
    var drawnPlants = 0;

    if (includeOuter) {
      final fRect = alongWidth
          ? Rect.fromLTWH(cursor, effRect.top, furrowThick, effRect.height)
          : Rect.fromLTWH(effRect.left, cursor, effRect.width, furrowThick);
      canvas.drawRect(fRect, furrowFill);
      cursor += furrowThick;
    }

    for (var b = 0; b < bedsToDraw; b++) {
      final bedRect = alongWidth
          ? Rect.fromLTWH(cursor, effRect.top, bedThick, effRect.height)
          : Rect.fromLTWH(effRect.left, cursor, effRect.width, bedThick);
      canvas.drawRRect(
        RRect.fromRectAndRadius(bedRect, const Radius.circular(4)),
        bedFill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bedRect, const Radius.circular(4)),
        bedBorder,
      );

      // Gambar titik tanaman di dalam bedengan tanpa melebihi totalCapacity
      final dotRadius = math.min(
        3.5,
        math.max(1.5, math.min(bedThick / (drawnRowsPerBed * 3.0), 3.5)),
      );
      for (var r = 0; r < drawnRowsPerBed; r++) {
        for (var p = 0; p < drawnPlantsPerRow; p++) {
          if (drawnPlants >= totalCapacity) break;
          final fracRow = (r + 0.5) / drawnRowsPerBed;
          final fracPlant = (p + 0.5) / drawnPlantsPerRow;
          final center = alongWidth
              ? Offset(
                  bedRect.left + bedRect.width * fracRow,
                  bedRect.top + bedRect.height * fracPlant,
                )
              : Offset(
                  bedRect.left + bedRect.width * fracPlant,
                  bedRect.top + bedRect.height * fracRow,
                );
          canvas.drawCircle(center, dotRadius, plantPaint);
          drawnPlants++;
        }
      }

      cursor += bedThick;
      if (b < bedsToDraw - 1 || includeOuter) {
        final fRect = alongWidth
            ? Rect.fromLTWH(cursor, effRect.top, furrowThick, effRect.height)
            : Rect.fromLTWH(effRect.left, cursor, effRect.width, furrowThick);
        canvas.drawRect(fRect, furrowFill);
        cursor += furrowThick;
      }
    }
  }

  void _paintContainerOrPlantGrid(Canvas canvas, Rect effRect) {
    final rows = result.layoutRows ?? 0;
    final cols = result.layoutColumns ?? 0;
    final maxItems =
        result.containerCount ?? result.estimatedPlantCapacity ?? 0;
    if (rows <= 0 || cols <= 0 || maxItems <= 0) return;

    final drawRows = math.min(rows, _maxVisualRowsPerBand);
    final drawCols = math.min(cols, _maxVisualColsPerBand);

    final cellW = effRect.width / drawCols;
    final cellH = effRect.height / drawRows;
    final radius = math.min(
      8.0,
      math.max(2.0, math.min(cellW, cellH) * 0.34),
    );

    final fillPaint = Paint()
      ..color = SpaceColors.leafGreen.withValues(alpha: 0.78);
    final strokePaint = Paint()
      ..color = SpaceColors.forestGreen
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;

    var drawn = 0;
    for (var r = 0; r < drawRows; r++) {
      for (var c = 0; c < drawCols; c++) {
        if (drawn >= maxItems) return;
        final cx = effRect.left + (c + 0.5) * cellW;
        final cy = effRect.top + (r + 0.5) * cellH;
        final center = Offset(cx, cy);
        canvas.drawCircle(center, radius, fillPaint);
        canvas.drawCircle(center, radius, strokePaint);
        drawn++;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SpaceLayoutPainter oldDelegate) {
    return oldDelegate.method != method ||
        oldDelegate.dimensions != dimensions ||
        oldDelegate.result != result;
  }
}
