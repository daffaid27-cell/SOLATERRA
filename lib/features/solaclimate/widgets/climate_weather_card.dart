// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/solaclimate/models/climate_weather_data.dart';
import 'package:solaterra/features/solaclimate/widgets/climate_ui_tokens.dart';

/// Kartu informasi cuaca saat ini dan prakiraan beberapa hari dari Open-Meteo.
class ClimateWeatherSection extends StatelessWidget {
  final WeatherData? weather;
  final bool isLoading;
  final bool isExpired;
  final String? errorMessage;
  final VoidCallback onRefresh;
  final DateTime Function() clock;

  const ClimateWeatherSection({
    super.key,
    required this.weather,
    required this.isLoading,
    required this.isExpired,
    required this.errorMessage,
    required this.onRefresh,
    DateTime Function()? clock,
  }) : clock = clock ?? DateTime.now;

  @override
  Widget build(BuildContext context) {
    if (isLoading && weather == null) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Column(
          children: [
            CircularProgressIndicator(color: ClimateUiTokens.forestGreen),
            SizedBox(height: 12),
            Text(
              'Mengambil data cuaca aktual...',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: ClimateUiTokens.forestGreen,
              ),
            ),
          ],
        ),
      );
    }

    if (errorMessage != null && weather == null) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: ClimateUiTokens.tomatoRed.withValues(alpha: 0.35),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.cloud_off, color: ClimateUiTokens.tomatoRed),
                SizedBox(width: 8),
                Text(
                  'Data Cuaca Tidak Tersedia',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: ClimateUiTokens.tomatoRed,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              errorMessage!,
              style: const TextStyle(fontSize: 13, color: Colors.black87),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: isLoading ? null : onRefresh,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Muat Ulang Cuaca'),
              style: FilledButton.styleFrom(
                backgroundColor: ClimateUiTokens.forestGreen,
              ),
            ),
          ],
        ),
      );
    }

    if (weather == null) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Text(
          'Pilih lokasi atau aktifkan izin lokasi untuk melihat informasi cuaca aktual.',
          style: TextStyle(fontSize: 13, color: Colors.black54),
        ),
      );
    }

    final data = weather!;
    final now = clock();
    final rainText = data.precipitationMm != null
        ? '${data.precipitationMm!.toStringAsFixed(1)} mm/jam (${data.precipitationProbabilityPercent}%)'
        : 'Peluang ${data.precipitationProbabilityPercent}%';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (errorMessage != null) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: ClimateUiTokens.tomatoRed.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.wifi_off,
                  size: 18,
                  color: ClimateUiTokens.tomatoRed,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    errorMessage!,
                    style: const TextStyle(fontSize: 12, color: Colors.black87),
                  ),
                ),
              ],
            ),
          ),
        ],
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [ClimateUiTokens.forestGreen, Color(0xFF366F50)],
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          data.locationLabel,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: isExpired
                                ? ClimateUiTokens.potatoGold
                                : ClimateUiTokens.leafGreen,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            isExpired ? 'Kedaluwarsa' : data.dataSource,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: isExpired
                                  ? const Color(0xFF3E2D00)
                                  : Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    onPressed: isLoading ? null : onRefresh,
                    tooltip: 'Perbarui Cuaca',
                    icon: isLoading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.refresh, color: Colors.white),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(
                    ClimateUiTokens.weatherIconForWmoCode(data.weatherCode),
                    color: ClimateUiTokens.potatoGold,
                    size: 46,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${data.temperatureC.toStringAsFixed(1)}°C',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            height: 1.0,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          data.conditionLabel,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Column(
                children: [
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _MetricTile(
                            icon: Icons.thermostat,
                            label: 'Suhu',
                            value: '${data.temperatureC.toStringAsFixed(1)}°C',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _MetricTile(
                            icon: Icons.water_drop_outlined,
                            label: 'Kelembapan',
                            value: '${data.humidityPercent}%',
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
                          child: _MetricTile(
                            icon: Icons.grain,
                            label: 'Hujan & Peluang',
                            value: rainText,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _MetricTile(
                            icon: Icons.air,
                            label: 'Kecepatan Angin',
                            value:
                                '${data.windSpeedKmh.toStringAsFixed(1)} km/j',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Kondisi: ${data.conditionLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Diperbarui: ${ClimateUiTokens.formatDateSlash(data.observationTime)} • ${ClimateUiTokens.formatTimeHm(data.fetchedAt)}',
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (data.dailyForecasts.isNotEmpty) ...[
          const SizedBox(height: 16),
          const Text(
            'Prakiraan Beberapa Hari',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: ClimateUiTokens.forestGreen,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                for (var i = 0; i < data.dailyForecasts.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      color: Colors.black.withValues(alpha: 0.06),
                    ),
                  _DailyForecastRow(
                    forecast: data.dailyForecasts[i],
                    today: now,
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _MetricTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _MetricTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: Colors.white70),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: Colors.white70),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _DailyForecastRow extends StatelessWidget {
  final DailyWeatherForecast forecast;
  final DateTime today;

  const _DailyForecastRow({required this.forecast, required this.today});

  @override
  Widget build(BuildContext context) {
    final rainSumText = forecast.precipitationSumMm != null
        ? ' (${forecast.precipitationSumMm!.toStringAsFixed(1)} mm/hari)'
        : '';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          SizedBox(
            width: 82,
            child: Text(
              ClimateUiTokens.formatForecastDate(forecast.date, today),
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 12,
                color: ClimateUiTokens.forestGreen,
              ),
            ),
          ),
          Icon(
            ClimateUiTokens.weatherIconForWmoCode(forecast.weatherCode),
            size: 20,
            color: ClimateUiTokens.slateBlue,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  forecast.conditionLabel,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: Colors.black87,
                  ),
                ),
                Text(
                  'Hujan ${forecast.precipitationProbabilityMax}%$rainSumText • Angin ${forecast.windSpeedMaxKmh.toStringAsFixed(0)} km/j',
                  style: const TextStyle(fontSize: 10.5, color: Colors.black54),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${forecast.tempMinC.toStringAsFixed(0)}°–${forecast.tempMaxC.toStringAsFixed(0)}°C',
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 12.5,
              color: ClimateUiTokens.forestGreen,
            ),
          ),
        ],
      ),
    );
  }
}
