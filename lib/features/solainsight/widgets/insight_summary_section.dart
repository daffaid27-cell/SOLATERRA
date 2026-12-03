// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/solainsight/models/dashboard_snapshot.dart';
import 'package:solaterra/features/solainsight/widgets/insight_ui_tokens.dart';

/// Kartu Evaluasi Ringkas Budidaya berbasis fakta aktual dari [DashboardSnapshot].
///
/// Tidak pernah membuat kesimpulan agronomis atau klaim diagnosis yang tidak
/// didukung oleh data tersimpan.
class InsightSummarySection extends StatelessWidget {
  final DashboardSnapshot snapshot;

  const InsightSummarySection({super.key, required this.snapshot});

  List<String> _buildFactualStatements() {
    if (snapshot.isCompletelyEmpty) {
      return const [
        'Belum ada data budidaya yang tercatat pada seluruh modul. Mulai catat tanaman di SOLAGROW, hasil panen di SOLAHARVEST, rencana lahan di SOLASPACE, atau pemeriksaan di SOLASOIL dan SOLACARE agar ringkasan terisi otomatis.',
      ];
    }

    final lines = <String>[];

    if (snapshot.monitoredPlantCount == 0) {
      lines.add('Data pertumbuhan tanaman di SOLAGROW belum tersedia.');
    } else if (snapshot.growthRecordCount == 0) {
      lines.add(
        'Terdapat ${snapshot.monitoredPlantCount} tanaman dipantau di SOLAGROW, namun belum ada catatan pembaruan tinggi.',
      );
    } else {
      lines.add(
        'Terdapat ${snapshot.monitoredPlantCount} tanaman dipantau di SOLAGROW dengan ${snapshot.growthRecordCount} catatan pengukuran pertumbuhan.',
      );
    }

    if (snapshot.harvestRecordCount == 0) {
      lines.add('Belum ada catatan hasil panen di SOLAHARVEST.');
    } else {
      lines.add(
        'Total hasil panen tercatat ${InsightUiTokens.formatKg(snapshot.totalHarvestKg)} kg dari ${snapshot.harvestRecordCount} catatan panen.',
      );
    }

    if (snapshot.activeManualSpacePlanCount > 0 ||
        snapshot.totalAiGardenRecordCount > 0) {
      final failed = snapshot.failedAiGardenPlanCount;
      lines.add(
        'SOLASPACE mencatat ${snapshot.activeManualSpacePlanCount} rencana lahan manual aktif dan ${snapshot.aiGardenPlanCount} rencana AI Garden berhasil${failed > 0 ? ' ($failed gagal analisis)' : ''}.',
      );
    }

    if (snapshot.soilAnalyses.isNotEmpty ||
        snapshot.careRecords.isNotEmpty ||
        snapshot.seedAnalyses.isNotEmpty) {
      final seedPart = snapshot.seedAnalyses.isNotEmpty
          ? ', serta ${snapshot.seedAnalyses.length} evaluasi benih/bibit (SOLASEED)'
          : '';
      lines.add(
        'Tersimpan ${snapshot.soilAnalyses.length} pemeriksaan tanah (SOLASOIL) dan ${snapshot.careRecords.length} pemeriksaan tanaman (SOLACARE)$seedPart.',
      );
    }

    final weather = snapshot.latestWeatherEntry;
    if (weather != null) {
      lines.add(
        'Observasi cuaca terakhir SOLACLIMATE di ${weather.locationLabel}: ${weather.temperatureC.toStringAsFixed(1)}°C, kelembapan ${weather.humidityPercent}% (${weather.conditionLabel}).',
      );
    }

    return lines;
  }

  @override
  Widget build(BuildContext context) {
    final statements = _buildFactualStatements();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [InsightUiTokens.forestGreen, Color(0xFF346A4D)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.insights_rounded,
                color: InsightUiTokens.potatoGold,
                size: 19,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Evaluasi Ringkas',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: InsightUiTokens.potatoGold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < statements.length; i++) ...[
            if (i > 0) const SizedBox(height: 5),
            Text(
              statements[i],
              style: const TextStyle(
                fontSize: 12,
                color: Colors.white,
                height: 1.42,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
