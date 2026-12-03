import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';

/// Katalog terpusat spesifikasi agronomi SOLASPACE berbasis audit PDF primer
/// dan catatan lapang terverifikasi.
///
/// Prinsip integritas data:
/// - Satu [SpaceCropSpec] mewakili satu kombinasi komoditas, metode, dan
///   konteks penelitian agar studi berbeda tidak pernah dicampur.
/// - Nilai `null` menandakan parameter belum tersedia atau belum tervalidasi
///   pada sumber tersebut (bukan nol dan bukan asumsi).
/// - Dosis pupuk dan hasil panen dicatat sesuai satuan asli sumber tanpa
///   konversi lintas satuan (`kg/ha` ke `g/polibag` atau `ton/ha` ke `g/tan`).
class SpaceAgronomyCatalog {
  SpaceAgronomyCatalog._();

  /// Daftar seluruh komoditas Solanaceae yang dicakup SOLASPACE.
  static const List<SpaceCropId> availableCrops = SpaceCropId.values;

  /// Daftar seluruh metode budidaya yang dicakup SOLASPACE.
  static const List<SpaceCultivationMethod> availableMethods =
      SpaceCultivationMethod.values;

  /// Daftar spesifikasi agronomi yang didukung oleh publikasi teraudit.
  static const List<SpaceCropSpec> specs = <SpaceCropSpec>[
    // =========================================================================
    // 1. CABAI MERAH BESAR
    // =========================================================================
    SpaceCropSpec(
      id: 'cabai_merah_besar_bedengan_widyanti_2015',
      cropId: SpaceCropId.cabaiMerahBesar,
      method: SpaceCultivationMethod.bedengan,
      isRecommended: true,
      overallStatus: SpaceValidationStatus.tervalidasiLangsung,
      studyContext: SpaceStudyContext(
        variety: 'Gada F1',
        location: 'Dramaga, Bogor, Jawa Barat',
        environment: SpaceGrowingEnvironment.openField,
        soilOrSystemNote:
            'Tanah Inceptisols, bedengan efektif 90 × 500 cm, pengapuran 2,6 ton/ha.',
      ),
      parameterValidation: SpaceParameterValidation(
        spacingStatus: SpaceValidationStatus.tervalidasiParsial,
        containerStatus: SpaceValidationStatus.belumTervalidasi,
        mediaStatus: SpaceValidationStatus.tervalidasiLangsung,
        fertilizerStatus: SpaceValidationStatus.tervalidasiLangsung,
        harvestAgeStatus: SpaceValidationStatus.tervalidasiLangsung,
        yieldStatus: SpaceValidationStatus.tervalidasiLangsung,
      ),
      bedWidthCm: 90.0,
      furrowWidthCm: 60.0,
      bedHeightCm: 30.0,
      mediaComposition: 'Tanah Inceptisols + kapur pertanian 2,6 ton/ha',
      fertilizerNote:
          'Pupuk kandang 20 ton/ha + SP-36 192 kg/ha + Urea 328 kg/ha + '
          'KCl optimum 812,5 kg/ha (487,5 kg K2O/ha).',
      harvestStartHst: 70,
      yieldRange: SpaceYieldRange(
        minPerPlantGram: 345.30,
        maxPerPlantGram: 429.39,
        minTonPerHa: 8.11,
        maxTonPerHa: 9.19,
        isFullCycle: true,
        validationStatus: SpaceValidationStatus.tervalidasiLangsung,
        note:
            'Hasil total per tanaman 345,30–429,39 g (Tabel 6) dan total '
            '8,11–9,19 ton/ha (layak pasar 6,18–8,10 ton/ha, Tabel 7–8).',
        sources: [
          SpaceSourceReference(
            authors: 'Widyanti, A. S., & Susila, A. D.',
            year: 2015,
            title:
                'Rekomendasi Pemupukan Kalium pada Budi Daya Cabai Merah Besar '
                '(Capsicum annuum L.) di Inceptisols Dramaga',
            publication: 'Jurnal Hortikultura Indonesia, 6(2), 65–74',
            doiOrUrl: 'https://doi.org/10.29244/jhi.6.2.65-74',
            doi: '10.29244/jhi.6.2.65-74',
            pageOrTable: 'Hlm. 69–70, Tabel 5–8',
            studyCondition: 'Lahan terbuka Inceptisols Dramaga, var. Gada F1',
            isPrimaryExperiment: true,
            sourceType: SpaceSourceType.primaryExperiment,
          ),
        ],
      ),
      agronomicNote:
          'Dimensi bedengan (lebar 90 cm, tinggi 30 cm, parit 60 cm), dosis '
          'pemupukan, umur panen pertama (69,75–71,00 HST), dan hasil panen '
          'tervalidasi langsung dari eksperimen primer.',
      sources: [
        SpaceSourceReference(
          authors: 'Widyanti, A. S., & Susila, A. D.',
          year: 2015,
          title:
              'Rekomendasi Pemupukan Kalium pada Budi Daya Cabai Merah Besar '
              '(Capsicum annuum L.) di Inceptisols Dramaga',
          publication: 'Jurnal Hortikultura Indonesia, 6(2), 65–74',
          doiOrUrl: 'https://doi.org/10.29244/jhi.6.2.65-74',
          doi: '10.29244/jhi.6.2.65-74',
          pageOrTable: 'Hlm. 66–70, Tabel 5–8',
          studyCondition: 'Lahan terbuka Inceptisols Dramaga, var. Gada F1',
          isPrimaryExperiment: true,
          sourceType: SpaceSourceType.primaryExperiment,
        ),
      ],
    ),
    SpaceCropSpec(
      id: 'cabai_merah_besar_bedengan_maftuah_2019',
      cropId: SpaceCropId.cabaiMerahBesar,
      method: SpaceCultivationMethod.bedengan,
      isRecommended: true,
      overallStatus: SpaceValidationStatus.tervalidasiLangsung,
      studyContext: SpaceStudyContext(
        variety: 'Hot Chilli',
        location: 'Palangkaraya, Kalimantan Tengah',
        environment: SpaceGrowingEnvironment.openField,
        soilOrSystemNote: 'Lahan gambut masam (pH 4,67), 2 baris per bedengan.',
      ),
      parameterValidation: SpaceParameterValidation(
        spacingStatus: SpaceValidationStatus.tervalidasiLangsung,
        containerStatus: SpaceValidationStatus.belumTervalidasi,
        mediaStatus: SpaceValidationStatus.tervalidasiLangsung,
        fertilizerStatus: SpaceValidationStatus.tervalidasiLangsung,
        harvestAgeStatus: SpaceValidationStatus.belumTervalidasi,
        yieldStatus: SpaceValidationStatus.tervalidasiLangsung,
      ),
      rowSpacingCm: 50.0,
      plantSpacingCm: 40.0,
      bedWidthCm: 120.0,
      furrowWidthCm: 30.0,
      bedHeightCm: 30.0,
      rowsPerBed: 2,
      mediaComposition: 'Lahan gambut pH 4,67 (spesifik agroekosistem gambut)',
      fertilizerNote: 'Urea 100 kg/ha + SP-36 200 kg/ha + KCl 120 kg/ha.',
      harvestCount: 12,
      yieldRange: SpaceYieldRange(
        minTonPerHa: 4.5,
        maxTonPerHa: 9.8,
        isFullCycle: true,
        harvestCount: 12,
        validationStatus: SpaceValidationStatus.tervalidasiLangsung,
        note:
            'Hasil 12 kali panen pada lahan gambut (Gambar 1 hlm. 107). Tidak '
            'dikonversi ke g/tanaman karena bobot per tanaman tidak disajikan.',
        sources: [
          SpaceSourceReference(
            authors: 'Maftuah, E., & Hayati, A.',
            year: 2019,
            title:
                'Ameliorasi Lahan Gambut untuk Meningkatkan Pertumbuhan dan '
                'Hasil Cabai Merah',
            publication: 'Jurnal Hortikultura Indonesia, 10(2), 102–111',
            doiOrUrl: 'https://doi.org/10.29244/jhi.10.2.102-111',
            doi: '10.29244/jhi.10.2.102-111',
            pageOrTable: 'Hlm. 104, Gambar 1 hlm. 107',
            studyCondition: 'Lahan gambut pH 4,67 Palangkaraya, var. Hot Chilli',
            isPrimaryExperiment: true,
            sourceType: SpaceSourceType.primaryExperiment,
          ),
        ],
      ),
      agronomicNote:
          'Berlaku spesifik untuk agroekosistem lahan gambut masam; tidak '
          'disamaratakan dengan tanah mineral.',
      sources: [
        SpaceSourceReference(
          authors: 'Maftuah, E., & Hayati, A.',
          year: 2019,
          title:
              'Ameliorasi Lahan Gambut untuk Meningkatkan Pertumbuhan dan '
              'Hasil Cabai Merah',
          publication: 'Jurnal Hortikultura Indonesia, 10(2), 102–111',
          doiOrUrl: 'https://doi.org/10.29244/jhi.10.2.102-111',
          doi: '10.29244/jhi.10.2.102-111',
          pageOrTable: 'Hlm. 104, Gambar 1 hlm. 107',
          studyCondition: 'Lahan gambut pH 4,67 Palangkaraya, var. Hot Chilli',
          isPrimaryExperiment: true,
          sourceType: SpaceSourceType.primaryExperiment,
        ),
      ],
    ),
    SpaceCropSpec(
      id: 'cabai_merah_besar_polybag_rismayanti_2024',
      cropId: SpaceCropId.cabaiMerahBesar,
      method: SpaceCultivationMethod.polybag,
      isRecommended: true,
      overallStatus: SpaceValidationStatus.tervalidasiParsial,
      studyContext: SpaceStudyContext(
        variety: 'Pilar F1',
        location: 'Tasikmalaya, Jawa Barat',
        altitudeMasl: 359,
        environment: SpaceGrowingEnvironment.openField,
        soilOrSystemNote:
            'Monokultur polibag di lahan terbuka; pengamatan dihentikan pada '
            'panen ke-2 akibat angin kencang.',
      ),
      parameterValidation: SpaceParameterValidation(
        spacingStatus: SpaceValidationStatus.belumTervalidasi,
        containerStatus: SpaceValidationStatus.tervalidasiLangsung,
        mediaStatus: SpaceValidationStatus.tervalidasiLangsung,
        fertilizerStatus: SpaceValidationStatus.tervalidasiParsial,
        harvestAgeStatus: SpaceValidationStatus.tervalidasiParsial,
        yieldStatus: SpaceValidationStatus.tervalidasiParsial,
      ),
      containerSizeLabel: '40 × 50 cm (ukuran lipat; diameter terisi tidak disebut)',
      containerMediaWeightKg: 7.0,
      plantsPerContainer: 1,
      mediaComposition: 'Tanah : pupuk kandang kambing : arang sekam (1:1:1)',
      fertilizerNote:
          'NPK 16:16:16 diuji 3, 4 (optimal bersama POC 50%), 5 g/polibag '
          '(3 tahap: 2 MST, muncul bunga, mulai berbuah) + POC urin kelinci '
          '50% mingguan (2–13 MST). Catatan: penulis menurunkan dosis dari '
          '150–250 kg/ha ÷ 50.000 tan/ha lalu mengujinya di polibag.',
      transplantingAgeDays: 28,
      harvestCount: 2,
      yieldRange: SpaceYieldRange(
        minPerPlantGram: 71.26,
        referencePerPlantGram: 163.74,
        maxPerPlantGram: 169.16,
        isFullCycle: false,
        harvestCount: 2,
        validationStatus: SpaceValidationStatus.tervalidasiParsial,
        note:
            'HASIL PANEN PARSIAL (hanya 2 kali panen akibat angin kencang, '
            'hlm. 13). Tidak merepresentasikan hasil satu siklus penuh.',
        sources: [
          SpaceSourceReference(
            authors: 'Rismayanti, A., Rosmala, A., & Lestari, P.',
            year: 2024,
            title:
                'Respons Pertumbuhan dan Produksi Cabai Merah (Capsicum annuum '
                'L.) terhadap Aplikasi Pupuk NPK 16:16:16 dan Pupuk Organik '
                'Urin Kelinci',
            publication: 'Jurnal Hortikultura Indonesia, 15(1), 8–15',
            doiOrUrl: 'https://doi.org/10.29244/jhi.15.1.8-15',
            doi: '10.29244/jhi.15.1.8-15',
            pageOrTable: 'Hlm. 9–13, Tabel 3–4 hlm. 12',
            studyCondition: 'Polibag lahan terbuka Tasikmalaya 359 mdpl, var. Pilar F1',
            isPrimaryExperiment: true,
            sourceType: SpaceSourceType.primaryExperiment,
          ),
        ],
      ),
      agronomicNote:
          'Ukuran polibag, bobot media 7 kg, rasio media 1:1:1, dan pindah '
          'tanam 28 hari tervalidasi langsung; hasil panen parsial (2×) dan '
          'umur panen HST tidak dicantumkan (hanya berbunga 5,17–5,50 MST).',
      sources: [
        SpaceSourceReference(
          authors: 'Rismayanti, A., Rosmala, A., & Lestari, P.',
          year: 2024,
          title:
              'Respons Pertumbuhan dan Produksi Cabai Merah (Capsicum annuum '
              'L.) terhadap Aplikasi Pupuk NPK 16:16:16 dan Pupuk Organik '
              'Urin Kelinci',
          publication: 'Jurnal Hortikultura Indonesia, 15(1), 8–15',
          doiOrUrl: 'https://doi.org/10.29244/jhi.15.1.8-15',
          doi: '10.29244/jhi.15.1.8-15',
          pageOrTable: 'Hlm. 9–13, Tabel 3–4 hlm. 12',
          studyCondition: 'Polibag lahan terbuka Tasikmalaya 359 mdpl, var. Pilar F1',
          isPrimaryExperiment: true,
          sourceType: SpaceSourceType.primaryExperiment,
        ),
      ],
    ),
    SpaceCropSpec(
      id: 'cabai_merah_besar_polybag_dermawan_2019',
      cropId: SpaceCropId.cabaiMerahBesar,
      method: SpaceCultivationMethod.polybag,
      isRecommended: true,
      overallStatus: SpaceValidationStatus.tervalidasiParsial,
      studyContext: SpaceStudyContext(
        variety: 'Karina, Tombak, Panex 100 F1',
        location: 'Makassar, Sulawesi Selatan',
        environment: SpaceGrowingEnvironment.openField,
        soilOrSystemNote: 'Monokultur polibag dengan pemupukan susulan berbasis uji tanah.',
      ),
      parameterValidation: SpaceParameterValidation(
        spacingStatus: SpaceValidationStatus.belumTervalidasi,
        containerStatus: SpaceValidationStatus.tervalidasiLangsung,
        mediaStatus: SpaceValidationStatus.belumTervalidasi,
        fertilizerStatus: SpaceValidationStatus.tervalidasiLangsung,
        harvestAgeStatus: SpaceValidationStatus.tervalidasiLangsung,
        yieldStatus: SpaceValidationStatus.belumTervalidasi,
      ),
      containerSizeLabel: '40 × 50 cm (ukuran lipat; diameter terisi tidak disebut)',
      plantsPerContainer: 1,
      fertilizerNote:
          'Susulan berbasis analisis tanah: Urea 0,87 g + SP-36 1,75 g + '
          'KCl 1,49 g per tanaman pada 7, 30, dan 50 HST.',
      harvestStartHst: 90,
      harvestEndHst: 110,
      harvestCount: 3,
      harvestIntervalDays: 10,
      agronomicNote:
          'Publikasi hanya melaporkan jumlah buah per tanaman (Tabel 4 hlm. 6) '
          'dan tidak menyajikan bobot panen (g/tanaman), sehingga hasil panen '
          'tetap null (BELUM TERVALIDASI).',
      sources: [
        SpaceSourceReference(
          authors: 'Dermawan et al.',
          year: 2019,
          title: 'Pertumbuhan dan Produksi Tiga Varietas Cabai Merah Besar di Polibag',
          publication: 'Jurnal Hortikultura Indonesia, 10(1), 1–9',
          doiOrUrl: 'https://doi.org/10.29244/jhi.10.1.1-9',
          doi: '10.29244/jhi.10.1.1-9',
          pageOrTable: 'Hlm. 3–6, Tabel 4 hlm. 6',
          studyCondition: 'Polibag Makassar, var. Karina, Tombak, Panex 100 F1',
          isPrimaryExperiment: true,
          sourceType: SpaceSourceType.primaryExperiment,
        ),
      ],
    ),

    // =========================================================================
    // 2. CABAI RAWIT
    // =========================================================================
    SpaceCropSpec(
      id: 'cabai_rawit_polybag_screenhouse_marliah_2022',
      cropId: SpaceCropId.cabaiRawit,
      method: SpaceCultivationMethod.polybag,
      isRecommended: true,
      overallStatus: SpaceValidationStatus.tervalidasiLangsung,
      studyContext: SpaceStudyContext(
        variety: 'Bara (Capsicum frutescens)',
        location: 'Banda Aceh, Aceh',
        environment: SpaceGrowingEnvironment.screenhouse,
        soilOrSystemNote:
            'Rumah Kasa Universitas Syiah Kuala (bukan polibag ruang terbuka).',
      ),
      parameterValidation: SpaceParameterValidation(
        spacingStatus: SpaceValidationStatus.belumTervalidasi,
        containerStatus: SpaceValidationStatus.tervalidasiParsial,
        mediaStatus: SpaceValidationStatus.tervalidasiParsial,
        fertilizerStatus: SpaceValidationStatus.tervalidasiLangsung,
        harvestAgeStatus: SpaceValidationStatus.tervalidasiLangsung,
        yieldStatus: SpaceValidationStatus.tervalidasiLangsung,
      ),
      containerSizeLabel: 'Polibag kapasitas 5 kg (dimensi cm tidak dicantumkan)',
      containerMediaWeightKg: 5.0,
      plantsPerContainer: 1,
      mediaComposition: 'Tanah + pupuk kandang (rasio campuran tidak dirinci)',
      fertilizerNote:
          'NPK DGW Compaction diuji 0, 3 (optimal), 6 g/polibag dalam 2 tahap.',
      transplantingAgeDays: 25,
      harvestStartHst: 100,
      harvestCount: 8,
      harvestIntervalDays: 14,
      yieldRange: SpaceYieldRange(
        minPerPlantGram: 127.05,
        maxPerPlantGram: 293.01,
        isFullCycle: true,
        harvestCount: 8,
        validationStatus: SpaceValidationStatus.tervalidasiLangsung,
        note:
            'Hasil 8 kali panen (interval 14 hari) khusus kondisi rumah kasa '
            '(Tabel 7 hlm. 351). Data polibag ruang terbuka belum tervalidasi.',
        sources: [
          SpaceSourceReference(
            authors: 'Marliah, A., Hayati, E., & Mulyani, S.',
            year: 2022,
            title:
                'Pertumbuhan dan Hasil Tanaman Cabai Rawit (Capsicum frutescens '
                'L.) pada Beberapa Dosis Pupuk NPK di Rumah Kasa',
            publication: 'Jurnal Agrium, 19(4), 343–353',
            doiOrUrl: 'https://doi.org/10.29103/agrium.v19i4.9735',
            doi: '10.29103/agrium.v19i4.9735',
            pageOrTable: 'Tabel 7 hlm. 351',
            studyCondition: 'Polibag 5 kg di Rumah Kasa Banda Aceh, var. Bara',
            isPrimaryExperiment: true,
            sourceType: SpaceSourceType.primaryExperiment,
          ),
        ],
      ),
      agronomicNote:
          'Berlaku untuk budidaya polibag di dalam rumah kasa; ukuran cm wadah '
          'dan jarak antarpolibag tidak dicantumkan pada sumber.',
      sources: [
        SpaceSourceReference(
          authors: 'Marliah, A., Hayati, E., & Mulyani, S.',
          year: 2022,
          title:
              'Pertumbuhan dan Hasil Tanaman Cabai Rawit (Capsicum frutescens '
              'L.) pada Beberapa Dosis Pupuk NPK di Rumah Kasa',
          publication: 'Jurnal Agrium, 19(4), 343–353',
          doiOrUrl: 'https://doi.org/10.29103/agrium.v19i4.9735',
          doi: '10.29103/agrium.v19i4.9735',
          pageOrTable: 'Hlm. 345–351, Tabel 7',
          studyCondition: 'Polibag 5 kg di Rumah Kasa Banda Aceh, var. Bara',
          isPrimaryExperiment: true,
          sourceType: SpaceSourceType.primaryExperiment,
        ),
      ],
    ),
    SpaceCropSpec(
      id: 'cabai_rawit_bedengan_susila_2020',
      cropId: SpaceCropId.cabaiRawit,
      method: SpaceCultivationMethod.bedengan,
      isRecommended: true,
      overallStatus: SpaceValidationStatus.tervalidasiLangsung,
      studyContext: SpaceStudyContext(
        variety: 'Nirmala F1',
        location: 'Bogor, Jawa Barat',
        environment: SpaceGrowingEnvironment.openField,
        soilOrSystemNote:
            'Bedengan mulsa 1,5 × 5 m double row; mengalami defisit air serta '
            'kandungan P dan K tanah awal tinggi.',
      ),
      parameterValidation: SpaceParameterValidation(
        spacingStatus: SpaceValidationStatus.tervalidasiLangsung,
        containerStatus: SpaceValidationStatus.belumTervalidasi,
        mediaStatus: SpaceValidationStatus.tervalidasiLangsung,
        fertilizerStatus: SpaceValidationStatus.tervalidasiLangsung,
        harvestAgeStatus: SpaceValidationStatus.tervalidasiLangsung,
        yieldStatus: SpaceValidationStatus.tervalidasiLangsung,
      ),
      rowSpacingCm: 50.0,
      plantSpacingCm: 50.0,
      bedWidthCm: 150.0,
      rowsPerBed: 2,
      mulchType: 'Mulsa plastik',
      fertilizerNote:
          'Pupuk kandang 20 ton/ha + fertigasi vs konvensional (Tabel 1 hlm. 270).',
      harvestStartHst: 75,
      harvestEndHst: 89,
      harvestCount: 8,
      harvestIntervalDays: 6,
      yieldRange: SpaceYieldRange(
        minTonPerHa: 0.92,
        maxTonPerHa: 3.46,
        isFullCycle: false,
        harvestCount: 8,
        validationStatus: SpaceValidationStatus.tervalidasiLangsung,
        note:
            'Percobaan 1 (5× panen): 0,92–3,46 ton/ha; Percobaan 2 (8× panen): '
            '2,00–2,46 ton/ha (Tabel 6 hlm. 273; rendah akibat defisit air). '
            'Tidak dikonversi ke g/tanaman.',
        sources: [
          SpaceSourceReference(
            authors: 'Susila, A. D., Oktavia, & Wirabawana',
            year: 2020,
            title:
                'Aplikasi Fertigasi dan Pemupukan Konvensional pada Budidaya '
                'Cabai Rawit (Capsicum frutescens L.)',
            publication: 'Jurnal Agronomi Indonesia, 48(3), 268–274',
            doiOrUrl: 'https://doi.org/10.24831/jai.v48i3.32662',
            doi: '10.24831/jai.v48i3.32662',
            pageOrTable: 'Tabel 1 hlm. 270, Tabel 3 hlm. 272, Tabel 6 hlm. 273',
            studyCondition: 'Bedengan mulsa lahan terbuka, var. Nirmala F1',
            isPrimaryExperiment: true,
            sourceType: SpaceSourceType.primaryExperiment,
          ),
        ],
      ),
      agronomicNote:
          '50% buah masak tercatat pada 75,25–88,75 HST dengan interval panen '
          '5–7 hari.',
      sources: [
        SpaceSourceReference(
          authors: 'Susila, A. D., Oktavia, & Wirabawana',
          year: 2020,
          title:
              'Aplikasi Fertigasi dan Pemupukan Konvensional pada Budidaya '
              'Cabai Rawit (Capsicum frutescens L.)',
          publication: 'Jurnal Agronomi Indonesia, 48(3), 268–274',
          doiOrUrl: 'https://doi.org/10.24831/jai.v48i3.32662',
          doi: '10.24831/jai.v48i3.32662',
          pageOrTable: 'Tabel 1 hlm. 270, Tabel 3 hlm. 272, Tabel 6 hlm. 273',
          studyCondition: 'Bedengan mulsa lahan terbuka, var. Nirmala F1',
          isPrimaryExperiment: true,
          sourceType: SpaceSourceType.primaryExperiment,
        ),
      ],
    ),
    SpaceCropSpec(
      id: 'cabai_rawit_bedengan_siahaan_2022',
      cropId: SpaceCropId.cabaiRawit,
      method: SpaceCultivationMethod.bedengan,
      isRecommended: true,
      overallStatus: SpaceValidationStatus.tervalidasiLangsung,
      studyContext: SpaceStudyContext(
        variety: '10 genotipe Capsicum frutescens (kondisi 0% naungan)',
        location: 'Cikabayan, IPB Bogor, Jawa Barat',
        environment: SpaceGrowingEnvironment.openField,
        soilOrSystemNote:
            'Uji toleransi naungan; angka yang dicatat khusus perlakuan 0% '
            'naungan (pada naungan 50% hasil hingga 337,31 g/tanaman; 10 '
            'genotipe C. annuum rawit pada 0% naungan: 63,99–139,70 g/tanaman).',
      ),
      parameterValidation: SpaceParameterValidation(
        spacingStatus: SpaceValidationStatus.tervalidasiLangsung,
        containerStatus: SpaceValidationStatus.belumTervalidasi,
        mediaStatus: SpaceValidationStatus.belumTervalidasi,
        fertilizerStatus: SpaceValidationStatus.tervalidasiLangsung,
        harvestAgeStatus: SpaceValidationStatus.belumTervalidasi,
        yieldStatus: SpaceValidationStatus.tervalidasiLangsung,
      ),
      rowSpacingCm: 50.0,
      plantSpacingCm: 50.0,
      fertilizerNote: 'NPK Mutiara 10 g/L sebanyak 250 mL/tanaman/minggu.',
      yieldRange: SpaceYieldRange(
        minPerPlantGram: 102.44,
        maxPerPlantGram: 244.48,
        isFullCycle: true,
        validationStatus: SpaceValidationStatus.tervalidasiLangsung,
        note:
            'Rentang 10 genotipe C. frutescens tanpa naungan (Tabel 2 hlm. 75). '
            'Tidak digabungkan dengan kelompok C. annuum rawit (63,99–139,70 g).',
        sources: [
          SpaceSourceReference(
            authors: 'Siahaan et al.',
            year: 2022,
            title:
                'Evaluasi 20 Genotipe Cabai Rawit pada Kondisi Naungan dan '
                'Tanpa Naungan',
            publication: 'Jurnal Agronomi Indonesia, 50(1), 73–79',
            doiOrUrl: 'https://doi.org/10.24831/jai.v50i1.38832',
            doi: '10.24831/jai.v50i1.38832',
            pageOrTable: 'Tabel 2 hlm. 75',
            studyCondition: 'Lahan terbuka 0% naungan Cikabayan IPB, 10 genotipe C. frutescens',
            isPrimaryExperiment: true,
            sourceType: SpaceSourceType.primaryExperiment,
          ),
        ],
      ),
      agronomicNote:
          'Dimensi bedengan dan umur panen tidak dicantumkan; jarak tanam '
          '50 × 50 cm dan hasil per tanaman pada 0% naungan tervalidasi langsung.',
      sources: [
        SpaceSourceReference(
          authors: 'Siahaan et al.',
          year: 2022,
          title:
              'Evaluasi 20 Genotipe Cabai Rawit pada Kondisi Naungan dan '
              'Tanpa Naungan',
          publication: 'Jurnal Agronomi Indonesia, 50(1), 73–79',
          doiOrUrl: 'https://doi.org/10.24831/jai.v50i1.38832',
          doi: '10.24831/jai.v50i1.38832',
          pageOrTable: 'Hlm. 74–75, Tabel 2',
          studyCondition: 'Lahan terbuka 0% naungan Cikabayan IPB, 10 genotipe C. frutescens',
          isPrimaryExperiment: true,
          sourceType: SpaceSourceType.primaryExperiment,
        ),
      ],
    ),

    // =========================================================================
    // 3. TOMAT DETERMINATE (hanya sumber yang secara eksplisit menyatakan tipe)
    // =========================================================================
    SpaceCropSpec(
      id: 'tomat_determinate_gh_daryanto_2020',
      cropId: SpaceCropId.tomatDeterminate,
      method: SpaceCultivationMethod.greenhouseSubstrat,
      isRecommended: true,
      overallStatus: SpaceValidationStatus.tervalidasiLangsung,
      studyContext: SpaceStudyContext(
        variety: 'Tymoti, Tantyna, Rewako (eksplisit determinate)',
        location: 'Depok, Jawa Barat',
        altitudeMasl: 54,
        environment: SpaceGrowingEnvironment.greenhouse,
        soilOrSystemNote: 'Greenhouse dataran rendah bersuhu 29–36 °C.',
      ),
      parameterValidation: SpaceParameterValidation(
        spacingStatus: SpaceValidationStatus.belumTervalidasi,
        containerStatus: SpaceValidationStatus.belumTervalidasi,
        mediaStatus: SpaceValidationStatus.tervalidasiLangsung,
        fertilizerStatus: SpaceValidationStatus.tervalidasiLangsung,
        harvestAgeStatus: SpaceValidationStatus.tervalidasiLangsung,
        yieldStatus: SpaceValidationStatus.belumTervalidasi,
      ),
      mediaComposition: 'Cocopeat : arang sekam (1:1)',
      fertilizerNote:
          'Larutan AB Mix diuji 500, 1.000, 1.500 ppm sebanyak 250 mL/tanaman/hari.',
      harvestStartHst: 70,
      harvestEndHst: 78,
      agronomicNote:
          'Tipe tumbuh determinate dinyatakan eksplisit pada Tabel 1 hlm. 159. '
          'Tabel 6 hlm. 161 melaporkan bobot/buah 37,93–50,77 g dan '
          '3,66–25,33 buah/tanaman, tetapi total bobot per tanaman tidak '
          'ditabelkan sehingga yieldRange tetap null.',
      sources: [
        SpaceSourceReference(
          authors: 'Daryanto et al.',
          year: 2020,
          title:
              'Respons Varietas Tomat Determinate dan Indeterminate terhadap '
              'Konsentrasi Nutrisi AB Mix di Greenhouse Dataran Rendah',
          publication: 'Jurnal Agronomi Indonesia, 48(2), 157–164',
          doiOrUrl: 'https://doi.org/10.24831/jai.v48i2.30502',
          doi: '10.24831/jai.v48i2.30502',
          pageOrTable: 'Tabel 1 hlm. 159, Tabel 6 hlm. 161',
          studyCondition:
              'Greenhouse dataran rendah Depok 54 mdpl (29–36 °C), var. Tymoti/Tantyna/Rewako',
          isPrimaryExperiment: true,
          sourceType: SpaceSourceType.primaryExperiment,
        ),
      ],
    ),

    // =========================================================================
    // 4. TOMAT INDETERMINATE (hanya sumber yang secara eksplisit menyatakan tipe)
    // =========================================================================
    SpaceCropSpec(
      id: 'tomat_indeterminate_gh_daryanto_2020',
      cropId: SpaceCropId.tomatIndeterminate,
      method: SpaceCultivationMethod.greenhouseSubstrat,
      isRecommended: true,
      overallStatus: SpaceValidationStatus.tervalidasiLangsung,
      studyContext: SpaceStudyContext(
        variety: 'Agatha, Ultima (eksplisit indeterminate)',
        location: 'Depok, Jawa Barat',
        altitudeMasl: 54,
        environment: SpaceGrowingEnvironment.greenhouse,
        soilOrSystemNote:
            'Greenhouse dataran rendah bersuhu 29–36 °C (cekaman panas '
            'menurunkan bobot per buah sekitar 40%).',
      ),
      parameterValidation: SpaceParameterValidation(
        spacingStatus: SpaceValidationStatus.belumTervalidasi,
        containerStatus: SpaceValidationStatus.belumTervalidasi,
        mediaStatus: SpaceValidationStatus.tervalidasiLangsung,
        fertilizerStatus: SpaceValidationStatus.tervalidasiLangsung,
        harvestAgeStatus: SpaceValidationStatus.tervalidasiLangsung,
        yieldStatus: SpaceValidationStatus.belumTervalidasi,
      ),
      mediaComposition: 'Cocopeat : arang sekam (1:1)',
      fertilizerNote:
          'Larutan AB Mix diuji 500, 1.000, 1.500 ppm sebanyak 250 mL/tanaman/hari.',
      harvestStartHst: 74,
      harvestEndHst: 84,
      agronomicNote:
          'Tipe tumbuh indeterminate dinyatakan eksplisit pada Tabel 1 hlm. 159. '
          'Tabel 6 hlm. 161 melaporkan 68,22–86,47 g/buah dan 11,00–13,67 '
          'buah/tanaman (total bobot per tanaman tidak ditabelkan sehingga '
          'yieldRange tetap null).',
      sources: [
        SpaceSourceReference(
          authors: 'Daryanto et al.',
          year: 2020,
          title:
              'Respons Varietas Tomat Determinate dan Indeterminate terhadap '
              'Konsentrasi Nutrisi AB Mix di Greenhouse Dataran Rendah',
          publication: 'Jurnal Agronomi Indonesia, 48(2), 157–164',
          doiOrUrl: 'https://doi.org/10.24831/jai.v48i2.30502',
          doi: '10.24831/jai.v48i2.30502',
          pageOrTable: 'Tabel 1 hlm. 159, Tabel 6 hlm. 161',
          studyCondition:
              'Greenhouse dataran rendah Depok 54 mdpl (29–36 °C), var. Agatha/Ultima',
          isPrimaryExperiment: true,
          sourceType: SpaceSourceType.primaryExperiment,
        ),
      ],
    ),

    // =========================================================================
    // 5. TERONG UNGU
    // =========================================================================
    SpaceCropSpec(
      id: 'terong_ungu_polybag_mustang_kadafi_2022',
      cropId: SpaceCropId.terongUngu,
      method: SpaceCultivationMethod.polybag,
      isRecommended: true,
      overallStatus: SpaceValidationStatus.tervalidasiParsial,
      studyContext: SpaceStudyContext(
        variety: 'Mustang F1',
        location: 'Tebing Tinggi, Sumatera Utara',
        environment: SpaceGrowingEnvironment.openField,
        soilOrSystemNote:
            'Monokultur polibag RAL faktorial 3×3 (5 ulangan, Mar–Jun 2021).',
      ),
      parameterValidation: SpaceParameterValidation(
        spacingStatus: SpaceValidationStatus.belumTervalidasi,
        containerStatus: SpaceValidationStatus.tervalidasiLangsung,
        mediaStatus: SpaceValidationStatus.tervalidasiLangsung,
        fertilizerStatus: SpaceValidationStatus.tervalidasiLangsung,
        harvestAgeStatus: SpaceValidationStatus.belumTervalidasi,
        yieldStatus: SpaceValidationStatus.tervalidasiParsial,
      ),
      containerSizeLabel: '40 × 40 cm (ukuran lipat; diameter terisi tidak disebut)',
      plantsPerContainer: 1,
      mediaComposition:
          'Tanah latosol : pasir : pupuk kandang kambing (diuji 1:1:2, 1:2:1, '
          '2:1:1; antar media tidak berbeda nyata).',
      fertilizerNote:
          'NPK 16-16-16 diuji langsung pada 7, 13 (optimal), dan 19 g/polibag.',
      yieldRange: SpaceYieldRange(
        minPerPlantGram: 700.53,
        referencePerPlantGram: 960.06,
        maxPerPlantGram: 976.40,
        isFullCycle: null,
        validationStatus: SpaceValidationStatus.tervalidasiParsial,
        note:
            'Berdasarkan dosis NPK (Tabel 2 hlm. 123): 7 g = 700,53 g (5,40 '
            'buah), 13 g optimal = 960,06 g (7,33 buah), 19 g = 976,40 g '
            '(7,40 buah). Umur panen dan jumlah kali panen tidak dinyatakan.',
        sources: [
          SpaceSourceReference(
            authors: 'Kadafi, M., Parwati, W. D. U., & Hartati, R. M.',
            year: 2022,
            title:
                'Pengaruh Komposisi Media Tanam dan Dosis Pupuk NPK terhadap '
                'Pertumbuhan dan Hasil Tanaman Terong Ungu',
            publication: 'Agroista: Jurnal Agroteknologi, 6(2), 120–125',
            doiOrUrl: 'https://doi.org/10.55180/agi.v6i2.329',
            doi: '10.55180/agi.v6i2.329',
            url: 'https://jurnal.instiperjogja.ac.id/index.php/AGI/article/download/329/291',
            pageOrTable: 'Hlm. 122, Tabel 1–2 hlm. 123',
            studyCondition: 'Polibag 40×40 cm Tebing Tinggi, var. Mustang F1',
            isPrimaryExperiment: true,
            sourceType: SpaceSourceType.primaryExperiment,
          ),
        ],
      ),
      agronomicNote:
          'Jarak antarpolibag, umur panen (HST), dan jumlah kali panen tidak '
          'tercantum pada publikasi.',
      sources: [
        SpaceSourceReference(
          authors: 'Kadafi, M., Parwati, W. D. U., & Hartati, R. M.',
          year: 2022,
          title:
              'Pengaruh Komposisi Media Tanam dan Dosis Pupuk NPK terhadap '
              'Pertumbuhan dan Hasil Tanaman Terong Ungu',
          publication: 'Agroista: Jurnal Agroteknologi, 6(2), 120–125',
          doiOrUrl: 'https://doi.org/10.55180/agi.v6i2.329',
          doi: '10.55180/agi.v6i2.329',
          url: 'https://jurnal.instiperjogja.ac.id/index.php/AGI/article/download/329/291',
          pageOrTable: 'Hlm. 120–123, Tabel 1–2',
          studyCondition: 'Polibag 40×40 cm Tebing Tinggi, var. Mustang F1',
          isPrimaryExperiment: true,
          sourceType: SpaceSourceType.primaryExperiment,
        ),
      ],
    ),
    SpaceCropSpec(
      id: 'terong_ungu_bedengan_yupita_nurshanti_2026',
      cropId: SpaceCropId.terongUngu,
      method: SpaceCultivationMethod.bedengan,
      isRecommended: true,
      overallStatus: SpaceValidationStatus.tervalidasiParsial,
      studyContext: SpaceStudyContext(
        variety: 'Yupita F1',
        location: 'Kabupaten Ogan Komering Ulu, Sumatera Selatan',
        environment: SpaceGrowingEnvironment.openField,
        soilOrSystemNote:
            'Petakan/bedengan lahan terbuka RAK faktorial 3×3 (3 ulangan, '
            'Nov 2025–Jan 2026).',
      ),
      parameterValidation: SpaceParameterValidation(
        spacingStatus: SpaceValidationStatus.tervalidasiLangsung,
        containerStatus: SpaceValidationStatus.belumTervalidasi,
        mediaStatus: SpaceValidationStatus.tervalidasiParsial,
        fertilizerStatus: SpaceValidationStatus.tervalidasiLangsung,
        harvestAgeStatus: SpaceValidationStatus.tervalidasiParsial,
        yieldStatus: SpaceValidationStatus.tervalidasiParsial,
      ),
      rowSpacingCm: 70.0,
      plantSpacingCm: 60.0,
      mediaComposition: 'Tanah lahan percobaan + pupuk kotoran ayam (dosis pukan tidak disebut)',
      fertilizerNote:
          'NPK Mutiara 16:16:16 optimal 200 kg/ha (diuji 100, 200, 300 kg/ha; '
          '300 kg/ha menurunkan bobot buah akibat luxury consumption).',
      yieldRange: SpaceYieldRange(
        minPerPlantGram: 653.43,
        referencePerPlantGram: 1343.46,
        maxPerPlantGram: 1559.68,
        isFullCycle: null,
        validationStatus: SpaceValidationStatus.tervalidasiParsial,
        note:
            'Kombinasi terendah 653,43 g (50×70 + 300 kg/ha), rerata dosis '
            'NPK optimal 200 kg/ha = 1.343,46 g (rerata jarak 60×70 cm = '
            '1.330,60 g), kombinasi tertinggi 1.559,68 g (60×70 + 200 kg/ha, '
            '13,25 buah). Jumlah kali panen tidak dinyatakan.',
        sources: [
          SpaceSourceReference(
            authors: 'Nurshanti, D. F., Aldha, E. W. P., & Yulhasmir',
            year: 2026,
            title:
                'Pengaruh Jarak Tanam dan Dosis Pupuk Anorganik terhadap '
                'Produksi Terong Ungu',
            publication: 'Jurnal Agriculture, 21(1), 84–94',
            doiOrUrl: 'https://jurnal.umb.ac.id/index.php/agriculture/article/download/10982/6458',
            url: 'https://jurnal.umb.ac.id/index.php/agriculture/article/download/10982/6458',
            pageOrTable: 'Tabel 1 hlm. 87, Tabel 2 hlm. 89, Tabel 3 hlm. 91',
            studyCondition: 'Lahan terbuka OKU Sumsel, var. Yupita F1',
            isPrimaryExperiment: true,
            sourceType: SpaceSourceType.primaryExperiment,
          ),
        ],
      ),
      agronomicNote:
          'Jarak tanam diuji 50×70, 60×70 (optimal), dan 70×70 cm. Waktu '
          'keluar bunga 32,67–38,80 HST; umur panen pertama dan jumlah kali '
          'panen tidak dicantumkan.',
      sources: [
        SpaceSourceReference(
          authors: 'Nurshanti, D. F., Aldha, E. W. P., & Yulhasmir',
          year: 2026,
          title:
              'Pengaruh Jarak Tanam dan Dosis Pupuk Anorganik terhadap '
              'Produksi Terong Ungu',
          publication: 'Jurnal Agriculture, 21(1), 84–94',
          doiOrUrl: 'https://jurnal.umb.ac.id/index.php/agriculture/article/download/10982/6458',
          url: 'https://jurnal.umb.ac.id/index.php/agriculture/article/download/10982/6458',
          pageOrTable: 'Hlm. 86–91, Tabel 1–3',
          studyCondition: 'Lahan terbuka OKU Sumsel, var. Yupita F1',
          isPrimaryExperiment: true,
          sourceType: SpaceSourceType.primaryExperiment,
        ),
      ],
    ),
    SpaceCropSpec(
      id: 'terong_ungu_bedengan_laguna_risnawati_2023',
      cropId: SpaceCropId.terongUngu,
      method: SpaceCultivationMethod.bedengan,
      isRecommended: true,
      overallStatus: SpaceValidationStatus.tervalidasiParsial,
      studyContext: SpaceStudyContext(
        variety: 'Laguna F1',
        location: 'Polewali Mandar, Sulawesi Barat',
        environment: SpaceGrowingEnvironment.openField,
        soilOrSystemNote:
            'Bedengan lahan terbuka RAK faktorial 3×3 (3 ulangan, Mei–Sep 2021).',
      ),
      parameterValidation: SpaceParameterValidation(
        spacingStatus: SpaceValidationStatus.tervalidasiLangsung,
        containerStatus: SpaceValidationStatus.belumTervalidasi,
        mediaStatus: SpaceValidationStatus.belumTervalidasi,
        fertilizerStatus: SpaceValidationStatus.tervalidasiLangsung,
        harvestAgeStatus: SpaceValidationStatus.tervalidasiLangsung,
        yieldStatus: SpaceValidationStatus.tervalidasiParsial,
      ),
      rowSpacingCm: 80.0,
      plantSpacingCm: 80.0,
      furrowWidthCm: 50.0,
      fertilizerNote:
          'NPK 12 g/tanaman × 2 kali (14 dan 42 HST) = 24 g/tanaman (diuji '
          'formulasi 20:20:25, 12:12:36, dan 16:10:18; tidak berbeda nyata).',
      transplantingAgeDays: 22,
      harvestStartHst: 70,
      harvestEndHst: 80,
      harvestCount: 4,
      yieldRange: SpaceYieldRange(
        minPerPlantGram: 2072.91,
        maxPerPlantGram: 2315.25,
        isFullCycle: false,
        harvestCount: 4,
        validationStatus: SpaceValidationStatus.tervalidasiParsial,
        note:
            'Panen PARSIAL 4 kali pada 70–80 HST (13,91–16,58 buah/tanaman; '
            'tanpa pemangkasan tertinggi 16,27 buah/tanaman pada Tabel 1). '
            'Catatan audit: Gambar 4 salah cetak label satuan (kg/cm), '
            'sedangkan Metode hlm. 21 menyatakan berat buah per pohon dalam gram.',
        sources: [
          SpaceSourceReference(
            authors: 'Risnawati, Karim, H. A., & Fatman, M.',
            year: 2023,
            title:
                'Respon Pemberian Berbagai Komposisi Pupuk NPK dan Waktu '
                'Pemangkasan yang Berbeda terhadap Pertumbuhan dan Produksi '
                'Tanaman Terong Ungu (Solanum melongena L.)',
            publication: 'Jurnal Agroterpadu, 2(1), 19–24',
            doiOrUrl: 'https://doi.org/10.35329/ja.v2i1.3523',
            doi: '10.35329/ja.v2i1.3523',
            url: 'https://journal.lppm-unasman.ac.id/index.php/agroterpadu/article/download/3523/pdf',
            pageOrTable: 'Hlm. 20–22, Tabel 1 & Gambar 4 hlm. 22',
            studyCondition: 'Bedengan lahan terbuka Polewali Mandar, var. Laguna F1',
            isPrimaryExperiment: true,
            sourceType: SpaceSourceType.primaryExperiment,
          ),
        ],
      ),
      agronomicNote:
          'Lebar bedengan tidak dimasukkan karena teks hlm. 20 memuat indikasi '
          'salah ketik panjang bedeng (110 × 1100 cm untuk 4 tanaman). Jarak '
          'tanam 80 × 80 cm dan parit 50 cm tervalidasi langsung.',
      sources: [
        SpaceSourceReference(
          authors: 'Risnawati, Karim, H. A., & Fatman, M.',
          year: 2023,
          title:
              'Respon Pemberian Berbagai Komposisi Pupuk NPK dan Waktu '
              'Pemangkasan yang Berbeda terhadap Pertumbuhan dan Produksi '
              'Tanaman Terong Ungu (Solanum melongena L.)',
          publication: 'Jurnal Agroterpadu, 2(1), 19–24',
          doiOrUrl: 'https://doi.org/10.35329/ja.v2i1.3523',
          doi: '10.35329/ja.v2i1.3523',
          url: 'https://journal.lppm-unasman.ac.id/index.php/agroterpadu/article/download/3523/pdf',
          pageOrTable: 'Hlm. 20–22, Tabel 1 & Gambar 4',
          studyCondition: 'Bedengan lahan terbuka Polewali Mandar, var. Laguna F1',
          isPrimaryExperiment: true,
          sourceType: SpaceSourceType.primaryExperiment,
        ),
      ],
    ),
    SpaceCropSpec(
      id: 'terong_ungu_rak_tidak_direkomendasikan',
      cropId: SpaceCropId.terongUngu,
      method: SpaceCultivationMethod.rakVertical,
      isRecommended: false,
      overallStatus: SpaceValidationStatus.tidakDirekomendasikan,
      parameterValidation: SpaceParameterValidation(
        spacingStatus: SpaceValidationStatus.tidakDirekomendasikan,
        containerStatus: SpaceValidationStatus.tidakDirekomendasikan,
        mediaStatus: SpaceValidationStatus.tidakDirekomendasikan,
        fertilizerStatus: SpaceValidationStatus.tidakDirekomendasikan,
        harvestAgeStatus: SpaceValidationStatus.tidakDirekomendasikan,
        yieldStatus: SpaceValidationStatus.tidakDirekomendasikan,
      ),
      agronomicNote:
          'Terong ungu tidak direkomendasikan sebagai metode rak bertingkat / '
          'vertical garden standar karena habitus tajuk berkayu lebar dan '
          'kebutuhan ruang perakaran besar.',
    ),

    // =========================================================================
    // 6. KENTANG KONSUMSI (khusus umbi konsumsi, bukan produksi benih G0–G2)
    // =========================================================================
    SpaceCropSpec(
      id: 'kentang_konsumsi_bedengan_atlantik_hamdani_2016',
      cropId: SpaceCropId.kentangKonsumsi,
      method: SpaceCultivationMethod.bedengan,
      isRecommended: true,
      overallStatus: SpaceValidationStatus.tervalidasiLangsung,
      studyContext: SpaceStudyContext(
        variety: 'Atlantik (umbi konsumsi/olahan dari benih G3 30–45 g)',
        location: 'Jatinangor, Sumedang, Jawa Barat',
        altitudeMasl: 685,
        environment: SpaceGrowingEnvironment.openField,
        soilOrSystemNote:
            'Dataran medium Inceptisol dengan mulsa MPHP; diuji naungan '
            '(tanpa/plastik UV/jagung/paranet 45%) dan ZPT.',
      ),
      parameterValidation: SpaceParameterValidation(
        spacingStatus: SpaceValidationStatus.tervalidasiLangsung,
        containerStatus: SpaceValidationStatus.belumTervalidasi,
        mediaStatus: SpaceValidationStatus.tervalidasiLangsung,
        fertilizerStatus: SpaceValidationStatus.tervalidasiLangsung,
        harvestAgeStatus: SpaceValidationStatus.tervalidasiLangsung,
        yieldStatus: SpaceValidationStatus.tervalidasiLangsung,
      ),
      rowSpacingCm: 60.0,
      plantSpacingCm: 40.0,
      bedWidthCm: 120.0,
      bedHeightCm: 30.0,
      rowsPerBed: 2,
      mediaComposition: 'Tanah Inceptisol dataran medium (kedalaman tanam 5–7 cm)',
      mulchType: 'Mulsa plastik hitam perak (MPHP)',
      fertilizerNote:
          'Rekomendasi Balitsa Lembang: pupuk kandang 20 ton/ha + Urea 300 '
          'kg/ha (2×: tanam & 30 HST) + SP-36 150 kg/ha + KCl 100 kg/ha.',
      harvestStartHst: 89,
      harvestEndHst: 89,
      harvestCount: 1,
      yieldRange: SpaceYieldRange(
        minPerPlantGram: 450.8,
        referencePerPlantGram: 608.0,
        maxPerPlantGram: 702.1,
        minTonPerHa: 15.3,
        referenceTonPerHa: 20.2,
        maxTonPerHa: 23.3,
        isFullCycle: true,
        harvestCount: 1,
        validationStatus: SpaceValidationStatus.tervalidasiLangsung,
        note:
            'Satu siklus penuh umbi konsumsi (89 HST) di dataran medium 685 '
            'mdpl (Tabel 4 hlm. 37): tanpa naungan 450,8 g/tan (15,3 t/ha), '
            'plastik UV 608,0 g/tan (20,2 t/ha), paranet 45% 660,0 g/tan '
            '(21,9 t/ha), paclobutrazol 702,1 g/tan (23,3 t/ha).',
        sources: [
          SpaceSourceReference(
            authors: 'Hamdani, J. S., Sumadi, Suriadinata, Y. R., & Martins, L.',
            year: 2016,
            title:
                'Pengaruh Naungan dan Zat Pengatur Tumbuh terhadap Pertumbuhan '
                'dan Hasil Tanaman Kentang Kultivar Atlantik di Dataran Medium',
            publication: 'Jurnal Agronomi Indonesia, 44(1), 33–39',
            doiOrUrl: 'https://doi.org/10.24831/jai.v44i1.12489',
            doi: '10.24831/jai.v44i1.12489',
            url: 'https://journal.ipb.ac.id/jurnalagronomi/article/download/12489/9562',
            pageOrTable: 'Hlm. 34–35, Tabel 4 hlm. 37',
            studyCondition: 'Bedengan MPHP dataran medium 685 mdpl Jatinangor, cv. Atlantik',
            isPrimaryExperiment: true,
            sourceType: SpaceSourceType.primaryExperiment,
          ),
        ],
      ),
      agronomicNote:
          'Bedengan 120 × 400 × 30 cm memuat 20 tanaman/bedeng (2 baris, '
          'jarak tanam 60 × 40 cm). Parit antarbedengan tidak disebut eksplisit.',
      sources: [
        SpaceSourceReference(
          authors: 'Hamdani, J. S., Sumadi, Suriadinata, Y. R., & Martins, L.',
          year: 2016,
          title:
              'Pengaruh Naungan dan Zat Pengatur Tumbuh terhadap Pertumbuhan '
              'dan Hasil Tanaman Kentang Kultivar Atlantik di Dataran Medium',
          publication: 'Jurnal Agronomi Indonesia, 44(1), 33–39',
          doiOrUrl: 'https://doi.org/10.24831/jai.v44i1.12489',
          doi: '10.24831/jai.v44i1.12489',
          url: 'https://journal.ipb.ac.id/jurnalagronomi/article/download/12489/9562',
          pageOrTable: 'Hlm. 34–37, Tabel 4',
          studyCondition: 'Bedengan MPHP dataran medium 685 mdpl Jatinangor, cv. Atlantik',
          isPrimaryExperiment: true,
          sourceType: SpaceSourceType.primaryExperiment,
        ),
      ],
    ),
    SpaceCropSpec(
      id: 'kentang_konsumsi_bedengan_granola_afrilia_2023',
      cropId: SpaceCropId.kentangKonsumsi,
      method: SpaceCultivationMethod.bedengan,
      isRecommended: true,
      overallStatus: SpaceValidationStatus.tervalidasiParsial,
      studyContext: SpaceStudyContext(
        variety: 'Granola-G4 (produksi umbi konsumsi grade XL/A/B/C/D)',
        location: 'Desa Pantan Terong, Bebesen, Kabupaten Aceh Tengah',
        environment: SpaceGrowingEnvironment.openField,
        soilOrSystemNote:
            'Dataran tinggi Gayo; olah tanah 2× sedalam 40 cm; pembumbunan '
            'pada 30 dan 60 HST.',
      ),
      parameterValidation: SpaceParameterValidation(
        spacingStatus: SpaceValidationStatus.tervalidasiLangsung,
        containerStatus: SpaceValidationStatus.belumTervalidasi,
        mediaStatus: SpaceValidationStatus.tervalidasiLangsung,
        fertilizerStatus: SpaceValidationStatus.tervalidasiLangsung,
        harvestAgeStatus: SpaceValidationStatus.belumTervalidasi,
        yieldStatus: SpaceValidationStatus.tervalidasiParsial,
      ),
      rowSpacingCm: 70.0,
      plantSpacingCm: 30.0,
      bedWidthCm: 110.0,
      furrowWidthCm: 50.0,
      bedHeightCm: 30.0,
      mediaComposition: 'Tanah olah gembur dataran tinggi (kedalaman olah 40 cm)',
      fertilizerNote:
          'Pupuk kandang kuda 20 ton/ha (optimal P1) + NPK anorganik diuji '
          '0, 500, 700, 900 kg/ha (optimal 900 kg/ha; rasio N-P-K tidak '
          'disebut eksplisit pada Metode).',
      agronomicNote:
          'Dimensi bedengan (110 × 150 × 30 cm, parit 50 cm), jarak tanam '
          '30 × 70 cm, dosis pupuk, dan jumlah umbi (11,58–15,11 umbi/tanaman) '
          'tervalidasi langsung. Bobot umbi per tanaman pada Tabel 5 hlm. 268 '
          'tidak mencantumkan satuan dan berupa angka transformasi (23,82–32,29) '
          'sehingga yieldRange tetap null.',
      sources: [
        SpaceSourceReference(
          authors: 'Afrilia, S., Nasruddin, Khusrizal, Ismadi, & Wirda, Z.',
          year: 2023,
          title:
              'Penggunaan Pupuk Organik dan Anorganik untuk Meningkatkan '
              'Pertumbuhan dan Hasil Kentang (Solanum tuberosum L.)',
          publication: 'Jurnal Agrium, 20(3), 264–274',
          doiOrUrl: 'https://ojs.unimal.ac.id/agrium/article/download/13182/5416',
          url: 'https://ojs.unimal.ac.id/agrium/article/download/13182/5416',
          pageOrTable: 'Hlm. 265, Tabel 5–7 hlm. 268, 273–274',
          studyCondition: 'Bedengan dataran tinggi Aceh Tengah, var. Granola-G4',
          isPrimaryExperiment: true,
          sourceType: SpaceSourceType.primaryExperiment,
        ),
      ],
    ),
    SpaceCropSpec(
      id: 'kentang_konsumsi_polybag_granola_hidayah_2017',
      cropId: SpaceCropId.kentangKonsumsi,
      method: SpaceCultivationMethod.polybag,
      isRecommended: true,
      overallStatus: SpaceValidationStatus.tervalidasiParsial,
      studyContext: SpaceStudyContext(
        variety: 'Granola (umbi konsumsi)',
        location: 'Desa Bedono, Kecamatan Jambu, Semarang, Jawa Tengah',
        environment: SpaceGrowingEnvironment.openField,
        soilOrSystemNote:
            'Uji polibag vs planterbag vs lahan terbuka (7 ulangan, Jan–Apr '
            '2017); hasil tertekan hujan lebat dan ANOVA tidak berbeda nyata.',
      ),
      parameterValidation: SpaceParameterValidation(
        spacingStatus: SpaceValidationStatus.belumTervalidasi,
        containerStatus: SpaceValidationStatus.belumTervalidasi,
        mediaStatus: SpaceValidationStatus.belumTervalidasi,
        fertilizerStatus: SpaceValidationStatus.belumTervalidasi,
        harvestAgeStatus: SpaceValidationStatus.tervalidasiParsial,
        yieldStatus: SpaceValidationStatus.tervalidasiParsial,
      ),
      harvestStartHst: 77,
      harvestEndHst: 77,
      harvestCount: 1,
      yieldRange: SpaceYieldRange(
        referencePerPlantGram: 228.57,
        isFullCycle: true,
        harvestCount: 1,
        validationStatus: SpaceValidationStatus.tervalidasiParsial,
        note:
            'Rata-rata polibag 228,57 g/tanaman (17,57 umbi; planterbag '
            '207,14 g; lahan 185,71 g; ANOVA ns P>0,05, Tabel 2 hlm. 223). '
            'Ukuran wadah, media, dan dosis pupuk tidak dicantumkan serta '
            'hasil dinilai suboptimal oleh penulis akibat curah hujan tinggi.',
        sources: [
          SpaceSourceReference(
            authors: 'Hidayah, P., Izzati, M., & Parman, S.',
            year: 2017,
            title:
                'Pertumbuhan dan Produksi Tanaman Kentang (Solanum tuberosum '
                'L. var. Granola) pada Sistem Budidaya yang Berbeda',
            publication: 'Buletin Anatomi dan Fisiologi, 2(2), 218–225',
            doiOrUrl: 'https://doi.org/10.14710/baf.2.2.2017.218-225',
            doi: '10.14710/baf.2.2.2017.218-225',
            url: 'https://ejournal2.undip.ac.id/index.php/baf/article/download/1726/1141',
            pageOrTable: 'Hlm. 219–220, Tabel 2 hlm. 223',
            studyCondition: 'Polibag lahan terbuka Semarang, var. Granola',
            isPrimaryExperiment: true,
            sourceType: SpaceSourceType.primaryExperiment,
          ),
        ],
      ),
      agronomicNote:
          'Ukuran polibag (cm/L), komposisi media, jarak antarpolibag, dan '
          'dosis pupuk tidak dicantumkan di sumber sehingga seluruhnya null.',
      sources: [
        SpaceSourceReference(
          authors: 'Hidayah, P., Izzati, M., & Parman, S.',
          year: 2017,
          title:
              'Pertumbuhan dan Produksi Tanaman Kentang (Solanum tuberosum '
              'L. var. Granola) pada Sistem Budidaya yang Berbeda',
          publication: 'Buletin Anatomi dan Fisiologi, 2(2), 218–225',
          doiOrUrl: 'https://doi.org/10.14710/baf.2.2.2017.218-225',
          doi: '10.14710/baf.2.2.2017.218-225',
          url: 'https://ejournal2.undip.ac.id/index.php/baf/article/download/1726/1141',
          pageOrTable: 'Hlm. 219–224, Tabel 2',
          studyCondition: 'Polibag lahan terbuka Semarang, var. Granola',
          isPrimaryExperiment: true,
          sourceType: SpaceSourceType.primaryExperiment,
        ),
      ],
    ),
    SpaceCropSpec(
      id: 'kentang_konsumsi_rak_tidak_direkomendasikan',
      cropId: SpaceCropId.kentangKonsumsi,
      method: SpaceCultivationMethod.rakVertical,
      isRecommended: false,
      overallStatus: SpaceValidationStatus.tidakDirekomendasikan,
      parameterValidation: SpaceParameterValidation(
        spacingStatus: SpaceValidationStatus.tidakDirekomendasikan,
        containerStatus: SpaceValidationStatus.tidakDirekomendasikan,
        mediaStatus: SpaceValidationStatus.tidakDirekomendasikan,
        fertilizerStatus: SpaceValidationStatus.tidakDirekomendasikan,
        harvestAgeStatus: SpaceValidationStatus.tidakDirekomendasikan,
        yieldStatus: SpaceValidationStatus.tidakDirekomendasikan,
      ),
      agronomicNote:
          'Kentang konsumsi tidak direkomendasikan untuk metode rak bertingkat '
          '/ vertical garden karena kebutuhan volume media dalam, pembumbunan, '
          'dan bobot umbi.',
    ),

    // =========================================================================
    // 7. PAPRIKA (khusus greenhouse / screenhouse; bukan standar lahan terbuka)
    // =========================================================================
    SpaceCropSpec(
      id: 'paprika_screenhouse_substrat_supriatna_2021',
      cropId: SpaceCropId.paprika,
      method: SpaceCultivationMethod.greenhouseSubstrat,
      isRecommended: true,
      overallStatus: SpaceValidationStatus.tervalidasiParsial,
      studyContext: SpaceStudyContext(
        variety: 'Paprika (Capsicum annuum var. grossum, kultivar komersial P4S)',
        location: 'P4S Tottal Cantigi Farm, Cikajang, Garut, Jawa Barat',
        environment: SpaceGrowingEnvironment.screenhouse,
        soilOrSystemNote:
            'Observasi lapang komersial screenhouse (bukan uji ANOVA), lantai '
            'mulsa plastik, irigasi tetes, pemeliharaan 2 cabang utama.',
      ),
      parameterValidation: SpaceParameterValidation(
        spacingStatus: SpaceValidationStatus.tervalidasiParsial,
        containerStatus: SpaceValidationStatus.tervalidasiParsial,
        mediaStatus: SpaceValidationStatus.tervalidasiParsial,
        fertilizerStatus: SpaceValidationStatus.tervalidasiParsial,
        harvestAgeStatus: SpaceValidationStatus.tervalidasiParsial,
        yieldStatus: SpaceValidationStatus.tervalidasiParsial,
      ),
      rowSpacingCm: 70.0,
      plantSpacingCm: 40.0,
      containerSizeLabel: 'Polibag diameter 30 cm',
      containerLengthCm: 30.0,
      containerWidthCm: 30.0,
      plantsPerContainer: 2,
      mediaComposition: 'Arang sekam',
      mulchType: 'Plastik mulsa (pelapis lantai screenhouse)',
      fertilizerNote:
          'Fertigasi AB Mix (5 L pekatan A + 5 L pekatan B dalam 1.000 L air), '
          'irigasi tetes 5 × 200 mL = ±1.000 mL/polibag/hari (nilai EC/ppm '
          'tidak dicantumkan).',
      transplantingAgeDays: 45,
      harvestStartHst: 56,
      harvestEndHst: 75,
      yieldRange: SpaceYieldRange(
        minPerPlantGram: 2500.0,
        isFullCycle: null,
        isLowerBoundOnly: true,
        validationStatus: SpaceValidationStatus.tervalidasiParsial,
        note:
            'Laporan observasi komersial P4S menyebut "paling sedikit 2,5 kg '
            'buah paprika dalam 1 pohon" (hlm. 1554), bukan hasil percobaan '
            'statistik dan tidak diubah menjadi rentang min–referensi–maks.',
        sources: [
          SpaceSourceReference(
            authors: 'Supriatna, J., & Azzahra, I. D.',
            year: 2021,
            title:
                'Budidaya Tanaman Paprika (Capsicum annum var. Grossum) secara '
                'Hidroponik dengan Sistem Irigasi Tetes di P4S Tottal Cantigi Farm',
            publication: 'Community Empowerment, 6(8), 1545–1556',
            doiOrUrl: 'https://doi.org/10.31603/ce.5214',
            doi: '10.31603/ce.5214',
            url: 'https://journal.unimma.ac.id/ce/article/download/5214/2657/18472',
            pageOrTable: 'Hlm. 1547–1555',
            studyCondition:
                'Observasi lapang screenhouse hidroponik substrat Cikajang, Garut',
            isPrimaryExperiment: false,
            sourceType: SpaceSourceType.fieldObservation,
          ),
        ],
      ),
      agronomicNote:
          'Jarak antarpolibag 40 × 70 cm (sistem double row, 2 tanaman per '
          'polibag diameter 30 cm). Panen hijau 8–10 MST (~56–70 HST) dan '
          'panen warna 10–12 MST (~75 HST). Khusus greenhouse/screenhouse, '
          'bukan standar lahan terbuka.',
      sources: [
        SpaceSourceReference(
          authors: 'Supriatna, J., & Azzahra, I. D.',
          year: 2021,
          title:
              'Budidaya Tanaman Paprika (Capsicum annum var. Grossum) secara '
              'Hidroponik dengan Sistem Irigasi Tetes di P4S Tottal Cantigi Farm',
          publication: 'Community Empowerment, 6(8), 1545–1556',
          doiOrUrl: 'https://doi.org/10.31603/ce.5214',
          doi: '10.31603/ce.5214',
          url: 'https://journal.unimma.ac.id/ce/article/download/5214/2657/18472',
          pageOrTable: 'Hlm. 1547–1555',
          studyCondition:
              'Observasi lapang screenhouse hidroponik substrat Cikajang, Garut',
          isPrimaryExperiment: false,
          sourceType: SpaceSourceType.fieldObservation,
        ),
      ],
    ),
    SpaceCropSpec(
      id: 'paprika_greenhouse_substrat_ramadhan_2025',
      cropId: SpaceCropId.paprika,
      method: SpaceCultivationMethod.greenhouseSubstrat,
      isRecommended: true,
      overallStatus: SpaceValidationStatus.tervalidasiParsial,
      studyContext: SpaceStudyContext(
        variety: 'Cardinal',
        location: 'P4S Kurnia Abadi, Desa Pasirlangu, Cisarua, Bandung Barat',
        altitudeMasl: 1106,
        environment: SpaceGrowingEnvironment.greenhouse,
        soilOrSystemNote:
            'Survei lapang greenhouse plastik UV tinggi 7 m atap uneven span, '
            'suhu 19–28 °C, luas 1.000 m² populasi ~4.000 pohon (~4 tan/m²).',
      ),
      parameterValidation: SpaceParameterValidation(
        spacingStatus: SpaceValidationStatus.belumTervalidasi,
        containerStatus: SpaceValidationStatus.belumTervalidasi,
        mediaStatus: SpaceValidationStatus.tervalidasiParsial,
        fertilizerStatus: SpaceValidationStatus.tervalidasiParsial,
        harvestAgeStatus: SpaceValidationStatus.belumTervalidasi,
        yieldStatus: SpaceValidationStatus.belumTervalidasi,
      ),
      mediaComposition: 'Arang sekam + cocopeat (rasio campuran tidak dicantumkan)',
      mulchType: 'Mulsa plastik hitam perak (lantai greenhouse)',
      fertilizerNote:
          'Praktik survei P4S: AB Mix 800 ppm (semai) → 1.200 ppm (pindah '
          'tanam) → 2.400 ppm (matang), siram manual 500 mL/polibag/hari '
          '(dilaporkan tidak optimal/defisiensi). Kutipan sekunder SOP Balitsa '
          'di artikel: EC 1,7–2,1 mS/cm dan volume 600–1.500 mL/tanaman/hari.',
      agronomicNote:
          'Mengonfirmasi budidaya sentra paprika Indonesia dilakukan 100% di '
          'dalam greenhouse/naungan plastik UV. Tidak menyajikan ukuran '
          'polibag maupun hasil panen per tanaman (hanya standar grading '
          'Grade A 250–300 g/buah).',
      sources: [
        SpaceSourceReference(
          authors: 'Ramadhan, F. R., Qurrohman, B. F. T., & Muhammad, I.',
          year: 2025,
          title:
              'Pengaplikasian Nutrisi AB Mix pada Budidaya Tanaman Paprika '
              '(Capsicum annuum var. Grossum) secara Hidroponik di P4S Kurnia Abadi',
          publication: 'Gunung Djati Conference Series, Vol. 48, 123–131',
          doiOrUrl: 'https://conferences.uinsgd.ac.id/index.php/gdcs/article/download/2584/1764',
          url: 'https://conferences.uinsgd.ac.id/index.php/gdcs/article/download/2584/1764',
          pageOrTable: 'Hlm. 125–129',
          studyCondition: 'Survei greenhouse P4S Kurnia Abadi 1.106 mdpl, var. Cardinal',
          isPrimaryExperiment: false,
          sourceType: SpaceSourceType.fieldObservation,
        ),
        SpaceSourceReference(
          authors: 'Wulandari, A., Qurrohman, B. F. T., & Muhammad, I.',
          year: 2025,
          title:
              'Penggunaan Naungan terhadap Budidaya Tanaman Paprika (Capsicum '
              'annuum var. Cardinal) di P4S Kurnia Abadi',
          publication: 'Gunung Djati Conference Series, Vol. 48, 30–38',
          doiOrUrl: 'https://conferences.uinsgd.ac.id/index.php/gdcs/article/download/2571/1744',
          url: 'https://conferences.uinsgd.ac.id/index.php/gdcs/article/download/2571/1744',
          pageOrTable: 'Hlm. 32–36',
          studyCondition: 'Studi kasus greenhouse plastik UV P4S Kurnia Abadi 1.106 mdpl',
          isPrimaryExperiment: false,
          sourceType: SpaceSourceType.fieldObservation,
        ),
      ],
    ),
  ];

