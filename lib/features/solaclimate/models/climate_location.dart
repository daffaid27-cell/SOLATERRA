/// Mode pemilihan lokasi untuk modul SOLACLIMATE.
enum ClimateLocationMode {
  autoDevice('auto_device'),
  manual('manual');

  final String storageValue;

  const ClimateLocationMode(this.storageValue);

  static ClimateLocationMode fromStorage(String? raw) {
    for (final mode in ClimateLocationMode.values) {
      if (mode.storageValue == raw) {
        return mode;
      }
    }
    return ClimateLocationMode.autoDevice;
  }
}

/// Status izin dan layanan lokasi perangkat pada foreground.
enum ClimatePermissionStatus {
  unknown,
  granted,
  denied,
  deniedForever,
  serviceDisabled,
}

/// Koordinat sementara di memori saat sesi aktif.
///
/// Kelas ini sengaja tidak menyediakan `toJson()` agar koordinat GPS presisi
/// perangkat tidak tersimpan permanen ke penyimpanan lokal.
class ClimateCoordinates {
  final double latitude;
  final double longitude;

  const ClimateCoordinates({
    required this.latitude,
    required this.longitude,
  });

  bool get isZeroOrigin => latitude == 0.0 && longitude == 0.0;

  bool get isValid =>
      latitude.isFinite &&
      longitude.isFinite &&
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180;
}

/// Snapshot posisi perangkat sementara untuk validasi akurasi dan umur lokasi.
class DevicePositionSnapshot {
  final ClimateCoordinates coordinates;
  final DateTime? timestamp;
  final double? accuracyMeters;
  final bool isLastKnown;

  const DevicePositionSnapshot({
    required this.coordinates,
    this.timestamp,
    this.accuracyMeters,
    this.isLastKnown = false,
  });
}

/// Pilihan lokasi manual berbasis katalog atau pencarian kota/kabupaten.
class ManualLocationOption {
  final String id;
  final String cityOrRegency;
  final String province;
  final String country;
  final double latitude;
  final double longitude;

  const ManualLocationOption({
    required this.id,
    required this.cityOrRegency,
    required this.province,
    this.country = 'Indonesia',
    required this.latitude,
    required this.longitude,
  });

  String get displayName {
    final parts = <String>[
      if (cityOrRegency.trim().isNotEmpty) cityOrRegency.trim(),
      if (province.trim().isNotEmpty &&
          province.trim().toLowerCase() != cityOrRegency.trim().toLowerCase())
        province.trim(),
    ];
    if (parts.isEmpty) {
      return country.trim().isEmpty ? 'Lokasi Terpilih' : country.trim();
    }
    return parts.join(', ');
  }

  ClimateCoordinates get coordinates =>
      ClimateCoordinates(latitude: latitude, longitude: longitude);

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'cityOrRegency': cityOrRegency,
      'province': province,
      'country': country,
      'latitude': latitude,
      'longitude': longitude,
    };
  }

  static ManualLocationOption? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final city = (raw['cityOrRegency'] as String?)?.trim() ?? '';
    final province = (raw['province'] as String?)?.trim() ?? '';
    final lat = (raw['latitude'] as num?)?.toDouble();
    final lon = (raw['longitude'] as num?)?.toDouble();
    if (city.isEmpty || lat == null || lon == null) return null;
    if (!ClimateCoordinates(latitude: lat, longitude: lon).isValid) {
      return null;
    }

    return ManualLocationOption(
      id: (raw['id'] as String?)?.trim().isNotEmpty == true
          ? (raw['id'] as String).trim()
          : '${city.toLowerCase()}_${province.toLowerCase()}',
      cityOrRegency: city,
      province: province,
      country: (raw['country'] as String?)?.trim().isNotEmpty == true
          ? (raw['country'] as String).trim()
          : 'Indonesia',
      latitude: lat,
      longitude: lon,
    );
  }
}

/// Lokasi aktif yang dipakai untuk mengambil data cuaca pada sesi berjalan.
class ResolvedClimateLocation {
  final ClimateLocationMode mode;
  final String cityOrRegency;
  final String province;
  final bool regionResolved;
  final bool isLastKnownFallback;
  final ClimateCoordinates coordinates;
  final DateTime resolvedAt;

  const ResolvedClimateLocation({
    required this.mode,
    required this.cityOrRegency,
    required this.province,
    required this.regionResolved,
    this.isLastKnownFallback = false,
    required this.coordinates,
    required this.resolvedAt,
  });

  String get displayName {
    final city = cityOrRegency.trim();
    final prov = province.trim();
    if (city.isNotEmpty &&
        prov.isNotEmpty &&
        city.toLowerCase() != prov.toLowerCase()) {
      return '$city, $prov';
    }
    if (city.isNotEmpty) return city;
    if (prov.isNotEmpty) return prov;
    return 'Lokasi Perangkat Saat Ini';
  }
}

/// Preferensi lokasi yang disimpan di penyimpanan lokal.
///
/// Tidak pernah menyimpan koordinat GPS perangkat; hanya menyimpan mode aktif,
/// status apakah prompt izin otomatis sudah pernah ditolak, serta lokasi kota
/// manual publik yang sengaja dipilih pengguna.
class ClimateLocationPreferences {
  final ClimateLocationMode mode;
  final bool autoPromptDismissed;
  final ManualLocationOption? manualLocation;

  const ClimateLocationPreferences({
    this.mode = ClimateLocationMode.autoDevice,
    this.autoPromptDismissed = false,
    this.manualLocation,
  });

  ClimateLocationPreferences copyWith({
    ClimateLocationMode? mode,
    bool? autoPromptDismissed,
    ManualLocationOption? manualLocation,
    bool clearManualLocation = false,
  }) {
    return ClimateLocationPreferences(
      mode: mode ?? this.mode,
      autoPromptDismissed: autoPromptDismissed ?? this.autoPromptDismissed,
      manualLocation: clearManualLocation
          ? null
          : (manualLocation ?? this.manualLocation),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'mode': mode.storageValue,
      'autoPromptDismissed': autoPromptDismissed,
      'manualLocation': manualLocation?.toJson(),
    };
  }

  factory ClimateLocationPreferences.fromJson(dynamic raw) {
    if (raw is! Map) {
      return const ClimateLocationPreferences();
    }
    final manual = ManualLocationOption.fromJson(raw['manualLocation']);
    var mode = ClimateLocationMode.fromStorage(raw['mode'] as String?);
    if (mode == ClimateLocationMode.manual && manual == null) {
      mode = ClimateLocationMode.autoDevice;
    }
    return ClimateLocationPreferences(
      mode: mode,
      autoPromptDismissed: raw['autoPromptDismissed'] == true,
      manualLocation: manual,
    );
  }
}
