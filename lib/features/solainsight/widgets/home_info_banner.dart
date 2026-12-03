// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/solainsight/models/dashboard_snapshot.dart';
import 'package:solaterra/features/solainsight/widgets/insight_ui_tokens.dart';

/// Banner informasi kontekstual pada Beranda yang menyesuaikan pesan secara
/// faktual berdasarkan kondisi [DashboardSnapshot] aktual tanpa klaim buatan.
class HomeInfoBanner extends StatelessWidget {
  final DashboardSnapshot snapshot;

  const HomeInfoBanner({super.key, required this.snapshot});

  @override
  Widget build(BuildContext context) {
    final content = _resolveBannerContent(snapshot);

    return Container(
      key: const Key('home_info_banner'),
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFFE8EDDF),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(
          color: InsightUiTokens.forestGreen.withValues(alpha: 0.14),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            content.icon,
            color: InsightUiTokens.forestGreen,
            size: 24,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  content.title,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: InsightUiTokens.forestGreen,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  content.message,
                  style: const TextStyle(
                    fontSize: 11.5,
                    height: 1.45,
                    color: InsightUiTokens.forestGreen,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  ({IconData icon, String title, String message}) _resolveBannerContent(
    DashboardSnapshot snapshot,
  ) {
    if (snapshot.isCompletelyEmpty) {
      return (
        icon: Icons.lightbulb_outline_rounded,
        title: 'Mulai Dokumentasi Budidaya',
        message:
            'Belum ada tanaman yang dipantau maupun aktivitas tercatat. Mulai dari SOLAGROW untuk mencatat tanaman atau SOLASPACE untuk merencanakan lahan.',
      );
    }

    if (snapshot.monitoredPlantCount == 0) {
      return (
        icon: Icons.eco_outlined,
        title: 'Belum Ada Tanaman Dipantau',
        message:
            'Sudah ada catatan pada modul lain, namun belum ada tanaman di SOLAGROW. Tambahkan tanaman agar progres pertumbuhan ikut terpantau di Beranda.',
      );
    }

    if (snapshot.growthRecordCount == 0) {
      return (
        icon: Icons.trending_up_rounded,
        title: 'Catat Pertumbuhan Secara Berkala',
        message:
            'Anda sudah memantau ${snapshot.monitoredPlantCount} tanaman di SOLAGROW, tetapi belum ada catatan pengukuran pertumbuhan. Perbarui tinggi tanaman agar grafik di SOLAINSIGHT mulai terbentuk.',
      );
    }

    if (snapshot.activityLog.isNotEmpty) {
      final latest = snapshot.activityLog.first;
      return (
        icon: Icons.task_alt_rounded,
        title: 'Aktivitas Budidaya Terpantau',
        message:
            'Catatan terbaru berasal dari ${latest.module.label}: ${latest.title}. Buka tab Insight untuk melihat grafik dan rincian lengkap lintas modul.',
      );
    }

    return (
      icon: Icons.info_outline_rounded,
      title: 'Ringkasan Budidaya Aktif',
      message:
          '${snapshot.monitoredPlantCount} tanaman sedang dipantau dengan ${snapshot.growthRecordCount} catatan pertumbuhan tersimpan.',
    );
  }
}