  /// Mencari spesifikasi agronomi pertama berdasarkan [cropId] dan [method].
  ///
  /// Dipertahankan untuk kompatibilitas mundur dengan kode yang sudah ada.
  /// Mengembalikan `null` apabila kombinasi belum tersedia di katalog.
  static SpaceCropSpec? findSpec(
    SpaceCropId cropId,
    SpaceCultivationMethod method,
  ) {
    for (final spec in specs) {
      if (spec.cropId == cropId && spec.method == method) {
        return spec;
      }
    }
    return null;
  }

  /// Mengambil seluruh spesifikasi studi untuk kombinasi [cropId] dan [method].
  static List<SpaceCropSpec> findSpecs(
    SpaceCropId cropId,
    SpaceCultivationMethod method,
  ) {
    return specs
        .where((spec) => spec.cropId == cropId && spec.method == method)
        .toList(growable: false);
  }

  /// Mengambil seluruh spesifikasi yang terdaftar untuk [cropId].
  static List<SpaceCropSpec> specsForCrop(SpaceCropId cropId) {
    return specs.where((spec) => spec.cropId == cropId).toList(growable: false);
  }

  /// Mencari spesifikasi berdasarkan pengenal unik [id].
  static SpaceCropSpec? findById(String id) {
    for (final spec in specs) {
      if (spec.id == id) return spec;
    }
    return null;
  }

