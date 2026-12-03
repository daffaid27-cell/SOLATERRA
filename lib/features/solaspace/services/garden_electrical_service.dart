import 'package:solaterra/features/solaspace/models/garden_analysis_result.dart';
import 'package:solaterra/features/solaspace/models/garden_electrical_models.dart';

/// Service deterministik untuk Analisis Kebutuhan Listrik kebun.
///
/// Seluruh perhitungan total daya (Watt), energi harian (Wh/kWh), energi bulanan
/// (kWh), dan biaya listrik dilakukan secara deterministik di Dart tanpa AI.
class GardenElectricalService {
  static const List<String> mandatorySafetyWarnings = [
    'Jangan melakukan penyambungan kabel atau rangkaian listrik DIY secara sembarangan; layanan ini tidak menyediakan instruksi wiring listrik.',
    'Jangan menentukan ukuran kabel, MCB, atau kapasitas proteksi final tanpa data beban lapangan dan standar instalasi listrik yang berlaku (PUIL).',
    'Gunakan proteksi RCD/ELCB yang sesuai dan pisahkan instalasi listrik dari jalur air, reservoir, serta area cipratan penyiraman.',
    'Kondisi keamanan stopkontak dan instalasi eksisting tidak dapat dipastikan hanya dari foto; lakukan pemeriksaan oleh tenaga listrik kompeten sebelum instalasi aktual.',
  ];

  const GardenElectricalService();

  /// Menghitung kebutuhan daya, energi harian/bulanan, dan estimasi biaya listrik
  /// (hanya jika tarif Rp/kWh dimasukkan pengguna).
  GardenElectricalCalculationResult calculate(
    GardenElectricalCalculationInput input,
  ) {
    final errors = <String>[];
    final missing = <String>[];
    final formulas = <String>[];

    if (input.daysPerMonth < 1 || input.daysPerMonth > 31) {
      errors.add('Jumlah hari per bulan harus antara 1 hingga 31.');
    }

    if (input.electricityTariffPerKwhIdr != null) {
      final tariff = input.electricityTariffPerKwhIdr!;
      if (!tariff.isFinite || tariff < 0) {
        errors.add('Tarif listrik (Rp/kWh) harus berupa angka >= 0.');
      }
    }

    final breakdowns = <GardenElectricalDeviceBreakdown>[];
    var totalWatt = 0.0;
    var dailyWh = 0.0;

    for (final device in input.devices) {
      if (!device.wattage.isFinite || device.wattage < 0) {
        errors.add('Daya perangkat "${device.name}" tidak valid.');
        continue;
      }
      if (device.quantity <= 0) {
        errors.add('Jumlah perangkat "${device.name}" harus minimal 1 unit.');
        continue;
      }
      if (!device.hoursPerDay.isFinite ||
          device.hoursPerDay < 0 ||
          device.hoursPerDay > 24) {
        errors.add(
          'Durasi operasi "${device.name}" harus antara 0 hingga 24 jam/hari.',
        );
        continue;
      }

      final deviceWatt = device.wattage * device.quantity;
      final deviceDailyWh = deviceWatt * device.hoursPerDay;
      final deviceDailyKwh = deviceDailyWh / 1000.0;
      final deviceMonthlyKwh = deviceDailyKwh * input.daysPerMonth;

      totalWatt += deviceWatt;
      dailyWh += deviceDailyWh;

      breakdowns.add(
        GardenElectricalDeviceBreakdown(
          device: device,
          totalWatt: deviceWatt,
          dailyEnergyWh: deviceDailyWh,
          dailyEnergyKwh: deviceDailyKwh,
          monthlyEnergyKwh: deviceMonthlyKwh,
        ),
      );

      formulas.add(
        '${device.name}: ${device.quantity} × ${_fmt(device.wattage)} W = '
        '${_fmt(deviceWatt)} W; ${_fmt(deviceWatt)} W × ${_fmt(device.hoursPerDay)} jam/hari = '
        '${_fmt(deviceDailyWh)} Wh/hari (${_fmt(deviceMonthlyKwh, dec: 2)} kWh/bulan)',
      );
    }

    if (errors.isNotEmpty) {
      return GardenElectricalCalculationResult(
        validationErrors: errors,
        safetyWarnings: mandatorySafetyWarnings,
      );
    }

    final dailyKwh = dailyWh / 1000.0;
    final monthlyKwh = dailyKwh * input.daysPerMonth;
    final double? monthlyCostIdr = input.electricityTariffPerKwhIdr != null
        ? monthlyKwh * input.electricityTariffPerKwhIdr!
        : null;

    if (breakdowns.isEmpty) {
      missing.add(
        'Belum ada perangkat listrik yang ditambahkan. Tambahkan grow light, pompa, timer, atau perangkat lain beserta daya (Watt) dan jam operasi sesuai spesifikasi label produk.',
      );
    } else if (input.electricityTariffPerKwhIdr == null) {
      missing.add(
        'Tarif listrik (Rp/kWh) belum diisi; estimasi biaya listrik bulanan belum dihitung.',
      );
    }

    if (breakdowns.isNotEmpty) {
      formulas.add(
        'Total daya terpasang = ${_fmt(totalWatt)} W; '
        'Energi harian = ${_fmt(dailyWh)} Wh (${_fmt(dailyKwh, dec: 3)} kWh); '
        'Energi ${input.daysPerMonth} hari = ${_fmt(monthlyKwh, dec: 2)} kWh.',
      );
      if (monthlyCostIdr != null) {
        formulas.add(
          'Estimasi biaya listrik = ${_fmt(monthlyKwh, dec: 2)} kWh × '
          'Rp ${_fmt(input.electricityTariffPerKwhIdr!)}/kWh = Rp ${_fmt(monthlyCostIdr)}/bulan.',
        );
      }
    }

    return GardenElectricalCalculationResult(
      totalInstalledWatt: totalWatt,
      dailyEnergyWh: dailyWh,
      dailyEnergyKwh: dailyKwh,
      monthlyEnergyKwh: monthlyKwh,
      monthlyCostIdr: monthlyCostIdr,
      tariffPerKwhIdr: input.electricityTariffPerKwhIdr,
      daysPerMonth: input.daysPerMonth,
      deviceBreakdowns: breakdowns,
      missingDataPrompts: missing,
      safetyWarnings: mandatorySafetyWarnings,
      formulas: formulas,
    );
  }

  /// Mengidentifikasi kategori perangkat yang relevan dari hasil AI agar
  /// pengguna tahu perangkat apa yang perlu dikonfirmasi spesifikasinya.
  List<GardenElectricalDeviceCategory> identifyNeededDeviceCategories(
    GardenAnalysisResult? aiResult,
  ) {
    final needed = <GardenElectricalDeviceCategory>[];
    if (aiResult == null) return needed;

    if (aiResult.growLightNeeds.isRequired) {
      needed.add(GardenElectricalDeviceCategory.growLight);
      needed.add(GardenElectricalDeviceCategory.timer);
    }
    if (aiResult.waterAndPumpNeeds.isPumpRequired) {
      needed.add(GardenElectricalDeviceCategory.waterPump);
      if (!needed.contains(GardenElectricalDeviceCategory.timer)) {
        needed.add(GardenElectricalDeviceCategory.timer);
      }
    }
    return needed;
  }

  static String _fmt(double v, {int dec = 1}) {
    if (v == v.roundToDouble()) return v.toInt().toString();
    return v.toStringAsFixed(dec);
  }
}
