// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/solaclimate/models/climate_insight.dart';
import 'package:solaterra/features/solaclimate/widgets/climate_ui_tokens.dart';

/// Bagian Weather Alert pada SOLACLIMATE yang menampilkan tingkat risiko
/// Rendah, Sedang, dan Tinggi beserta alasan berbasis data cuaca.
class ClimateAlertSection extends StatelessWidget {
  final ClimateInsightBundle insights;
  final VoidCallback onRefreshWeather;

  const ClimateAlertSection({
    super.key,
    required this.insights,
    required this.onRefreshWeather,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Weather Alert',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: ClimateUiTokens.forestGreen,
          ),
        ),
        const SizedBox(height: 8),
        if (!insights.isAvailable)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: ClimateUiTokens.potatoGold.withValues(alpha: 0.8),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.info_outline,
                      size: 18,
                      color: Color(0xFF7D5D0A),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        insights.unavailableReason ??
                            'Peringatan cuaca tidak tersedia karena data belum dimuat.',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Colors.black87,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: onRefreshWeather,
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text('Perbarui Cuaca'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: ClimateUiTokens.forestGreen,
                  ),
                ),
              ],
            ),
          )
        else if (insights.alerts.isEmpty)
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: ClimateUiTokens.leafGreen.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.verified_outlined,
                  color: ClimateUiTokens.forestGreen,
                  size: 18,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Tidak ada peringatan hujan lebat, suhu ekstrem, kelembapan tinggi, atau angin kencang saat ini.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: ClimateUiTokens.forestGreen,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          ...insights.alerts.map((alert) => _WeatherAlertCard(alert: alert)),
      ],
    );
  }
}

class _WeatherAlertCard extends StatelessWidget {
  final WeatherAlert alert;

  const _WeatherAlertCard({required this.alert});

  @override
  Widget build(BuildContext context) {
    final Color accent;
    final IconData icon;
    switch (alert.riskLevel) {
      case AlertRiskLevel.tinggi:
        accent = ClimateUiTokens.tomatoRed;
        icon = Icons.warning_rounded;
      case AlertRiskLevel.sedang:
        accent = const Color(0xFFC46D14);
        icon = Icons.warning_amber_rounded;
      case AlertRiskLevel.rendah:
        accent = ClimateUiTokens.slateBlue;
        icon = Icons.info_outline_rounded;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accent, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  alert.title,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                    color: accent,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  'Risiko ${alert.riskLevel.label}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              _TinyTag(label: alert.dataBasis.label),
              _TinyTag(label: alert.metricSummary),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            alert.reason,
            style: const TextStyle(
              fontSize: 12.5,
              color: Colors.black87,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _TinyTag extends StatelessWidget {
  final String label;

  const _TinyTag({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: ClimateUiTokens.botanicalCream,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: ClimateUiTokens.forestGreen,
        ),
      ),
    );
  }
}