  /// Memfilter spesifikasi untuk kombinasi [cropId] dan [method] berdasarkan
  /// lingkungan tumbuh [environment].
  ///
  /// Jika [recommendedOnly] bernilai `true`, entri dengan `isRecommended == false`
  /// atau kombinasi yang dibatasi kebijakan katalog tidak dikembalikan.
  static List<SpaceCropSpec> findSpecsByEnvironment(
    SpaceCropId cropId,
    SpaceCultivationMethod method,
    SpaceGrowingEnvironment environment, {
    bool recommendedOnly = false,
  }) {
    if (recommendedOnly &&
        _isRestrictedByCentralPolicy(
          cropId,
          method,
          environment: environment,
        )) {
      return const [];
    }

    return specs
        .where(
          (spec) =>
              spec.cropId == cropId &&
              spec.method == method &&
              spec.studyContext?.environment == environment &&
              (!recommendedOnly || _isRecommendedSpec(spec)),
        )
        .toList(growable: false);
  }

  /// Mengambil spesifikasi yang direkomendasikan saja untuk kombinasi [cropId]
  /// dan [method], opsional difilter menurut lingkungan tumbuh [environment].
  ///
  /// Tidak pernah mengembalikan entri dengan `isRecommended == false` maupun
  /// kombinasi yang dibatasi kebijakan agronomi terpusat.
  static List<SpaceCropSpec> findRecommendedSpecs(
    SpaceCropId cropId,
    SpaceCultivationMethod method, {
    SpaceGrowingEnvironment? environment,
  }) {
    if (_isRestrictedByCentralPolicy(
      cropId,
      method,
      environment: environment,
    )) {
      return const [];
    }

    return specs
        .where(
          (spec) =>
              spec.cropId == cropId &&
              spec.method == method &&
              _isRecommendedSpec(spec) &&
              (environment == null ||
                  spec.studyContext?.environment == environment),
        )
        .toList(growable: false);
  }

