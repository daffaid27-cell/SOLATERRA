import 'package:fl_chart/fl_chart.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/solaclimate/models/climate_history.dart';
import 'package:solaterra/features/solaclimate/widgets/climate_ui_tokens.dart';

/// Bagian Weather History untuk melihat riwayat cuaca nyata yang tersimpan,
/// perubahan antar hari, dan grafik tren sederhana.
class ClimateHistorySection extends StatelessWidget {
  final List<WeatherHistoryEntry> entries;
  final WeatherHistoryEntry? selectedEntry;
  final WeatherHistoryDelta? delta;
  final ValueChanged<String> onSelectDateKey;
  final String? weatherError;
  final VoidCallback onRefreshWeather;

  const ClimateHistorySection({
    super.key,
    required this.entries,
    required this.selectedEntry,
    required this.delta,
    required this.onSelectDateKey,
    required this.weatherError,
    required this.onRefreshWeather,
  });

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.history, color: ClimateUiTokens.forestGreen),
                SizedBox(width: 8),
                Text(
                  'Riwayat Cuaca Belum Tersedia',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: ClimateUiTokens.forestGreen,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              weatherError != null
                  ? 'Data cuaca gagal diambil dari server ($weatherError). SOLACLIMATE tidak membuat riwayat tiruan.'
                  : 'Riwayat cuaca harian hanya mencatat data aktual yang berhasil dimuat dari Open-Meteo tanpa menyimpan koordinat GPS presisi.',
              style: const TextStyle(
                fontSize: 12.5,
                color: Colors.black87,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onRefreshWeather,
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Muat Cuaca Hari Ini'),
              style: OutlinedButton.styleFrom(
                foregroundColor: ClimateUiTokens.forestGreen,
              ),
            ),
          ],
        ),
      );
    }

    final current = selectedEntry ?? entries.first;
    final chronological = entries.reversed.toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Pilih Tanggal Riwayat',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: ClimateUiTokens.forestGreen,
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: entries.map((entry) {
              final isSelected = entry.uniqueKey == current.uniqueKey;
              final sameDateCount = entries
                  .where((e) => e.dateKey == entry.dateKey)
                  .length;
              final chipLabel = sameDateCount > 1
                  ? '${ClimateUiTokens.formatDateSlash(entry.date)} • ${entry.locationLabel}'
                  : ClimateUiTokens.formatDateSlash(entry.date);
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(chipLabel),
                  selected: isSelected,
                  onSelected: (_) => onSelectDateKey(entry.uniqueKey),
                  selectedColor: ClimateUiTokens.forestGreen,
                  backgroundColor: Colors.white,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isSelected
                        ? Colors.white
                        : ClimateUiTokens.forestGreen,
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
        _HistoryDetailCard(
          entry: current,
          delta: delta,
          totalDaysCount: entries.length,
        ),
        const SizedBox(height: 14),
        _HistoryTrendChartCard(chronologicalEntries: chronological),
      ],
    );
  }
}

class _HistoryDetailCard extends StatelessWidget {
  final WeatherHistoryEntry entry;
  final WeatherHistoryDelta? delta;
  final int totalDaysCount;

  const _HistoryDetailCard({
    required this.entry,
    required this.delta,
    required this.totalDaysCount,
  });

