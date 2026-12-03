import 'package:fl_chart/fl_chart.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/solainsight/models/grow_harvest_summary.dart';
import 'package:solaterra/features/solainsight/widgets/insight_ui_tokens.dart';

/// Helper skala sumbu Y (cm) agar rentang grafik perkembangan tinggi tanaman
/// selalu selaras kelipatan interval dan tidak bertabrakan label.
class InsightGrowthChartScale {
  InsightGrowthChartScale._();

  static ({double minY, double maxY, double interval}) computeHeightRange(
    List<InsightGrowthPoint> points,
  ) {
    assert(points.isNotEmpty);
    var minVal = points.first.newHeightCm;
    var maxVal = points.first.newHeightCm;
    for (final point in points.skip(1)) {
      if (point.newHeightCm < minVal) minVal = point.newHeightCm;
      if (point.newHeightCm > maxVal) maxVal = point.newHeightCm;
    }

    final rawSpan = maxVal - minVal;
    final double interval;
    if (rawSpan > 120.0) {
      interval = 50.0;
    } else if (rawSpan > 50.0) {
      interval = 20.0;
    } else if (rawSpan > 20.0) {
      interval = 10.0;
    } else if (rawSpan > 8.0) {
      interval = 5.0;
    } else {
      interval = 2.0;
    }

    var minY = ((minVal - interval) / interval).floor() * interval;
    if (minY < 0) minY = 0.0;
    var maxY = ((maxVal + interval) / interval).ceil() * interval;

    if (maxY - minY < interval * 3) {
      maxY = minY + interval * 3;
      if (maxY < maxVal + interval * 0.5) {
        maxY = ((maxVal + interval) / interval).ceil() * interval;
      }
    }

    return (minY: minY, maxY: maxY, interval: interval);
  }
}

/// Grafik garis perkembangan tinggi tanaman (cm) dari SOLAGROW.
///
/// Menyediakan pemilih tanaman bila terdapat >1 tanaman sehingga tinggi dari
/// tanaman berbeda tidak pernah dicampur dalam satu garis, serta menolak
/// membuat titik grafik buatan ketika pengukuran kurang dari 2 titik.
class InsightGrowthChartCard extends StatefulWidget {
  final List<InsightGrowPlant> plants;

  const InsightGrowthChartCard({super.key, required this.plants});

  @override
  State<InsightGrowthChartCard> createState() => _InsightGrowthChartCardState();
}

class _InsightGrowthChartCardState extends State<InsightGrowthChartCard> {
  int _selectedIndex = 0;