  /// Mengambil seluruh spesifikasi yang direkomendasikan untuk komoditas [cropId],
  /// opsional difilter menurut lingkungan tumbuh [environment].
  static List<SpaceCropSpec> recommendedSpecsForCrop(
    SpaceCropId cropId, {
    SpaceGrowingEnvironment? environment,
  }) {
    return specs
        .where(
          (spec) =>
              spec.cropId == cropId &&
              _isRecommendedSpec(spec) &&
              !_isRestrictedByCentralPolicy(
                spec.cropId,
                spec.method,
                environment: environment ?? spec.studyContext?.environment,
              ) &&
              (environment == null ||
                  spec.studyContext?.environment == environment),
        )
        .toList(growable: false);
  }

  /// Mengembalikan daftar lingkungan tumbuh unik (selain `unspecified`) yang
  /// tersedia di katalog untuk kombinasi [cropId] dan [method].
  static List<SpaceGrowingEnvironment> availableEnvironments(
    SpaceCropId cropId,
    SpaceCultivationMethod method, {
    bool recommendedOnly = true,
  }) {
    final sourceSpecs = recommendedOnly
        ? findRecommendedSpecs(cropId, method)
        : findSpecs(cropId, method);

    final environments = <SpaceGrowingEnvironment>[];
    for (final spec in sourceSpecs) {
      final env = spec.studyContext?.environment;
      if (env != null &&
          env != SpaceGrowingEnvironment.unspecified &&
          !environments.contains(env)) {
        environments.add(env);
      }
    }
    return List.unmodifiable(environments);
  }

