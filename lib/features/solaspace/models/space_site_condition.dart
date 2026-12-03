/// Jenis lokasi fisik untuk perencanaan manual SOLASPACE.
enum SpaceLocationType {
  indoor,
  balkon,
  halaman,
  rooftop,
  lahanTerbuka;

  String get displayName {
    switch (this) {
      case SpaceLocationType.indoor:
        return 'Indoor';
      case SpaceLocationType.balkon:
        return 'Balkon';
      case SpaceLocationType.halaman:
        return 'Halaman';
      case SpaceLocationType.rooftop:
        return 'Rooftop';
      case SpaceLocationType.lahanTerbuka:
        return 'Lahan Terbuka';
    }
  }

  static SpaceLocationType? fromKeyOrNull(Object? raw) {
    if (raw == null) return null;
    final key = raw.toString().trim();
    for (final value in SpaceLocationType.values) {
      if (value.name == key) return value;
    }
    return null;
  }
}

/// Kondisi pencahayaan lokasi untuk perencanaan manual SOLASPACE.
enum SpaceLightCondition {
  minim,
  parsial,
  penuh,
  belumDiketahui;

  String get displayName {
    switch (this) {
      case SpaceLightCondition.minim:
        return 'Minim Cahaya / Indoor';
      case SpaceLightCondition.parsial:
        return 'Cahaya Parsial (2–5 jam)';
      case SpaceLightCondition.penuh:
        return 'Matahari Penuh (>5 jam)';
      case SpaceLightCondition.belumDiketahui:
        return 'Belum Diketahui';
    }
  }

  static SpaceLightCondition? fromKeyOrNull(Object? raw) {
    if (raw == null) return null;
    final key = raw.toString().trim();
    for (final value in SpaceLightCondition.values) {
      if (value.name == key) return value;
    }
    return null;
  }
}

/// Ketersediaan listrik di lokasi untuk perencanaan manual SOLASPACE.
enum SpacePowerAvailability {
  tersediaDekat,
  kabelTambahan,
  tidakTersedia,
  belumDiketahui;

  String get displayName {
    switch (this) {
      case SpacePowerAvailability.tersediaDekat:
        return 'Stopkontak Dekat';
      case SpacePowerAvailability.kabelTambahan:
        return 'Perlu Kabel Tambahan';
      case SpacePowerAvailability.tidakTersedia:
        return 'Tidak Ada Listrik';
      case SpacePowerAvailability.belumDiketahui:
        return 'Belum Diketahui';
    }
  }

  static SpacePowerAvailability? fromKeyOrNull(Object? raw) {
    if (raw == null) return null;
    final key = raw.toString().trim();
    for (final value in SpacePowerAvailability.values) {
      if (value.name == key) return value;
    }
    return null;
  }
}

/// Ketersediaan sumber air di lokasi untuk perencanaan manual SOLASPACE.
enum SpaceWaterAvailability {
  dekatKeran,
  manual,
  terbatas,
  belumDiketahui;

  String get displayName {
    switch (this) {
      case SpaceWaterAvailability.dekatKeran:
        return 'Dekat Keran Air';
      case SpaceWaterAvailability.manual:
        return 'Siram Manual / Bawa Air';
      case SpaceWaterAvailability.terbatas:
        return 'Sumber Air Terbatas';
      case SpaceWaterAvailability.belumDiketahui:
        return 'Belum Diketahui';
    }
  }

  static SpaceWaterAvailability? fromKeyOrNull(Object? raw) {
    if (raw == null) return null;
    final key = raw.toString().trim();
    for (final value in SpaceWaterAvailability.values) {
      if (value.name == key) return value;
    }
    return null;
  }
}

/// Catatan kondisi lokasi dan utilitas teknis pada mode Perencanaan Manual
/// SOLASPACE. Seluruh field bersifat opsional dan tersimpan terpisah dari
/// mode AI Smart Garden Planner tanpa memengaruhi kalkulasi geometris/ekonomi.
class SpaceSiteCondition {
  final SpaceLocationType? locationType;
  final SpaceLightCondition? lightCondition;
  final SpacePowerAvailability? powerAvailability;
  final SpaceWaterAvailability? waterAvailability;

  const SpaceSiteCondition({
    this.locationType,
    this.lightCondition,
    this.powerAvailability,
    this.waterAvailability,
  });

  bool get isEmpty =>
      locationType == null &&
      lightCondition == null &&
      powerAvailability == null &&
      waterAvailability == null;

  bool get isNotEmpty => !isEmpty;

  Map<String, dynamic> toJson() {
    return {
      if (locationType != null) 'locationType': locationType!.name,
      if (lightCondition != null) 'lightCondition': lightCondition!.name,
      if (powerAvailability != null)
        'powerAvailability': powerAvailability!.name,
      if (waterAvailability != null)
        'waterAvailability': waterAvailability!.name,
    };
  }

  factory SpaceSiteCondition.fromJson(Map<String, dynamic> json) {
    return SpaceSiteCondition(
      locationType: SpaceLocationType.fromKeyOrNull(json['locationType']),
      lightCondition: SpaceLightCondition.fromKeyOrNull(json['lightCondition']),
      powerAvailability:
          SpacePowerAvailability.fromKeyOrNull(json['powerAvailability']),
      waterAvailability:
          SpaceWaterAvailability.fromKeyOrNull(json['waterAvailability']),
    );
  }

  static SpaceSiteCondition? fromJsonOrNull(Object? raw) {
    if (raw is! Map) return null;
    final parsed = SpaceSiteCondition.fromJson(Map<String, dynamic>.from(raw));
    return parsed.isEmpty ? null : parsed;
  }
}
