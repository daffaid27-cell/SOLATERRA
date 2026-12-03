import 'dart:math' as math;

import 'package:solaterra/features/solaspace/models/garden_water_models.dart';

/// Service deterministik untuk Perhitungan Air, Reservoir, Debit, Head, dan Pompa.
///
/// Aturan integritas:
/// - Tidak pernah mengarang kebutuhan air per tanaman atau debit titik distribusi.
/// - Membedakan debit per titik (L/jam per titik) vs debit total sistem (L/jam).
/// - Memperhitungkan elevasi statis + kehilangan gesekan pipa (Hazen-Williams
///   untuk PVC/PE C=140) + toleransi fitting (20%) saat data pipa lengkap.
/// - Tidak pernah menyatakan tekanan aktual tanpa pengukuran atau kurva pompa.
/// - Tidak memaksa sistem pompa pada metode budidaya manual (`rak_pot`, `wick_system`, `bedengan`).
class GardenWaterService {
  /// Koefisien Hazen-Williams untuk pipa plastik halus (PVC/PE/HDPE).
  static const double _hazenWilliamsC = 140.0;

  /// Faktor tambahan perkiraan hambatan sambungan/elbow/valve (20%).
  static const double _minorFittingFactor = 0.20;

  static const Set<String> _inherentlyPumpedSystems = {
    'nft',
    'hidroponik_vertikal',
  };

  const GardenWaterService();

  bool systemTypicallyRequiresPump(String category) {
    return _inherentlyPumpedSystems.contains(category.trim().toLowerCase());
  }