  /// Mengembalikan daftar metode budidaya yang dapat direkomendasikan untuk
  /// [cropId], opsional difilter berdasarkan [environment].
  static List<SpaceCultivationMethod> recommendedMethodsForCrop(
    SpaceCropId cropId, {
    SpaceGrowingEnvironment? environment,
  }) {
    return availableMethods
        .where(
          (method) => evaluateMethodPolicy(
            cropId,
            method,
            environment: environment,
          ).canBeRecommended,
        )
        .toList(growable: false);
  }

  /// Mengevaluasi kelayakan dan kebijakan agronomi secara terpusat untuk
  /// kombinasi [cropId] dan [method], opsional terhadap [environment].
  ///
  /// Membedakan secara tegas antara:
  /// - [SpaceMethodPolicyStatus.recommended]
  /// - [SpaceMethodPolicyStatus.requiresSpecificEnvironment]
  /// - [SpaceMethodPolicyStatus.notRecommended]
  /// - [SpaceMethodPolicyStatus.insufficientData]
  static SpaceMethodPolicyResult evaluateMethodPolicy(
    SpaceCropId cropId,
    SpaceCultivationMethod method, {
    SpaceGrowingEnvironment? environment,
  }) {
    // 1. Evaluasi entri pembatasan eksplisit pada katalog (mis. terong & kentang pada rakVertical).
    final restrictedEntry = _findRestrictedEntry(cropId, method);
    if (restrictedEntry != null) {
      return SpaceMethodPolicyResult(
        cropId: cropId,
        method: method,
        requestedEnvironment: environment,
        status: SpaceMethodPolicyStatus.notRecommended,
        reason: restrictedEntry.agronomicNote?.trim().isNotEmpty == true
            ? restrictedEntry.agronomicNote!.trim()
            : '${cropId.displayName} tidak direkomendasikan untuk metode '
                '${method.displayName}.',
        restrictedSpecId: restrictedEntry.id,
      );
    }

    // 2. Evaluasi kebijakan terpusat Paprika (khusus greenhouseSubstrat & lingkungan terlindungi).
    if (cropId == SpaceCropId.paprika) {
      const paprikaEnvironments = <SpaceGrowingEnvironment>[
        SpaceGrowingEnvironment.screenhouse,
        SpaceGrowingEnvironment.greenhouse,
      ];

      if (method != SpaceCultivationMethod.greenhouseSubstrat) {
        return SpaceMethodPolicyResult(
          cropId: cropId,
          method: method,
          requestedEnvironment: environment,
          status: SpaceMethodPolicyStatus.notRecommended,
          requiredEnvironments: paprikaEnvironments,
          reason:
              'Paprika tidak direkomendasikan untuk metode ${method.displayName}; '
              'berdasarkan audit agronomi, budidaya paprika hanya direkomendasikan '
              'melalui ${SpaceCultivationMethod.greenhouseSubstrat.displayName} '
              'di lingkungan rumah kasa (screenhouse) atau greenhouse.',
        );
      }

      if (environment == SpaceGrowingEnvironment.openField) {
        return SpaceMethodPolicyResult(
          cropId: cropId,
          method: method,
          requestedEnvironment: environment,
          status: SpaceMethodPolicyStatus.notRecommended,
          requiredEnvironments: paprikaEnvironments,
          reason:
              'Paprika tidak direkomendasikan pada lahan terbuka; budidaya paprika '
              'memerlukan naungan rumah kasa (screenhouse) atau greenhouse.',
        );
      }
    }

    // 3. Kumpulkan seluruh spesifikasi yang direkomendasikan untuk kombinasi (cropId, method).
    final allRecommended = findRecommendedSpecs(cropId, method);
    if (allRecommended.isEmpty) {
      return SpaceMethodPolicyResult(
        cropId: cropId,
        method: method,
        requestedEnvironment: environment,
        status: SpaceMethodPolicyStatus.insufficientData,
        reason:
            'Kombinasi ${cropId.displayName} dengan metode ${method.displayName} '
            'belum memiliki data agronomi teraudit yang memadai di katalog. '
            'Status ini tidak menyimpulkan bahwa metode tersebut pasti tidak layak.',
      );
    }

    // 4. Analisis konteks lingkungan tumbuh dari spesifikasi yang tersedia.
    final availableEnvs = availableEnvironments(
      cropId,
      method,
      recommendedOnly: true,
    );
    final hasOpenFieldEvidence = availableEnvs.contains(
      SpaceGrowingEnvironment.openField,
    );
    final protectedOnly = !hasOpenFieldEvidence && availableEnvs.isNotEmpty;

    if (environment != null) {
      final matchedByEnv = findRecommendedSpecs(
        cropId,
        method,
        environment: environment,
      );

      if (matchedByEnv.isNotEmpty) {
        final envLabel = environment.displayName;
        return SpaceMethodPolicyResult(
          cropId: cropId,
          method: method,
          requestedEnvironment: environment,
          status: SpaceMethodPolicyStatus.recommended,
          requiredEnvironments: protectedOnly ? availableEnvs : const [],
          matchingSpecs: matchedByEnv,
          reason: protectedOnly
              ? '${cropId.displayName} dengan metode ${method.displayName} '
                  'didukung spesifikasi teraudit untuk lingkungan $envLabel.'
              : '${cropId.displayName} dengan metode ${method.displayName} '
                  'direkomendasikan pada lingkungan $envLabel.',
        );
      }

      final availableEnvLabels =
          availableEnvs.map((env) => env.displayName).join(' / ');
      final extraOpenFieldNote = cropId == SpaceCropId.cabaiRawit &&
              method == SpaceCultivationMethod.polybag &&
              environment == SpaceGrowingEnvironment.openField
          ? ' Data polibag cabai rawit saat ini berasal dari penelitian rumah kasa '
              '(screenhouse) sehingga tidak dapat dijadikan bukti budidaya polibag '
              'lahan terbuka.'
          : '';

      return SpaceMethodPolicyResult(
        cropId: cropId,
        method: method,
        requestedEnvironment: environment,
        status: SpaceMethodPolicyStatus.insufficientData,
        requiredEnvironments: protectedOnly ? availableEnvs : const [],
        reason:
            'Belum tersedia data agronomi teraudit untuk ${cropId.displayName} '
            'dengan metode ${method.displayName} pada lingkungan '
            '${environment.displayName}.'
            '${availableEnvLabels.isNotEmpty ? ' Data teraudit saat ini tersedia untuk lingkungan: $availableEnvLabels.' : ''}'
            '$extraOpenFieldNote Status ini tidak menyimpulkan bahwa kombinasi '
            'tersebut pasti tidak layak.',
      );
    }

    if (protectedOnly) {
      final envLabels = availableEnvs.map((env) => env.displayName).join(' atau ');
      final specificNote = cropId == SpaceCropId.cabaiRawit &&
              method == SpaceCultivationMethod.polybag
          ? 'Bukti agronomi polibag ${cropId.displayName} di katalog saat ini '
              'hanya berasal dari penelitian $envLabels dan bukan bukti budidaya '
              'polibag lahan terbuka.'
          : '${cropId.displayName} dengan metode ${method.displayName} '
              'memerlukan lingkungan tumbuh tertentu ($envLabels) sesuai '
              'konteks data teraudit.';

      return SpaceMethodPolicyResult(
        cropId: cropId,
        method: method,
        status: SpaceMethodPolicyStatus.requiresSpecificEnvironment,
        requiredEnvironments: availableEnvs,
        matchingSpecs: allRecommended,
        reason: specificNote,
      );
    }

    return SpaceMethodPolicyResult(
      cropId: cropId,
      method: method,
      status: SpaceMethodPolicyStatus.recommended,
      matchingSpecs: allRecommended,
      reason:
          '${cropId.displayName} dengan metode ${method.displayName} '
          'direkomendasikan dan memiliki ${allRecommended.length} spesifikasi '
          'teraudit di katalog.',
    );
  }

