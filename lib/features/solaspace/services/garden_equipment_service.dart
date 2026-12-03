import 'package:solaterra/features/solaspace/models/garden_analysis_result.dart';
import 'package:solaterra/features/solaspace/models/garden_electrical_models.dart';
import 'package:solaterra/features/solaspace/models/garden_equipment_models.dart';
import 'package:solaterra/features/solaspace/models/garden_planner_request.dart';
import 'package:solaterra/features/solaspace/models/garden_water_models.dart';
import 'package:solaterra/features/solaspace/models/space_economics_models.dart';

/// Service deterministik penyusun daftar kebutuhan peralatan (8 kelompok)
/// dan ringkasan estimasi biaya keseluruhan.
///
/// Aturan integritas:
/// - TIDAK pernah mengarang nama merek produk, kisaran harga pasar, atau link toko.
/// - Semua item default memiliki `priceEntry = null` (hanya spesifikasi minimum
///   yang harus dicari pengguna) hingga pengguna atau sumber nyata terverifikasi
///   memasukkan harga beserta sumber dan tanggalnya.
class GardenEquipmentService {
  const GardenEquipmentService();

  List<GardenEquipmentItem> buildRecommendations({
    required GardenPlannerInput input,
    required GardenAnalysisResult aiResult,
    GardenElectricalCalculationResult? electricalResult,
    GardenWaterCalculationResult? waterResult,
    Map<String, GardenEquipmentPriceEntry> priceOverrides = const {},
  }) {
    final items = <GardenEquipmentItem>[];
    final sysCat = aiResult.recommendedSystem.category.toLowerCase();
    final isHydroponic =
        sysCat == 'nft' || sysCat == 'hidroponik_vertikal' || sysCat == 'wick_system';
    final needsPump =
        waterResult?.isPumpRequired ?? aiResult.waterAndPumpNeeds.isPumpRequired;
    final needsGrowLight = aiResult.growLightNeeds.isRequired ||
        (electricalResult?.deviceBreakdowns.any(
              (b) => b.device.category == GardenElectricalDeviceCategory.growLight,
            ) ??
            false);
    final needsElectricity = aiResult.electricalNeeds.isElectricityRequired ||
        needsGrowLight ||
        needsPump ||
        (electricalResult?.hasDevices ?? false);

    GardenEquipmentItem makeItem({
      required String id,
      required GardenEquipmentGroup group,
      required String name,
      required String minimumSpec,
      required String quantityLabel,
      int? quantityCount,
      required String purpose,
      required String ecoAlt,
    }) {
      return GardenEquipmentItem(
        id: id,
        group: group,
        categoryOrItemName: name,
        minimumSpec: minimumSpec,
        quantityLabel: quantityLabel,
        quantityCount: quantityCount,
        purpose: purpose,
        priceEntry: priceOverrides[id],
        economicalAlternative: ecoAlt,
      );
    }

    // 1. Rak & Struktur
    final rackSpec = aiResult.rackAndContainerNeeds.items.isNotEmpty
        ? aiResult.rackAndContainerNeeds.items.first
        : (sysCat == 'bedengan'
            ? 'Pembatas bedengan / ajir penyangga tanaman tahan cuaca'
            : 'Rak bertingkat tahan karat (galvanis / baja ringan / besi siku) sesuai hasil ukur ulang');
    items.add(
      makeItem(
        id: 'eq_rack_structure',
        group: GardenEquipmentGroup.rackAndStructure,
        name: sysCat == 'bedengan'
            ? 'Pembatas Bedengan & Penyangga Tanaman'
            : 'Rak / Struktur Penyangga Kebun',
        minimumSpec: rackSpec,
        quantityLabel: '1 set (sesuaikan setelah ukur ulang dengan meteran)',
        quantityCount: 1,
        purpose: 'Menopang wadah atau jalur tanam dengan beban merata dan ruang gerak aman.',
        ecoAlt: 'Rak baja ringan rakitan sendiri atau tata pot bertangga menggunakan bata/kayu terlapisi anti-lembap.',
      ),
    );

    // 2. Pot / Wadah / Pipa Tanam
    items.add(
      makeItem(
        id: 'eq_containers',
        group: GardenEquipmentGroup.containersAndPipes,
        name: isHydroponic
            ? 'Gully / Pipa Tanam & Netpot'
            : 'Pot / Planter Bag / Polibag + Tatakan Drainase',
        minimumSpec: isHydroponic
            ? 'Pipa PVC/gully food-grade atau Dutch bucket / ember substrat bertutup + netpot 5–7 cm sesuai perakaran Solanaceae'
            : 'Planter bag / pot 10–25 L sesuai komoditas Solanaceae (10–15 L untuk Cabai Rawit/Cabai Merah Besar/Tomat Determinate; 15–25 L untuk Terong Ungu/Tomat Indeterminate/Paprika/Kentang Konsumsi) + tatakan drainase',
        quantityLabel: 'Sesuai jumlah tanaman yang direncanakan',
        purpose: 'Menampung akar, media tanam, atau larutan nutrisi sekaligus menjaga drainase.',
        ecoAlt: 'Polibag UV standar atau ember/jerigen bekas layak pakai yang dilubangi drainasenya.',
      ),
    );

    // 3. Grow Light (muncul jika dibutuhkan atau dipakai di perhitungan listrik)
    if (needsGrowLight) {
      final glSpec = aiResult.growLightNeeds.specifications.isNotEmpty
          ? aiResult.growLightNeeds.specifications.join('; ')
          : 'Lampu LED grow light full-spectrum tahan percikan (min. IP65 bila area lembap)';
      items.add(
        makeItem(
          id: 'eq_grow_light',
          group: GardenEquipmentGroup.growLight,
          name: 'Lampu Tanam (LED Grow Light)',
          minimumSpec: glSpec,
          quantityLabel: 'Sesuaikan jumlah tingkat rak & konfirmasi spesifikasi Watt',
          purpose: 'Menambah cahaya fotosintesis saat sinar matahari alami tidak mencukupi.',
          ecoAlt: 'Lampu LED bar full-spectrum / putih netral-dingin efisiensi tinggi dengan reflektor sederhana (konfirmasi jarak aman).',
        ),
      );
    }

    // 4. Pompa & Reservoir
    if (needsPump) {
      final pumpSpecText = waterResult != null && waterResult.hasPumpRange
          ? 'Rentang rating perkiraan: debit ${waterResult.recommendedPumpFlowMinLph!.toStringAsFixed(0)}–${waterResult.recommendedPumpFlowMaxLph!.toStringAsFixed(0)} L/jam, head maks. ${waterResult.recommendedPumpHeadMinM!.toStringAsFixed(1)}–${waterResult.recommendedPumpHeadMaxM!.toStringAsFixed(1)} m (cek kurva Q-H pabrikan)'
          : 'Pompa air submersible/inline sesuai head & debit aktual (konfirmasi data pipa di tab Air & Pompa)';
      final reservoirSpec = waterResult?.recommendedReservoirLiters != null
          ? 'Wadah reservoir bertutup kedap cahaya min. ${waterResult!.recommendedReservoirLiters!.toStringAsFixed(0)} L'
          : 'Bak/ember reservoir bertutup kedap cahaya untuk mencegah lumut';
      items.add(
        makeItem(
          id: 'eq_pump',
          group: GardenEquipmentGroup.pumpAndReservoir,
          name: 'Pompa Air Sirkulasi / Irigasi',
          minimumSpec: pumpSpecText,
          quantityLabel: '1 unit',
          quantityCount: 1,
          purpose: 'Mengalirkan air atau larutan nutrisi dari reservoir ke titik tanam.',
          ecoAlt: 'Pompa submersible skala akuarium/hidroponik standar yang memenuhi kurva head-debit.',
        ),
      );
      items.add(
        makeItem(
          id: 'eq_reservoir',
          group: GardenEquipmentGroup.pumpAndReservoir,
          name: 'Tangki / Bak Reservoir Air',
          minimumSpec: reservoirSpec,
          quantityLabel: '1 unit',
          quantityCount: 1,
          purpose: 'Menampung cadangan air/nutrisi agar sistem stabil dan pompa tidak kering.',
          ecoAlt: 'Container box plastik tebal bertutup atau ember 20–50 L berwarna gelap.',
        ),
      );
    } else {
      items.add(
        makeItem(
          id: 'eq_manual_watering',
          group: GardenEquipmentGroup.pumpAndReservoir,
          name: 'Alat Penyiraman Manual & Wadah Cadangan',
          minimumSpec: 'Gembor berujung halus 3–5 L dan ember/jerigen cadangan bertutup',
          quantityLabel: '1 set',
          quantityCount: 1,
          purpose: 'Penyiraman terukur tanpa membutuhkan pompa listrik.',
          ecoAlt: 'Botol penyiram buatan sendiri dengan tutup berlubang halus untuk bibit.',
        ),
      );
    }

    // 5. Pipa & Konektor (jika memakai pompa / hidroponik / irigasi)
    if (needsPump || isHydroponic) {
      items.add(
        makeItem(
          id: 'eq_pipes_connectors',
          group: GardenEquipmentGroup.pipesAndConnectors,
          name: 'Pipa / Selang Distribusi, Elbow, Valve & Seal',
          minimumSpec: 'Selang PE / pipa PVC sesuai diameter desain, elbow, tee, katup pengatur aliran, dan lem/seal tahan bocor',
          quantityLabel: '1 paket (hitung panjang aktual dengan meteran)',
          quantityCount: 1,
          purpose: 'Menyalurkan aliran air/nutrisi ke setiap titik distribusi tanpa kebocoran.',
          ecoAlt: 'Selang PE 7 mm / 16 mm dengan konektor tekan standar.',
        ),
      );
    }

    // 6. Nutrisi & Media Tanam
    items.add(
      makeItem(
        id: 'eq_nutrients_media',
        group: GardenEquipmentGroup.nutrientsAndMedia,
        name: isHydroponic
            ? 'Nutrisi AB Mix & Media Semai (Rockwool / Cocopeat)'
            : 'Media Tanam Porous & Pupuk Dasar',
        minimumSpec: isHydroponic
            ? 'Nutrisi AB Mix khusus tanaman buah (Solanaceae) + media semai steril'
            : 'Campuran tanah gembur, kompos/pupuk kandang matang, dan sekam bakar/cocopeat + pupuk susulan untuk Solanaceae',
        quantityLabel: 'Sesuai jumlah wadah dan siklus tanam',
        purpose: 'Menyediakan unsur hara, aerasi akar, dan daya simpan air yang seimbang.',
        ecoAlt: 'Meracik media tanam sendiri dari kompos dan sekam bakar lokal.',
      ),
    );

    // 7. Timer & Alat Ukur
    items.add(
      makeItem(
        id: 'eq_timer_instruments',
        group: GardenEquipmentGroup.timerAndInstruments,
        name: isHydroponic
            ? 'Meteran, Timer & Alat Ukur (pH / TDS-EC Meter)'
            : 'Meteran Gulung & Alat Pendukung Pengukuran',
        minimumSpec: isHydroponic
            ? 'Meteran gulung, timer stopkontak (bila ada lampu/pompa), serta pH meter & TDS/EC meter terkalibrasi'
            : 'Meteran gulung min. 3–5 m untuk ukur ulang ruang; timer stopkontak opsional bila memakai grow light',
        quantityLabel: '1 set',
        quantityCount: 1,
        purpose: 'Memverifikasi dimensi ruang secara presisi dan menjaga jadwal/kualitas budidaya.',
        ecoAlt: 'Strip uji pH kertas sebagai alternatif ekonomis pH meter digital pada tahap awal.',
      ),
    );

    // 8. Perlengkapan Keselamatan (kontekstual sesuai lokasi terdeteksi)
    final isElevatedStructure =
        aiResult.detectedLocationType.requiresStructuralLoadWarning ||
            (aiResult.detectedLocationType ==
                    DetectedGardenLocationType.belumDapatDipastikan &&
                (input.locationType?.requiresStructuralLoadWarning ?? false));

    final safetySpec = <String>[
      if (needsElectricity)
        'Stopkontak/proteksi RCD/ELCB portabel, kotak pelindung sambungan tahan percikan, dan pengikat kabel agar tidak menyentuh lantai basah',
      if (isElevatedStructure)
        'Alas distribusi beban / tatakan kedap air untuk menjaga lantai balkon/rooftop tetap kering (setelah cek kapasitas beban struktur)',
      if (!isElevatedStructure)
        'Tatakan drainase kedap air untuk melindungi lantai ruangan/area tanam dari rembesan dan genangan',
      'Sarung tangan kebun dan alas anti-slip di area kerja basah',
    ].join('; ');

    items.add(
      makeItem(
        id: 'eq_safety_gear',
        group: GardenEquipmentGroup.safetyGear,
        name: 'Perlengkapan Keselamatan Listrik, Air & Kerja',
        minimumSpec: safetySpec,
        quantityLabel: '1 set wajib',
        quantityCount: 1,
        purpose: 'Mengurangi risiko sengatan listrik di area lembap, lantai licin, dan kebocoran air.',
        ecoAlt: 'Gunakan tray plastik standar dan kabel manajemen rapi; jangan mengurangi fitur proteksi RCD/ELCB bila memakai listrik.',
      ),
    );

    return items;
  }