  GardenWaterCalculationResult calculate(GardenWaterCalculationInput input) {
    final errors = <String>[];
    final missing = <String>[];
    final limitations = <String>[];
    final formulas = <String>[];

    // Validasi nilai numerik positif.
    void checkPositive(double? val, String label) {
      if (val != null && (!val.isFinite || val <= 0)) {
        errors.add('$label harus berupa angka lebih dari 0.');
      }
    }

    if (input.plantCount != null && input.plantCount! <= 0) {
      errors.add('Jumlah tanaman harus minimal 1.');
    }
    checkPositive(input.waterPerPlantLitersPerDay, 'Kebutuhan air per tanaman');
    checkPositive(input.systemDailyWaterLiters, 'Kebutuhan air per sistem');
    if (!input.reservoirBufferDays.isFinite ||
        input.reservoirBufferDays < 0.5 ||
        input.reservoirBufferDays > 30) {
      errors.add('Hari cadangan reservoir harus antara 0,5 hingga 30 hari.');
    }
    if (input.distributionPoints != null && input.distributionPoints! <= 0) {
      errors.add('Jumlah titik distribusi harus minimal 1.');
    }
    checkPositive(input.flowRatePerPointLph, 'Debit per titik');
    checkPositive(input.pipeLengthM, 'Panjang pipa');
    if (input.elevationHeightM != null &&
        (!input.elevationHeightM!.isFinite || input.elevationHeightM! < 0)) {
      errors.add('Perbedaan ketinggian tidak boleh negatif.');
    }
    checkPositive(input.pipeDiameterMm, 'Diameter pipa');
    checkPositive(input.pumpSpecMaxFlowLph, 'Debit maksimum pompa');
    checkPositive(input.pumpSpecMaxHeadM, 'Head maksimum pompa');

    if (errors.isNotEmpty) {
      return GardenWaterCalculationResult(
        isPumpRequired: false,
        irrigationModeNote: 'Perbaiki kesalahan input terlebih dahulu.',
        validationErrors: errors,
      );
    }

    final inherentlyPumped =
        systemTypicallyRequiresPump(input.cultivationSystemCategory);
    final isPumpRequired = inherentlyPumped || input.usePumpedIrrigation;

    final irrigationModeNote = isPumpRequired
        ? (inherentlyPumped
            ? 'Sistem ${input.cultivationSystemCategory} memerlukan sirkulasi/pompa air.'
            : 'Pengguna memilih opsi irigasi berpompa untuk sistem ini.')
        : 'Metode ini tidak mewajibkan pompa listrik; penyiraman manual atau gravitasi sudah memadai.';

    // 1. Kebutuhan air harian (L/hari) — tidak pernah dikarang.
    double? dailyWaterLiters;
    if (input.systemDailyWaterLiters != null) {
      dailyWaterLiters = input.systemDailyWaterLiters!;
      formulas.add(
        'Kebutuhan air harian (input sistem) = ${_fmt(dailyWaterLiters)} L/hari.',
      );
    } else if (input.plantCount != null &&
        input.waterPerPlantLitersPerDay != null) {
      dailyWaterLiters =
          input.plantCount! * input.waterPerPlantLitersPerDay!;
      formulas.add(
        'Kebutuhan air harian = ${input.plantCount} tanaman × '
        '${_fmt(input.waterPerPlantLitersPerDay!)} L/tanaman/hari = '
        '${_fmt(dailyWaterLiters)} L/hari.',
      );
    } else {
      missing.add(
        'Masukkan jumlah tanaman + kebutuhan air per tanaman (L/hari), ATAU kebutuhan air total sistem (L/hari).',
      );
    }

    // 2. Kapasitas reservoir (L) — hanya jika kebutuhan air harian diketahui.
    double? recommendedReservoirLiters;
    if (dailyWaterLiters != null) {
      // Tambah margin cadangan 20% agar pompa tidak kering / suhu larutan lebih stabil.
      final rawReservoir = dailyWaterLiters * input.reservoirBufferDays * 1.2;
      recommendedReservoirLiters = math.max(10.0, rawReservoir);
      formulas.add(
        'Kapasitas reservoir (cadangan ${_fmt(input.reservoirBufferDays)} hari + margin 20%) = '
        '${_fmt(dailyWaterLiters)} × ${_fmt(input.reservoirBufferDays)} × 1,2 = '
        '${_fmt(rawReservoir)} L (disarankan min. ${_fmt(recommendedReservoirLiters)} L).',
      );
    }

    // 3. Debit per titik vs debit total sistem (L/jam).
    final flowPerPointLph = input.flowRatePerPointLph;
    double? totalSystemFlowLph;
    if (input.distributionPoints != null && flowPerPointLph != null) {
      totalSystemFlowLph = input.distributionPoints! * flowPerPointLph;
      formulas.add(
        'Debit per titik = ${_fmt(flowPerPointLph)} L/jam; '
        'Debit total sistem = ${input.distributionPoints} titik × '
        '${_fmt(flowPerPointLph)} L/jam = ${_fmt(totalSystemFlowLph)} L/jam.',
      );
    } else if (isPumpRequired) {
      missing.add(
        'Untuk menghitung debit total sistem, lengkapi jumlah titik distribusi dan debit tiap titik (L/jam).',
      );
    }

    // 4. Perkiraan head pompa (hanya relevan jika sistem memakai pompa).
    double? staticHeadM;
    double? frictionAndFittingLossM;
    double? totalDynamicHeadM;
    double? pumpFlowMinLph;
    double? pumpFlowMaxLph;
    double? pumpHeadMinM;
    double? pumpHeadMaxM;
    String? existingPumpCheckNote;

    if (isPumpRequired) {
      staticHeadM = input.elevationHeightM;
      if (staticHeadM == null) {
        missing.add(
          'Masukkan perbedaan ketinggian (m) dari permukaan air reservoir ke titik keluaran tertinggi.',
        );
      }

      if (input.pipeLengthM != null &&
          input.pipeDiameterMm != null &&
          totalSystemFlowLph != null) {
        // Hazen-Williams: hf = 10.67 * L * Q^1.852 / (C^1.852 * D^4.87)
        // dengan Q dalam m³/s, L dalam m, D dalam m.
        final qM3s = totalSystemFlowLph / 3_600_000.0;
        final dMeters = input.pipeDiameterMm! / 1000.0;
        final straightPipeLossM = 10.67 *
            input.pipeLengthM! *
            math.pow(qM3s, 1.852) /
            (math.pow(_hazenWilliamsC, 1.852) * math.pow(dMeters, 4.87));
        frictionAndFittingLossM =
            straightPipeLossM * (1.0 + _minorFittingFactor);

        formulas.add(
          'Kehilangan gesekan pipa (Hazen-Williams C=140, L=${_fmt(input.pipeLengthM!)} m, '
          'D=${_fmt(input.pipeDiameterMm!)} mm) + 20% toleransi sambungan = '
          '${_fmt(frictionAndFittingLossM, dec: 3)} m.',
        );
      } else {
        missing.add(
          'Untuk menghitung kehilangan gesekan pipa, lengkapi panjang pipa (m), diameter dalam pipa (mm), serta debit total.',
        );
      }

      if (staticHeadM != null) {
        final loss = frictionAndFittingLossM ?? 0.0;
        totalDynamicHeadM = staticHeadM + loss;
        formulas.add(
          'Perkiraan Total Dynamic Head (TDH) = ${_fmt(staticHeadM, dec: 2)} m (statis) + '
          '${_fmt(loss, dec: 3)} m (hambatan pipa) = ${_fmt(totalDynamicHeadM, dec: 2)} m.',
        );
      }

      if (totalSystemFlowLph != null && totalDynamicHeadM != null) {
        // Karena kurva pompa aktual turun terhadap head (H_max terjadi saat Q=0),
        // berikan rentang rating katalog konservatif agar pompa mampu bekerja pada titik operasi.
        pumpFlowMinLph = totalSystemFlowLph * 1.25;
        pumpFlowMaxLph = totalSystemFlowLph * 1.80;
        pumpHeadMinM = math.max(0.8, totalDynamicHeadM * 1.30);
        pumpHeadMaxM = math.max(1.2, totalDynamicHeadM * 1.75);

        formulas.add(
          'Rentang spesifikasi pompa anjuran (memperhitungkan penurunan kurva head-debit): '
          'debit rating ${_fmt(pumpFlowMinLph)}–${_fmt(pumpFlowMaxLph)} L/jam, '
          'head maksimum ${_fmt(pumpHeadMinM, dec: 2)}–${_fmt(pumpHeadMaxM, dec: 2)} m.',
        );

        if (input.pumpSpecMaxFlowLph != null &&
            input.pumpSpecMaxHeadM != null) {
          final headOk = input.pumpSpecMaxHeadM! >= pumpHeadMinM;
          final flowOk = input.pumpSpecMaxFlowLph! >= pumpFlowMinLph;
          if (headOk && flowOk) {
            existingPumpCheckNote =
                'Rating pompa yang dimasukkan (${_fmt(input.pumpSpecMaxFlowLph!)} L/jam, '
                'head maks. ${_fmt(input.pumpSpecMaxHeadM!, dec: 1)} m) berada di atas batas bawah '
                'perkiraan awal. Tetap periksa kurva Q-H pabrikan pada titik head ${_fmt(totalDynamicHeadM, dec: 2)} m.';
          } else {
            existingPumpCheckNote =
                'Peringatan: rating pompa yang dimasukkan (${_fmt(input.pumpSpecMaxFlowLph!)} L/jam, '
                'head maks. ${_fmt(input.pumpSpecMaxHeadM!, dec: 1)} m) berpotensi kurang terhadap '
                'perkiraan kebutuhan operasi. Periksa kurva Q-H pabrikan sebelum membeli.';
          }
        }
      }
    }

    limitations.add(
      'Perhitungan ini tidak dapat menyatakan tekanan aktual di tiap titik distribusi tanpa pengukuran lapangan atau kurva performa pompa (kurva Q-H) dari pabrikan.',
    );
    limitations.add(
      'Kehilangan tekanan aktual dipengaruhi jumlah siku (elbow), katup (valve), penyumbatan emitter, dan kekasaran dinding pipa.',
    );
    if (dailyWaterLiters != null) {
      limitations.add(
        'Kapasitas reservoir menggunakan asumsi cadangan ${_fmt(input.reservoirBufferDays)} hari ditambah margin 20% dan perlu disesuaikan dengan cuaca lokal.',
      );
    }

    return GardenWaterCalculationResult(
      isPumpRequired: isPumpRequired,
      irrigationModeNote: irrigationModeNote,
      dailyWaterLiters: dailyWaterLiters,
      recommendedReservoirLiters: recommendedReservoirLiters,
      flowPerPointLph: flowPerPointLph,
      totalSystemFlowLph: totalSystemFlowLph,
      staticHeadM: staticHeadM,
      estimatedFrictionAndFittingLossM: frictionAndFittingLossM,
      estimatedTotalDynamicHeadM: totalDynamicHeadM,
      recommendedPumpFlowMinLph: pumpFlowMinLph,
      recommendedPumpFlowMaxLph: pumpFlowMaxLph,
      recommendedPumpHeadMinM: pumpHeadMinM,
      recommendedPumpHeadMaxM: pumpHeadMaxM,
      existingPumpCheckNote: existingPumpCheckNote,
      missingInputs: missing,
      limitations: limitations,
      formulas: formulas,
    );
  }

  static String _fmt(double v, {int dec = 1}) {
    if (v == v.roundToDouble()) return v.toInt().toString();
    return v.toStringAsFixed(dec);
  }
}