  static bool _isRecommendedSpec(SpaceCropSpec spec) {
    return spec.isRecommended &&
        spec.overallStatus != SpaceValidationStatus.tidakDirekomendasikan;
  }

  static SpaceCropSpec? _findRestrictedEntry(
    SpaceCropId cropId,
    SpaceCultivationMethod method,
  ) {
    for (final spec in specs) {
      if (spec.cropId == cropId &&
          spec.method == method &&
          (!spec.isRecommended ||
              spec.overallStatus == SpaceValidationStatus.tidakDirekomendasikan)) {
        return spec;
      }
    }
    return null;
  }

  static bool _isRestrictedByCentralPolicy(
    SpaceCropId cropId,
    SpaceCultivationMethod method, {
    SpaceGrowingEnvironment? environment,
  }) {
    if (_findRestrictedEntry(cropId, method) != null) {
      return true;
    }
    if (cropId == SpaceCropId.paprika) {
      if (method != SpaceCultivationMethod.greenhouseSubstrat) {
        return true;
      }
      if (environment == SpaceGrowingEnvironment.openField) {
        return true;
      }
    }
    return false;
  }
}

/// Status kebijakan kelayakan metode budidaya pada katalog SOLASPACE.
enum SpaceMethodPolicyStatus {
  /// Metode direkomendasikan dan memiliki spesifikasi teraudit yang cocok.
  recommended,