  @override
  Widget build(BuildContext context) {
    final rainText = entry.precipitationMm != null
        ? '${entry.precipitationMm!.toStringAsFixed(1)} mm/jam (${entry.precipitationProbabilityPercent}%)'
        : 'Peluang ${entry.precipitationProbabilityPercent}%';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: ClimateUiTokens.forestGreen.withValues(alpha: 0.14),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                ClimateUiTokens.weatherIconForWmoCode(entry.weatherCode),
                color: ClimateUiTokens.slateBlue,
                size: 24,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.locationLabel,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: ClimateUiTokens.forestGreen,
                      ),
                    ),
                    Text(
                      '${ClimateUiTokens.formatDateSlash(entry.date)} • ${ClimateUiTokens.formatTimeHm(entry.recordedAt)} • ${entry.conditionLabel}',
                      style: const TextStyle(fontSize: 12, color: Colors.black54),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${entry.temperatureC.toStringAsFixed(1)}°C',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: ClimateUiTokens.forestGreen,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Column(
            children: [
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _HistoryMetricBox(
                        label: 'Suhu Tercatat',
                        value: entry.tempMinC != null && entry.tempMaxC != null
                            ? '${entry.temperatureC.toStringAsFixed(1)}°C (${entry.tempMinC!.toStringAsFixed(0)}–${entry.tempMaxC!.toStringAsFixed(0)}°)'
                            : '${entry.temperatureC.toStringAsFixed(1)}°C',
                        deltaText: delta != null
                            ? _formatSigned(delta!.temperatureDeltaC, '°C')
                            : null,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _HistoryMetricBox(
                        label: 'Kelembapan',
                        value: '${entry.humidityPercent}%',
                        deltaText: delta != null
                            ? _formatSignedInt(delta!.humidityDeltaPercent, '%')
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _HistoryMetricBox(
                        label: 'Hujan & Peluang',
                        value: rainText,
                        deltaText: delta?.precipitationDeltaMm != null
                            ? _formatSigned(
                                delta!.precipitationDeltaMm!,
                                ' mm/jam',
                              )
                            : (delta != null
                                  ? 'Peluang ${_formatSignedInt(delta!.rainProbabilityDeltaPercent, '%')}'
                                  : null),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _HistoryMetricBox(
                        label: 'Kecepatan Angin',
                        value: '${entry.windSpeedKmh.toStringAsFixed(1)} km/j',
                        deltaText: delta != null
                            ? _formatSigned(delta!.windSpeedDeltaKmh, ' km/j')
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (entry.dailyPrecipitationSumMm != null) ...[
            const SizedBox(height: 8),
            Text(
              'Akumulasi hujan harian (${ClimateUiTokens.formatDateSlash(entry.date)}): ${entry.dailyPrecipitationSumMm!.toStringAsFixed(1)} mm/hari.',
              style: const TextStyle(fontSize: 11, color: Colors.black54),
            ),
          ],
          if (delta != null) ...[
            const SizedBox(height: 6),
            Text(
              'Perubahan dibandingkan catatan tanggal ${delta!.previousDateKey.split('-').reversed.join('/')}.',
              style: const TextStyle(fontSize: 11, color: Colors.black54),
            ),
          ] else if (totalDaysCount < 2) ...[
            const SizedBox(height: 8),
            const Text(
              'Perbandingan perubahan harian baru dapat dihitung setelah minimal 2 hari pengamatan cuaca aktual tersimpan.',
              style: TextStyle(fontSize: 11, color: Colors.black54),
            ),
          ],
        ],
      ),
    );
  }

  static String _formatSigned(double value, String unit) {
    final prefix = value > 0 ? '+' : '';
    return '$prefix${value.toStringAsFixed(1)}$unit';
  }

  static String _formatSignedInt(int value, String unit) {
    final prefix = value > 0 ? '+' : '';
    return '$prefix$value$unit';
  }
}

class _HistoryMetricBox extends StatelessWidget {
  final String label;
  final String value;
  final String? deltaText;

  const _HistoryMetricBox({
    required this.label,
    required this.value,
    this.deltaText,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: ClimateUiTokens.botanicalCream,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10.5, color: Colors.black54),
          ),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
              color: ClimateUiTokens.forestGreen,
            ),
          ),
          if (deltaText != null)
            Text(
              'Δ $deltaText',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10, color: Colors.black54),
            ),
        ],
      ),
    );
  }
}

class _HistoryTrendChartCard extends StatelessWidget {
  final List<WeatherHistoryEntry> chronologicalEntries;

  const _HistoryTrendChartCard({required this.chronologicalEntries});