  @override
  void didUpdateWidget(covariant InsightGrowthChartCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.plants.isEmpty) {
      _selectedIndex = 0;
    } else if (_selectedIndex >= widget.plants.length) {
      _selectedIndex = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final plants = widget.plants;
    final selectedPlant = plants.isEmpty
        ? null
        : plants[_selectedIndex.clamp(0, plants.length - 1)];
    final points = selectedPlant?.history ?? const <InsightGrowthPoint>[];
    final hasEnoughPoints = points.length >= 2;

    double minCm = 0;
    double maxCm = 0;
    if (hasEnoughPoints) {
      minCm = points.first.newHeightCm;
      maxCm = points.first.newHeightCm;
      for (final p in points.skip(1)) {
        if (p.newHeightCm < minCm) minCm = p.newHeightCm;
        if (p.newHeightCm > maxCm) maxCm = p.newHeightCm;
      }
    }

    final yScale = hasEnoughPoints
        ? InsightGrowthChartScale.computeHeightRange(points)
        : null;
    final xInterval = points.length <= 5
        ? 1.0
        : ((points.length - 1) / 4).ceilToDouble();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: InsightUiTokens.forestGreen.withValues(alpha: 0.12),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.trending_up_rounded,
                size: 19,
                color: InsightUiTokens.leafGreen,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Grafik Perkembangan Tanaman (cm)',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: InsightUiTokens.forestGreen,
                  ),
                ),
              ),
              if (hasEnoughPoints) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: InsightUiTokens.botanicalCream,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${minCm.toStringAsFixed(1)}–${maxCm.toStringAsFixed(1)} cm',
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: InsightUiTokens.forestGreen,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Menampilkan riwayat tinggi per tanaman dari SOLAGROW secara terpisah.',
            style: TextStyle(fontSize: 11, color: Colors.black54, height: 1.35),
          ),
          if (plants.length > 1) ...[
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var i = 0; i < plants.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        key: Key('growth_plant_chip_$i'),
                        label: Text(plants[i].name),
                        selected: i == _selectedIndex,
                        onSelected: (_) {
                          setState(() => _selectedIndex = i);
                        },
                        selectedColor: InsightUiTokens.forestGreen,
                        backgroundColor: InsightUiTokens.botanicalCream,
                        labelStyle: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: i == _selectedIndex
                              ? Colors.white
                              : InsightUiTokens.forestGreen,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ] else if (selectedPlant != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: InsightUiTokens.botanicalCream,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Tanaman: ${selectedPlant.name} (${selectedPlant.currentHeightCm.toStringAsFixed(1)} cm)',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: InsightUiTokens.forestGreen,
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (plants.isEmpty)
            const _ChartEmptyBox(
              text:
                  'Belum ada tanaman yang dipantau di SOLAGROW. Tambahkan tanaman dan catat pembaruan tinggi agar grafik perkembangan muncul di sini.',
            )
          else if (!hasEnoughPoints)
            _ChartEmptyBox(
              text:
                  'Tanaman "${selectedPlant!.name}" baru memiliki ${points.length} catatan pengukuran tinggi. Grafik membutuhkan minimal 2 titik pengukuran nyata di SOLAGROW tanpa membuat data buatan.',
            )
          else
            SizedBox(
              height: 170,
              child: Padding(
                padding: const EdgeInsets.only(right: 12, top: 6),
                child: LineChart(
                  key: Key('growth_line_chart_${selectedPlant!.name}'),
                  LineChartData(
                    minX: 0,
                    maxX: (points.length - 1).toDouble(),
                    minY: yScale!.minY,
                    maxY: yScale.maxY,
                    clipData: const FlClipData.all(),
                    gridData: FlGridData(
                      show: true,
                      horizontalInterval: yScale.interval,
                      verticalInterval: xInterval,
                    ),
                    borderData: FlBorderData(
                      show: true,
                      border: Border.all(color: Colors.black12),
                    ),
                    lineTouchData: LineTouchData(
                      touchTooltipData: LineTouchTooltipData(
                        getTooltipItems: (touchedSpots) {
                          return touchedSpots.map((spot) {
                            final idx = spot.x.round().clamp(
                              0,
                              points.length - 1,
                            );
                            final d = points[idx].recordedAt;
                            return LineTooltipItem(
                              '${InsightUiTokens.formatDayMonth(d)}: ${spot.y.toStringAsFixed(1)} cm',
                              const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            );
                          }).toList();
                        },
                      ),
                    ),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 26,
                          interval: xInterval,
                          getTitlesWidget: (value, meta) {
                            final rounded = value.round();
                            if ((value - rounded).abs() > 0.001 ||
                                rounded < 0 ||
                                rounded >= points.length) {
                              return const SizedBox.shrink();
                            }
                            final lastIdx = points.length - 1;
                            if (rounded != lastIdx &&
                                xInterval > 1.0 &&
                                (lastIdx - rounded) < xInterval * 0.65) {
                              return const SizedBox.shrink();
                            }
                            return SideTitleWidget(
                              meta: meta,
                              space: 6,
                              fitInside: SideTitleFitInsideData.fromTitleMeta(
                                meta,
                                distanceFromEdge: 0,
                              ),
                              child: Text(
                                InsightUiTokens.formatDayMonth(
                                  points[rounded].recordedAt,
                                ),
                                maxLines: 1,
                                softWrap: false,
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: Colors.black87,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 48,
                          interval: yScale.interval,
                          getTitlesWidget: (value, meta) {
                            if (value < yScale.minY - 0.001 ||
                                value > yScale.maxY + 0.001) {
                              return const SizedBox.shrink();
                            }
                            return SideTitleWidget(
                              meta: meta,
                              space: 6,
                              child: Text(
                                '${value.round()} cm',
                                maxLines: 1,
                                softWrap: false,
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: Colors.black87,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    lineBarsData: [
                      LineChartBarData(
                        spots: [
                          for (var i = 0; i < points.length; i++)
                            FlSpot(i.toDouble(), points[i].newHeightCm),
                        ],
                        isCurved: points.length > 2,
                        preventCurveOverShooting: true,
                        color: InsightUiTokens.forestGreen,
                        barWidth: 2.8,
                        dotData: const FlDotData(show: true),
                        belowBarData: BarAreaData(
                          show: true,
                          color: InsightUiTokens.forestGreen.withValues(
                            alpha: 0.10,
                          ),
                        ),
                      ),
                    ],
                  ),
                  duration: Duration.zero,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ChartEmptyBox extends StatelessWidget {
  final String text;

  const _ChartEmptyBox({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: InsightUiTokens.botanicalCream,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          color: Colors.black87,
          height: 1.4,
        ),
      ),
    );
  }
}
