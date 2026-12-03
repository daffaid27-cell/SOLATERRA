// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/solaclimate/models/climate_location.dart';
import 'package:solaterra/features/solaclimate/widgets/climate_ui_tokens.dart';

/// Kartu manajemen lokasi (otomatis GPS & manual), status izin, dan kontrol mode.
class ClimateLocationCard extends StatelessWidget {
  final ClimateLocationMode activeMode;
  final ClimatePermissionStatus permissionStatus;
  final ResolvedClimateLocation? activeLocation;
  final bool isLoadingLocation;
  final bool shouldShowPermissionRationale;
  final String? locationError;
  final VoidCallback onAllowPermission;
  final VoidCallback onDismissRationale;
  final VoidCallback onOpenManualPicker;
  final VoidCallback onSwitchToDeviceLocation;
  final VoidCallback onOpenLocationSettings;
  final VoidCallback onOpenAppSettings;

  const ClimateLocationCard({
    super.key,
    required this.activeMode,
    required this.permissionStatus,
    required this.activeLocation,
    required this.isLoadingLocation,
    required this.shouldShowPermissionRationale,
    required this.locationError,
    required this.onAllowPermission,
    required this.onDismissRationale,
    required this.onOpenManualPicker,
    required this.onSwitchToDeviceLocation,
    required this.onOpenLocationSettings,
    required this.onOpenAppSettings,
  });