  @override
  Widget build(BuildContext context) {
    final hasEnoughDays = chronologicalEntries.length >= 2;
    final tempScale = hasEnoughDays
        ? ClimateHistoryChartScale.computeTemperatureYAxisRange(
            chronologicalEntries,
          )
        : null;

    var minTemp = 0.0;
    var maxTemp = 0.0;
    var minRh = 0;
    var maxRh = 0;
    if (hasEnoughDays) {
      minTemp = chronologicalEntries.first.temperatureC;
      maxTemp = chronologicalEntries.first.temperatureC;
      minRh = chronologicalEntries.first.humidityPercent;
      maxRh = chronologicalEntries.first.humidityPercent;
      for (final entry in chronologicalEntries.skip(1)) {
        if (entry.temperatureC < minTemp) minTemp = entry.temperatureC;
        if (entry.temperatureC > maxTemp) maxTemp = entry.temperatureC;
        if (entry.humidityPercent < minRh) minRh = entry.humidityPercent;
        if (entry.humidityPercent > maxRh) maxRh = entry.humidityPercent;
      }
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: ClimateUiTokens.forestGreen.withValues(alpha: 0.14),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Grafik Perubahan Suhu & Kelembapan',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: ClimateUiTokens.forestGreen,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Grafik dipisah agar skala Suhu (°C) dan Kelembapan (%) terbaca proporsional dari catatan aktual.',
            style: TextStyle(fontSize: 11, color: Colors.black54, height: 1.35),
          ),
          const SizedBox(height: 12),
          if (!hasEnoughDays)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: ClimateUiTokens.botanicalCream,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Saat ini baru tercatat ${chronologicalEntries.length} hari pengamatan cuaca aktual. Grafik membutuhkan minimal 2 hari data nyata yang tersimpan agar perubahan suhu dan kelembapan dapat dibandingkan tanpa membuat data palsu.',
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.black87,
                  height: 1.4,
                ),
              ),
            )
          else ...[
            _SingleMetricTrendPanel(
              title: 'Tren Suhu Udara (°C)',
              rangeSummary:
                  '${minTemp.toStringAsFixed(1)}–${maxTemp.toStringAsFixed(1)}°C',
              color: ClimateUiTokens.forestGreen,
              entries: chronologicalEntries,
              minY: tempScale!.minY,
              maxY: tempScale.maxY,
              yInterval: tempScale.interval,
              valueSelector: (e) => e.temperatureC,
              yLabelFormatter: (v) => '${v.round()}°C',
              tooltipFormatter: (d, v) =>
                  '${_formatDayMonth(d)}: ${v.toStringAsFixed(1)}°C',
            ),
            const SizedBox(height: 14),
            _SingleMetricTrendPanel(
              title: 'Tren Kelembapan Relatif (%)',
              rangeSummary: '$minRh–$maxRh%',
              color: ClimateUiTokens.slateBlue,
              entries: chronologicalEntries,
              minY: 0,
              maxY: 100,
              yInterval: 25,
              valueSelector: (e) => e.humidityPercent.toDouble(),
              yLabelFormatter: (v) => '${v.round()}%',
              tooltipFormatter: (d, v) =>
                  '${_formatDayMonth(d)}: ${v.round()}%',
            ),
          ],
        ],
      ),
    );
  }

  static String _formatDayMonth(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
}

/// Helper skala grafik riwayat agar rentang sumbu Y suhu adaptif dan teruji.
class ClimateHistoryChartScale {
  ClimateHistoryChartScale._();