  /// Menghitung ringkasan biaya keseluruhan secara deterministik tanpa mengarang angka.
  GardenOverallCostSummary calculateOverallCostSummary({
    required List<GardenEquipmentItem> equipmentItems,
    SpaceEconomicsResult? economicsResult,
    GardenElectricalCalculationResult? electricalResult,
  }) {
    var pricedCount = 0;
    var capMin = 0.0;
    var capMax = 0.0;

    for (final item in equipmentItems) {
      final entry = item.priceEntry;
      if (entry != null && entry.hasPriceRange) {
        pricedCount++;
        final qty = (item.quantityCount != null && item.quantityCount! > 0)
            ? item.quantityCount!
            : 1;
        capMin += entry.priceMinIdr! * qty;
        capMax += entry.effectiveMaxIdr! * qty;
      }
    }

    final unpricedCount = equipmentItems.length - pricedCount;
    final notes = <String>[];

    if (unpricedCount > 0) {
      notes.add(
        '$unpricedCount dari ${equipmentItems.length} item peralatan belum memiliki harga terkonfirmasi. Total modal peralatan di bawah hanya menjumlahkan item yang sudah diisi harganya.',
      );
    }
    if (economicsResult == null) {
      notes.add(
        'Analisis ekonomi belum lengkap sehingga biaya operasional per siklus belum tercantum.',
      );
    } else if (economicsResult.costCompleteness != SpaceCostCompleteness.complete) {
      notes.add(
        'Biaya operasional masih berstatus ${economicsResult.costCompleteness.label}.',
      );
    }
    if (electricalResult != null &&
        electricalResult.hasDevices &&
        electricalResult.monthlyCostIdr == null) {
      notes.add(
        'Tarif listrik (Rp/kWh) belum dimasukkan sehingga estimasi biaya listrik bulanan belum dihitung.',
      );
    }

    return GardenOverallCostSummary(
      totalEquipmentItems: equipmentItems.length,
      pricedEquipmentItems: pricedCount,
      unpricedEquipmentItems: unpricedCount,
      equipmentCapitalMinIdr: capMin,
      equipmentCapitalMaxIdr: capMax,
      operationalCostPerCycleIdr: economicsResult?.baseOperationalCostPerCycleIdr,
      investmentDepreciationPerCycleIdr:
          economicsResult?.investmentSummary.totalAllocationPerCycleIdr,
      monthlyElectricityCostIdr: electricalResult?.monthlyCostIdr,
      completenessNotes: notes,
    );
  }
}
