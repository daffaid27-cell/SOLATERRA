import 'dart:typed_data';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:solaterra/features/cloud_sync/widgets/cloud_photo_image.dart';

/// Palet warna standar SOLATERRA yang digunakan bersama pada halaman SOLACARE.
class CareColors {
  CareColors._();

  static const Color forestGreen = Color(0xFF24543A);
  static const Color leafGreen = Color(0xFF79A95B);
  static const Color tomatoRed = Color(0xFFD94B45);
  static const Color eggplantPurple = Color(0xFF80518D);
  static const Color potatoGold = Color(0xFFE6C77A);
  static const Color botanicalCream = Color(0xFFF4F1E7);
  static const Color disclaimerBackground = Color(0xFFE8EDDF);
}

/// Memformat tanggal dan waktu pemeriksaan ke format ringkas `d/m/y • HH:mm`.
String formatCareDateTime(DateTime dt) {
  final hour = dt.hour.toString().padLeft(2, '0');
  final minute = dt.minute.toString().padLeft(2, '0');
  return '${dt.day}/${dt.month}/${dt.year} • $hour:$minute';
}

/// Memformat label jenis tanaman pada kartu riwayat dan halaman detail.
String formatCarePlantTitle({
  required String selectedPlantType,
  required String autoDetectLabel,
  String? detectedPlantType,
  bool isPlantUncertain = false,
}) {
  if (selectedPlantType != autoDetectLabel) {
    return selectedPlantType;
  }
  final detected = detectedPlantType?.trim();
  if (detected == null || detected.isEmpty) {
    return autoDetectLabel;
  }
  if (isPlantUncertain) {
    return '$detected ($autoDetectLabel)';
  }
  return '$detected ($autoDetectLabel)';
}

/// Menampilkan [SnackBar] dengan gaya konsisten di halaman SOLACARE.
void showCareSnackBar(
  BuildContext context,
  String message, {
  bool isError = false,
}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor: isError ? CareColors.tomatoRed : null,
    ),
  );
}

/// Badge status pemeriksaan SOLACARE yang membedakan tiap status secara visual.
class CareStatusBadge extends StatelessWidget {
  final String status;
  final bool compact;

  const CareStatusBadge({
    super.key,
    required this.status,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final _StatusStyle style = _resolveStyle(status);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 9 : 10,
        vertical: compact ? 4 : 5,
      ),
      decoration: BoxDecoration(
        color: style.backgroundColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            style.icon,
            size: compact ? 12 : 14,
            color: style.foregroundColor,
          ),
          const SizedBox(width: 4),
          Text(
            status,
            style: TextStyle(
              color: style.foregroundColor,
              fontSize: compact ? 10 : 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  _StatusStyle _resolveStyle(String status) {
    switch (status) {
      case 'Selesai':
        return _StatusStyle(
          backgroundColor: CareColors.leafGreen.withValues(alpha: 0.2),
          foregroundColor: CareColors.forestGreen,
          icon: Icons.check_circle_outline,
        );
      case 'Tidak Yakin':
        return _StatusStyle(
          backgroundColor: CareColors.potatoGold.withValues(alpha: 0.34),
          foregroundColor: const Color(0xFF7A5200),
          icon: Icons.warning_amber_rounded,
        );
      case 'Gagal Analisis':
        return _StatusStyle(
          backgroundColor: CareColors.tomatoRed.withValues(alpha: 0.16),
          foregroundColor: CareColors.tomatoRed,
          icon: Icons.error_outline,
        );
      case 'Sedang Dianalisis':
        return _StatusStyle(
          backgroundColor: CareColors.forestGreen.withValues(alpha: 0.14),
          foregroundColor: CareColors.forestGreen,
          icon: Icons.hourglass_top_rounded,
        );
      default:
        return _StatusStyle(
          backgroundColor: Colors.black.withValues(alpha: 0.06),
          foregroundColor: Colors.black54,
          icon: Icons.schedule,
        );
    }
  }
}

class _StatusStyle {
  final Color backgroundColor;
  final Color foregroundColor;
  final IconData icon;

  const _StatusStyle({
    required this.backgroundColor,
    required this.foregroundColor,
    required this.icon,
  });
}

/// Widget gambar lokal dengan fallback ikon jika file tidak tersedia atau rusak.
class CareLocalImage extends StatelessWidget {
  final String path;
  final Uint8List? memoryBytes;
  final String? cloudPhotoPath;
  final String? cacheModule;
  final String? cacheRecordId;
  final double height;
  final double? width;
  final BoxFit fit;
  final double fallbackIconSize;

  const CareLocalImage({
    super.key,
    required this.path,
    this.memoryBytes,
    this.cloudPhotoPath,
    this.cacheModule,
    this.cacheRecordId,
    required this.height,
    this.width = double.infinity,
    this.fit = BoxFit.cover,
    this.fallbackIconSize = 32,
  });

  @override
  Widget build(BuildContext context) {
    return CloudPhotoImage(
      localPath: path,
      memoryBytes: memoryBytes,
      cloudPhotoPath: cloudPhotoPath,
      cacheModule: cacheModule,
      cacheRecordId: cacheRecordId,
      height: height,
      width: width,
      fit: fit,
      placeholder: _buildFallback(),
    );
  }

  Widget _buildFallback() {
    return Container(
      height: height,
      width: width,
      color: CareColors.botanicalCream,
      child: Icon(
        Icons.broken_image_outlined,
        color: Colors.black38,
        size: fallbackIconSize,
      ),
    );
  }
}