  /// Metode didukung spesifikasi teraudit, tetapi hanya berlaku pada lingkungan tumbuh tertentu.
  requiresSpecificEnvironment,

  /// Metode belum memiliki data agronomi teraudit yang memadai (bukan berarti pasti tidak layak).
  insufficientData,

  /// Metode secara eksplisit tidak direkomendasikan oleh kebijakan agronomi.
  notRecommended;

  /// Label tampilan status kebijakan dalam bahasa Indonesia.
  String get label {
    switch (this) {
      case SpaceMethodPolicyStatus.recommended:
        return 'DIREKOMENDASIKAN';
      case SpaceMethodPolicyStatus.requiresSpecificEnvironment:
        return 'MEMERLUKAN LINGKUNGAN TERTENTU';
      case SpaceMethodPolicyStatus.insufficientData:
        return 'DATA AGRONOMI BELUM MEMADAI';
      case SpaceMethodPolicyStatus.notRecommended:
        return 'TIDAK DIREKOMENDASIKAN';
    }
  }
}

/// Hasil evaluasi kebijakan terpusat untuk kombinasi komoditas, metode, dan lingkungan tumbuh.
class SpaceMethodPolicyResult {
  final SpaceCropId cropId;
  final SpaceCultivationMethod method;
  final SpaceGrowingEnvironment? requestedEnvironment;
  final SpaceMethodPolicyStatus status;
  final String reason;
  final List<SpaceGrowingEnvironment> requiredEnvironments;
  final List<SpaceCropSpec> matchingSpecs;
  final String? restrictedSpecId;

  const SpaceMethodPolicyResult({
    required this.cropId,
    required this.method,
    this.requestedEnvironment,
    required this.status,
    required this.reason,
    this.requiredEnvironments = const [],
    this.matchingSpecs = const [],
    this.restrictedSpecId,
  });

  bool get isRecommended => status == SpaceMethodPolicyStatus.recommended;

  bool get requiresSpecificEnvironment =>
      status == SpaceMethodPolicyStatus.requiresSpecificEnvironment;

  bool get hasInsufficientData =>
      status == SpaceMethodPolicyStatus.insufficientData;

  bool get isNotRecommended =>
      status == SpaceMethodPolicyStatus.notRecommended;

  /// Mengembalikan `true` jika metode dapat dipakai sebagai rekomendasi katalog
  /// (baik langsung maupun dengan syarat lingkungan tumbuh tertentu).
  bool get canBeRecommended => isRecommended || requiresSpecificEnvironment;
}
