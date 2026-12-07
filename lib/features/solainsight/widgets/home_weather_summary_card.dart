// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/core/constants/solaterra_assets.dart';
import 'package:solaterra/features/solaclimate/models/climate_history.dart';
import 'package:solaterra/features/solainsight/widgets/insight_ui_tokens.dart';

/// Kartu Ringkasan Cuaca pada Beranda yang menampilkan observasi aktual terakhir
/// dari SOLACLIMATE melalui `DashboardSnapshot` secara read-only.
///
/// Tidak pernah membuat data cuaca simulasi dan tidak pernah menjalankan request
/// GPS/HTTP otomatis saat Beranda dibuka.
class HomeWeatherSummaryCard extends StatelessWidget {
  final WeatherHistoryEntry? latestWeather;
  final VoidCallback onOpenClimate;

  const HomeWeatherSummaryCard({
    super.key,
    required this.latestWeather,
    required this.onOpenClimate,
  });

  @override
  Widget build(BuildContext context) {
    final entry = latestWeather;

    return Container(
      key: const Key('home_weather_card'),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFF1F8FF), Color(0xFFFFFCF5)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: const Color(0xFF3B8EDC).withValues(alpha: 0.18),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1B4D2E).withValues(alpha: 0.045),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: entry == null ? _buildEmptyState() : _buildWeatherContent(entry),
    );
  }

  Widget _buildEmptyState() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              height: 46,
              width: 46,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Image.asset(
                SolaterraAssets.featureSolaclimate,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const Icon(
                  Icons.cloud_outlined,
                  color: InsightUiTokens.slateBlue,
                  size: 22,
                ),
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ringkasan Cuaca Terakhir',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      color: InsightUiTokens.forestGreen,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Belum ada riwayat observasi cuaca tersimpan.',
                    style: TextStyle(fontSize: 11.5, color: Colors.black54),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        const Text(
          'Buka SOLACLIMATE untuk mengambil data cuaca aktual sesuai lokasi Anda. Beranda tidak membuat perkiraan simulasi.',
          style: TextStyle(fontSize: 11.5, color: Colors.black87, height: 1.4),
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            key: const Key('home_weather_open_climate_button'),
            onPressed: onOpenClimate,
            icon: const Icon(Icons.cloud_sync_outlined, size: 16),
            label: const Text('Buka SOLACLIMATE'),
            style: OutlinedButton.styleFrom(
              foregroundColor: InsightUiTokens.forestGreen,
              side: BorderSide(
                color: InsightUiTokens.forestGreen.withValues(alpha: 0.35),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              textStyle: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildWeatherContent(WeatherHistoryEntry entry) {
    return InkWell(
      key: const Key('home_weather_open_climate_button'),
      borderRadius: BorderRadius.circular(14),
      onTap: onOpenClimate,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 48,
                width: 48,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Image.asset(
                  SolaterraAssets.featureSolaclimate,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const Icon(
                    Icons.cloud_done_outlined,
                    color: InsightUiTokens.slateBlue,
                    size: 24,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Observasi Cuaca Terakhir',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Colors.black54,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      entry.locationLabel,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: InsightUiTokens.forestGreen,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${entry.temperatureC.toStringAsFixed(1)}°C',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: InsightUiTokens.forestGreen,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _WeatherPill(
                icon: Icons.wb_cloudy_outlined,
                label: entry.conditionLabel,
              ),
              _WeatherPill(
                icon: Icons.water_drop_outlined,
                label: 'Kelembapan ${entry.humidityPercent}%',
              ),
              _WeatherPill(
                icon: Icons.air_rounded,
                label: 'Angin ${entry.windSpeedKmh.toStringAsFixed(1)} km/j',
              ),
              _WeatherPill(
                icon: Icons.schedule_rounded,
                label: InsightUiTokens.formatDateTime(entry.recordedAt),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WeatherPill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _WeatherPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: InsightUiTokens.botanicalCream,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: InsightUiTokens.slateBlue),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: InsightUiTokens.forestGreen,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
