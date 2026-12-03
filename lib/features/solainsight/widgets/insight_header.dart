// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/solainsight/models/dashboard_snapshot.dart';
import 'package:solaterra/features/solainsight/widgets/insight_ui_tokens.dart';

/// Bagian header halaman SOLAINSIGHT dengan judul, deskripsi, status pembaruan,
/// serta ringkasan observasi cuaca aktual terakhir (read-only) jika tersedia.
class InsightHeader extends StatelessWidget {
  final DashboardSnapshot snapshot;
  final bool hasLoadedOnce;
  final bool isLoading;
  final VoidCallback onRefresh;

  const InsightHeader({
    super.key,
    required this.snapshot,
    required this.hasLoadedOnce,
    required this.isLoading,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final latestWeather = snapshot.latestWeatherEntry;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Laporan & Analitik Budidaya',
                    style: TextStyle(
                      color: InsightUiTokens.forestGreen,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Ringkasan data aktual lintas modul SOLATERRA secara read-only.',
                    style: TextStyle(
                      color: Colors.black54,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              key: const Key('solainsight_refresh_button'),
              onPressed: isLoading ? null : onRefresh,
              tooltip: 'Muat Ulang Data',
              icon: isLoading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: InsightUiTokens.forestGreen,
                      ),
                    )
                  : const Icon(
                      Icons.refresh_rounded,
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
            _HeaderChip(
              icon: Icons.schedule_rounded,
              label: isLoading
                  ? 'Memuat data lokal...'
                  : (hasLoadedOnce
                        ? 'Diperbarui: ${InsightUiTokens.formatDateTime(snapshot.loadedAt)}'
                        : 'Menunggu pembaruan'),
              color: InsightUiTokens.forestGreen,
            ),
            if (latestWeather != null)
              _HeaderChip(
                icon: Icons.cloud_outlined,
                label:
                    'Cuaca terakhir: ${latestWeather.locationLabel} • ${latestWeather.temperatureC.toStringAsFixed(1)}°C',
                color: InsightUiTokens.slateBlue,
              ),
          ],
        ),
      ],
    );
  }
}

class _HeaderChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _HeaderChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