  @override
  Widget build(BuildContext context) {
    final isManual = activeMode == ClimateLocationMode.manual;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: ClimateUiTokens.forestGreen.withValues(alpha: 0.12),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _StatusChip(
                icon: isManual
                    ? Icons.edit_location_alt_outlined
                    : Icons.my_location_rounded,
                label: isManual
                    ? 'Mode: Lokasi Manual'
                    : 'Mode: Lokasi Perangkat (GPS)',
                backgroundColor: ClimateUiTokens.forestGreen.withValues(
                  alpha: 0.1,
                ),
                foregroundColor: ClimateUiTokens.forestGreen,
              ),
              _buildPermissionChip(),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: ClimateUiTokens.botanicalCream,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  isManual ? Icons.location_city : Icons.gps_fixed,
                  color: ClimateUiTokens.forestGreen,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isLoadingLocation
                          ? 'Mendeteksi lokasi perangkat...'
                          : (activeLocation?.displayName ??
                                'Lokasi belum dipilih'),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: ClimateUiTokens.forestGreen,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _subtitleText(isManual),
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (shouldShowPermissionRationale) ...[
            const SizedBox(height: 12),
            _PermissionRationaleBox(
              onAllow: onAllowPermission,
              onChooseManual: () {
                onDismissRationale();
                onOpenManualPicker();
              },
            ),
          ],
          if (locationError != null && locationError!.isNotEmpty) ...[
            const SizedBox(height: 12),
            _LocationErrorBanner(
              message: locationError!,
              permissionStatus: permissionStatus,
              onOpenLocationSettings: onOpenLocationSettings,
              onOpenAppSettings: onOpenAppSettings,
              onRetryPermission: onAllowPermission,
              onOpenManualPicker: onOpenManualPicker,
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: onOpenManualPicker,
                icon: const Icon(Icons.search, size: 18),
                label: Text(
                  isManual ? 'Ubah Kota Manual' : 'Pilih Lokasi Manual',
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: ClimateUiTokens.forestGreen,
                  side: const BorderSide(color: ClimateUiTokens.forestGreen),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              if (isManual ||
                  (permissionStatus != ClimatePermissionStatus.granted &&
                      !shouldShowPermissionRationale))
                FilledButton.icon(
                  key: const Key('solaclimate_use_device_location_btn'),
                  onPressed: isLoadingLocation
                      ? null
                      : (isManual
                            ? onSwitchToDeviceLocation
                            : onAllowPermission),
                  icon: const Icon(Icons.my_location, size: 18),
                  label: const Text('Gunakan Lokasi Perangkat'),
                  style: FilledButton.styleFrom(
                    backgroundColor: ClimateUiTokens.forestGreen,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _subtitleText(bool isManual) {
    if (isLoadingLocation) {
      return 'Mengambil koordinat GPS foreground dan nama wilayah...';
    }
    if (isManual) {
      return 'Lokasi manual tersimpan dan tidak ditimpa GPS otomatis.';
    }
    if (activeLocation != null) {
      if (!activeLocation!.regionResolved) {
        return 'Nama kota/provinsi belum terdeteksi; cuaca tetap memakai koordinat GPS aktif.';
      }
      if (activeLocation!.isLastKnownFallback) {
        return 'Menggunakan lokasi terakhir perangkat yang masih valid (koordinat presisi tidak disimpan permanen).';
      }
      return 'Diambil dari GPS perangkat (koordinat presisi tidak disimpan permanen).';
    }
    return 'Izinkan lokasi perangkat atau cari kota secara manual.';
  }

  Widget _buildPermissionChip() {
    switch (permissionStatus) {
      case ClimatePermissionStatus.granted:
        return _StatusChip(
          icon: Icons.verified_user_outlined,
          label: 'Izin Lokasi: Aktif',
          backgroundColor: ClimateUiTokens.leafGreen.withValues(alpha: 0.16),
          foregroundColor: ClimateUiTokens.forestGreen,
        );
      case ClimatePermissionStatus.serviceDisabled:
        return _StatusChip(
          icon: Icons.location_off_outlined,
          label: 'GPS Nonaktif',
          backgroundColor: ClimateUiTokens.tomatoRed.withValues(alpha: 0.12),
          foregroundColor: ClimateUiTokens.tomatoRed,
        );
      case ClimatePermissionStatus.deniedForever:
        return _StatusChip(
          icon: Icons.block_outlined,
          label: 'Izin Ditolak Permanen',
          backgroundColor: ClimateUiTokens.tomatoRed.withValues(alpha: 0.12),
          foregroundColor: ClimateUiTokens.tomatoRed,
        );
      case ClimatePermissionStatus.denied:
        return _StatusChip(
          icon: Icons.privacy_tip_outlined,
          label: 'Izin Belum Diberikan',
          backgroundColor: ClimateUiTokens.potatoGold.withValues(alpha: 0.28),
          foregroundColor: const Color(0xFF6B5210),
        );
      case ClimatePermissionStatus.unknown:
        return _StatusChip(
          icon: Icons.help_outline,
          label: 'Memeriksa Izin',
          backgroundColor: Colors.black.withValues(alpha: 0.06),
          foregroundColor: Colors.black54,
        );
    }
  }
}

class _StatusChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;

  const _StatusChip({
    required this.icon,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: foregroundColor),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: foregroundColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PermissionRationaleBox extends StatelessWidget {
  final VoidCallback onAllow;
  final VoidCallback onChooseManual;

  const _PermissionRationaleBox({
    required this.onAllow,
    required this.onChooseManual,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ClimateUiTokens.botanicalCream,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: ClimateUiTokens.leafGreen.withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.shield_outlined,
                size: 18,
                color: ClimateUiTokens.forestGreen,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Izin Lokasi untuk Cuaca Lokal',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: ClimateUiTokens.forestGreen,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'SOLATERRA membutuhkan izin lokasi saat aplikasi dibuka agar dapat mengambil cuaca dan prakiraan tepat di lahan Anda. Koordinat presisi hanya dipakai sementara di sesi ini dan tidak disimpan permanen.',
            style: TextStyle(fontSize: 12, color: Colors.black87, height: 1.4),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onChooseManual,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: ClimateUiTokens.forestGreen,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text('Pilih Manual'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: onAllow,
                  style: FilledButton.styleFrom(
                    backgroundColor: ClimateUiTokens.forestGreen,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text('Izinkan Lokasi'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LocationErrorBanner extends StatelessWidget {
  final String message;
  final ClimatePermissionStatus permissionStatus;
  final VoidCallback onOpenLocationSettings;
  final VoidCallback onOpenAppSettings;
  final VoidCallback onRetryPermission;
  final VoidCallback onOpenManualPicker;

  const _LocationErrorBanner({
    required this.message,
    required this.permissionStatus,
    required this.onOpenLocationSettings,
    required this.onOpenAppSettings,
    required this.onRetryPermission,
    required this.onOpenManualPicker,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ClimateUiTokens.tomatoRed.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: ClimateUiTokens.tomatoRed.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                size: 18,
                color: ClimateUiTokens.tomatoRed,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.black87,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (permissionStatus == ClimatePermissionStatus.serviceDisabled)
                TextButton.icon(
                  onPressed: onOpenLocationSettings,
                  icon: const Icon(Icons.settings_outlined, size: 16),
                  label: const Text('Aktifkan GPS'),
                )
              else if (permissionStatus ==
                  ClimatePermissionStatus.deniedForever)
                TextButton.icon(
                  onPressed: onOpenAppSettings,
                  icon: const Icon(Icons.settings_applications, size: 16),
                  label: const Text('Buka Pengaturan Aplikasi'),
                )
              else
                TextButton.icon(
                  onPressed: onRetryPermission,
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text('Coba Deteksi GPS'),
                ),
              TextButton.icon(
                onPressed: onOpenManualPicker,
                icon: const Icon(Icons.edit_location_alt_outlined, size: 16),
                label: const Text('Pilih Kota Manual'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