  static ({double minY, double maxY, double interval})
  computeTemperatureYAxisRange(List<WeatherHistoryEntry> entries) {
    assert(entries.isNotEmpty);
    var minVal = entries.first.temperatureC;
    var maxVal = entries.first.temperatureC;
    for (final entry in entries.skip(1)) {
      if (entry.temperatureC < minVal) minVal = entry.temperatureC;
      if (entry.temperatureC > maxVal) maxVal = entry.temperatureC;
    }

    final rawSpan = maxVal - minVal;
    final double interval;
    if (rawSpan > 24.0) {
      interval = 10.0;
    } else if (rawSpan > 12.0) {
      interval = 5.0;
    } else if (rawSpan > 8.0) {
      interval = 4.0;
    } else {
      interval = 2.0;
    }

    var minY = ((minVal - 2.0) / interval).floor() * interval;
    var maxY = ((maxVal + 2.0) / interval).ceil() * interval;

    // Jaga rentang minimal 8°C agar fluktuasi kecil tetap terlihat proporsional.
    if (maxY - minY < 8.0) {
      final mid = (minVal + maxVal) / 2.0;
      minY = ((mid - 4.0) / interval).floor() * interval;
      maxY = minY + 8.0;
      if (maxY < maxVal + 1.0) {
        maxY = ((maxVal + 1.0) / interval).ceil() * interval;
      }
      if (minY > minVal - 1.0) {
        minY = ((minVal - 1.0) / interval).floor() * interval;
      }
    }

    return (minY: minY, maxY: maxY, interval: interval);
  }
}

class _SingleMetricTrendPanel extends StatelessWidget {
  final String title;
  final String rangeSummary;
  final Color color;
  final List<WeatherHistoryEntry> entries;
  final double minY;
  final double maxY;
  final double yInterval;
  final double Function(WeatherHistoryEntry) valueSelector;
  final String Function(double) yLabelFormatter;
  final String Function(DateTime, double) tooltipFormatter;

  const _SingleMetricTrendPanel({
    required this.title,
    required this.rangeSummary,
    required this.color,
    required this.entries,
    required this.minY,
    required this.maxY,
    required this.yInterval,
    required this.valueSelector,
    required this.yLabelFormatter,
    required this.tooltipFormatter,
  });

  @override
  Widget build(BuildContext context) {
    final xInterval = entries.length <= 5
        ? 1.0
        : ((entries.length - 1) / 4).ceilToDouble();

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      decoration: BoxDecoration(
        color: ClimateUiTokens.botanicalCream.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: color.withValues(alpha: 0.22)),
                ),
                child: Text(
                  rangeSummary,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 155,
            child: Padding(
              padding: const EdgeInsets.only(right: 12, top: 6),
              child: LineChart(
                LineChartData(
                  minX: 0,
                  maxX: (entries.length - 1).toDouble(),
                  minY: minY,
                  maxY: maxY,
                  clipData: const FlClipData.all(),
                  gridData: FlGridData(
                    show: true,
                    horizontalInterval: yInterval,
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
                            entries.length - 1,
                          );
                          return LineTooltipItem(
                            tooltipFormatter(entries[idx].date, spot.y),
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
                              rounded >= entries.length) {
                            return const SizedBox.shrink();
                          }
                          final lastIndex = entries.length - 1;
                          if (rounded != lastIndex &&
                              xInterval > 1.0 &&
                              (lastIndex - rounded) < xInterval * 0.65) {
                            return const SizedBox.shrink();
                          }
                          final d = entries[rounded].date;
                          return SideTitleWidget(
                            meta: meta,
                            space: 6,
                            fitInside: SideTitleFitInsideData.fromTitleMeta(
                              meta,
                              distanceFromEdge: 0,
                            ),
                            child: Text(
                              '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}',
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
                        reservedSize: 44,
                        interval: yInterval,
                        getTitlesWidget: (value, meta) {
                          if (value < minY - 0.001 || value > maxY + 0.001) {
                            return const SizedBox.shrink();
                          }
                          return SideTitleWidget(
                            meta: meta,
                            space: 6,
                            child: Text(
                              yLabelFormatter(value),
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
                        for (var i = 0; i < entries.length; i++)
                          FlSpot(i.toDouble(), valueSelector(entries[i])),
                      ],
                      isCurved: entries.length > 2,
                      preventCurveOverShooting: true,
                      color: color,
                      barWidth: 2.8,
                      dotData: const FlDotData(show: true),
                      belowBarData: BarAreaData(
                        show: true,
                        color: color.withValues(alpha: 0.10),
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
