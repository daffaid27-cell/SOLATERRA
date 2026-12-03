import 'package:solaterra/features/solasoil/models/soil_input.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';

/// Status verifikasi keterlacakan pustaka agronomi tanah.
enum SoilReferenceVerificationStatus {
  terverifikasi('Terverifikasi'),
  terverifikasiSebagian('Terverifikasi Sebagian'),
  belumTerverifikasi('Belum Terverifikasi');

  final String label;

  const SoilReferenceVerificationStatus(this.label);
}

/// Klasifikasi dasar bukti pada setiap parameter evaluasi tanah SOLASOIL.
enum SoilParameterEvidenceLevel {
  berbasisLiteratur('Berbasis Literatur'),
  adaptasiHeuristik('Adaptasi Heuristik'),
  belumTerverifikasi('Belum Terverifikasi');

  final String label;

  const SoilParameterEvidenceLevel(this.label);
}

/// Metadata sumber rujukan ilmiah atau panduan resmi agronomi tanah.
class SoilAgronomyReference {
  final String authors;
  final String? year;
  final String sourceTitle;
  final String publisher;
  final String? sectionOrPage;
  final String? urlOrDoi;
  final SoilReferenceVerificationStatus verificationStatus;
  final String verificationNote;
  final String keyBasis;

  const SoilAgronomyReference({
    required this.authors,
    this.year,
    required this.sourceTitle,
    required this.publisher,
    this.sectionOrPage,
    this.urlOrDoi,
    required this.verificationStatus,
    required this.verificationNote,
    required this.keyBasis,
  });
}

/// Ambang pH tanah berbasis sumber untuk satu komoditas Solanaceae.
class SoilPhThreshold {
  final double optimalMin;
  final double optimalMax;

  /// Batas bawah atau atas tambahan dari literatur bila disebutkan secara
  /// eksplisit (misalnya batas risiko defisiensi Ca atau rentang toleransi).
  final double? literatureCautionLow;
  final double? literatureTolerableMax;
  final SoilReferenceVerificationStatus verificationStatus;
  final String basisNote;

  const SoilPhThreshold({
    required this.optimalMin,
    required this.optimalMax,
    this.literatureCautionLow,
    this.literatureTolerableMax,
    required this.verificationStatus,
    required this.basisNote,
  });
}

/// Panduan kelembapan tanah yang memisahkan syarat kualitatif kapasitas lapang
/// dari pembacaan persentase alat ukur.
///
/// Kelas ini sengaja **tidak** menyalin kelembapan udara (RH) sebagai ambang
/// kelembapan tanah dan **tidak** mengarang batas numerik persen (%) ketika
/// sumber primer hanya menyatakan kondisi kapasitas lapang atau fraksi deplesi.
class SoilMoistureGuidance {
  final double? verifiedOptimalMinPercent;
  final double? verifiedOptimalMaxPercent;
  final SoilParameterEvidenceLevel evidenceLevel;
  final String qualitativeLiteratureNote;
  final String measurementCautionNote;

  const SoilMoistureGuidance({
    this.verifiedOptimalMinPercent,
    this.verifiedOptimalMaxPercent,
    required this.evidenceLevel,
    required this.qualitativeLiteratureNote,
    required this.measurementCautionNote,
  });

  bool get hasVerifiedPercentRange =>
      verifiedOptimalMinPercent != null && verifiedOptimalMaxPercent != null;
}

/// Panduan tekstur tanah yang memisahkan deskripsi literatur (misalnya *loam*,
/// *sandy loam*, hindari *heavy clay*) dari pemetaan heuristik ke 6 kategori UI.
class SoilTextureGuidance {
  final List<SoilTexture> literatureAlignedTextures;
  final List<SoilTexture> conditionalTextures;
  final List<SoilTexture> limitingTextures;
  final SoilParameterEvidenceLevel evidenceLevel;
  final String literatureTextureNote;
  final String heuristicMappingNote;

  const SoilTextureGuidance({
    required this.literatureAlignedTextures,
    required this.conditionalTextures,
    required this.limitingTextures,
    required this.evidenceLevel,
    required this.literatureTextureNote,
    required this.heuristicMappingNote,
  });
}

/// Katalog aturan agronomi tanah deterministik untuk satu komoditas [SpaceCropId].
class CropSoilRule {
  final SpaceCropId cropId;
  final SoilPhThreshold phThreshold;
  final SoilMoistureGuidance moistureGuidance;
  final SoilTextureGuidance textureGuidance;
  final String soilProfileNote;
  final String literatureThresholdNote;
  final String heuristicAndUnverifiedNote;
  final List<SoilAgronomyReference> references;

  const CropSoilRule({
    required this.cropId,
    required this.phThreshold,
    required this.moistureGuidance,
    required this.textureGuidance,
    required this.soilProfileNote,
    required this.literatureThresholdNote,
    required this.heuristicAndUnverifiedNote,
    required this.references,
  });
}

/// Katalog aturan kesesuaian tanah untuk seluruh 7 komoditas Solanaceae SOLATERRA.
///
/// Prinsip penyusunan:
/// 1. Ambang pH tanah merujuk langsung ke publikasi WorldVeg (AVRDC), FAO,
///    Balitsa, dan BPTP Kementan RI.
/// 2. Kelembapan udara (RH) tidak pernah dipakai sebagai ambang kelembapan tanah.
/// 3. Parameter yang belum memiliki ambang persen (%) universal terverifikasi
///    pada literatur primer ditandai secara jujur sebagai [SoilParameterEvidenceLevel.belumTerverifikasi]
///    atau [SoilParameterEvidenceLevel.adaptasiHeuristik].
class SoilAgronomyRules {
  SoilAgronomyRules._();

  static const String _sharedMoistureCautionNote =
      'Persentase (%) pada alat ukur kelembapan tanah rumahan bergantung pada jenis sensor (volumetrik VWC vs skala resistansi relatif) dan tekstur tanah. Ambang numerik persen kelembapan tanah belum terverifikasi secara universal dan tidak boleh disamakan dengan kelembapan udara (RH).';

  static const SoilAgronomyReference _avrdcChili = SoilAgronomyReference(
    authors:
        'Berke, T., Black, L.L., Talekar, N.S., Wang, J.F., Gniffke, P., Green, S.K., Wang, T.C., & Morris, R.',
    year: '2005',
    sourceTitle:
        'Suggested Cultural Practices for Chili Pepper (International Cooperators\' Guide, AVRDC Pub. #05-620)',
    publisher: 'World Vegetable Center (AVRDC)',
    sectionOrPage: 'Bagian Climate & Soil Requirements',
    urlOrDoi: 'https://worldveg.tind.io/record/39488',
    verificationStatus: SoilReferenceVerificationStatus.terverifikasi,
    verificationNote:
        'Rentang pH tanah 5,5–6,8, kesesuaian tanah loam/silt loam berdrainase baik, serta larangan tanah berat/jenuh air terverifikasi dari panduan AVRDC; tidak mencantumkan ambang persen (%) kelembapan tanah meter.',
    keyBasis:
        'Acuan primer pH tanah 5,5–6,8 dan sifat fisik tanah berdrainase baik untuk cabai (Capsicum spp.).',
  );

  static const SoilAgronomyReference _balitsaCabai = SoilAgronomyReference(
    authors: 'Sumarni, N., & Muharam, A.',
    year: '2005',
    sourceTitle:
        'Budidaya Tanaman Cabai Merah (Panduan Teknis PTT Cabai Merah No. 2, ISBN 979-8304-40-3)',
    publisher:
        'Balai Penelitian Tanaman Sayuran (Balitsa), Badan Litbang Pertanian, Lembang',
    sectionOrPage:
        'Bagian syarat tumbuh, pengolahan tanah, & pengelolaan air (halaman primer belum diperiksa langsung pada PDF)',
    verificationStatus: SoilReferenceVerificationStatus.terverifikasiSebagian,
    verificationNote:
        'Identitas pustaka, anjuran pH optimal 6,0–6,8 dengan pengapuran dolomit bila <5,5, serta kebutuhan kelembapan tanah kondisi kapasitas lapang (lembap tidak tergenang) terverifikasi; nomor halaman spesifik belum diperiksa dari PDF primer.',
    keyBasis:
        'Acuan budidaya cabai merah di Indonesia untuk manajemen pH, pengapuran dolomit, dan kelembapan tanah kapasitas lapang.',
  );

  static const SoilAgronomyReference _avrdcTomato = SoilAgronomyReference(
    authors: 'Hanson, P., Chen, J.T., Kuo, C.G., Morris, R., & Opeña, R.T.',
    year: '2000',
    sourceTitle:
        'Suggested Cultural Practices for Tomato (International Cooperators\' Guide, AVRDC Pub. #00-508)',
    publisher: 'World Vegetable Center (AVRDC), Shanhua, Tainan',
    sectionOrPage: '8 hlm.; bagian Climate & Soil Requirements',
    urlOrDoi: 'https://worldveg.tind.io/record/39591',
    verificationStatus: SoilReferenceVerificationStatus.terverifikasi,
    verificationNote:
        'Rentang pH tanah tomat 6,0–7,0 dan syarat tanah berdrainase baik (sensitif genangan) terverifikasi; tidak membedakan pH khusus tipe determinate vs indeterminate.',
    keyBasis:
        'Acuan primer pH tanah dan drainase untuk Solanum lycopersicum di iklim tropis.',
  );

  static const SoilAgronomyReference _faoTomatoSoil = SoilAgronomyReference(
    authors: 'Food and Agriculture Organization of the United Nations (FAO)',
    year: '1979',
    sourceTitle:
        'Yield Response to Water (FAO Irrigation and Drainage Paper No. 33) & FAO Crop/Soil Guidelines: Tomato',
    publisher: 'Food and Agriculture Organization of the United Nations (FAO)',
    sectionOrPage: 'Tomato Soil & Water Requirements',
    urlOrDoi:
        'https://www.fao.org/land-water/databases-and-software/crop-information/tomato/en/',
    verificationStatus: SoilReferenceVerificationStatus.terverifikasi,
    verificationNote:
        'Kesesuaian tekstur sandy loam/loam/silt loam yang dalam dan berdrainase baik, pH optimal 6,0–6,8, serta hambatan ketersediaan fosfor pada pH <5,0 terverifikasi.',
    keyBasis:
        'Acuan FAO untuk tekstur tanah ringan–sedang, pH 6,0–6,8, dan manajemen air stabil pada tomat.',
  );

  static const SoilAgronomyReference _avrdcEggplant = SoilAgronomyReference(
    authors: 'Chen, N.-C., Kalb, T.J., Talekar, N.S., Wang, J.-F., & Ma, C.-H.',
    year: '2002',
    sourceTitle:
        'Suggested Cultural Practices for Eggplant (International Cooperators\' Guide)',
    publisher: 'World Vegetable Center (AVRDC)',
    sectionOrPage: 'Bagian Climate & Soil Requirements',
    urlOrDoi: 'https://worldveg.tind.io/record/39458/',
    verificationStatus: SoilReferenceVerificationStatus.terverifikasi,
    verificationNote:
        'Rentang pH tanah 5,5–6,8, kecocokan tanah dalam-subur-berdrainase baik (sandy loam untuk hasil awal), serta larangan tanah liat berat/tergenang terverifikasi.',
    keyBasis:
        'Acuan primer pH tanah 5,5–6,8 dan tekstur tanah untuk Solanum melongena.',
  );

  static const SoilAgronomyReference _faoPotatoSoil = SoilAgronomyReference(
    authors: 'Food and Agriculture Organization of the United Nations (FAO)',
    year: '2008',
    sourceTitle:
        'FAO Crop Information: Potato & International Year of the Potato — Soil Requirements',
    publisher: 'Food and Agriculture Organization of the United Nations (FAO)',
    sectionOrPage: 'Potato Soil pH, Texture & Water Management',
    urlOrDoi:
        'https://www.fao.org/land-water/databases-and-software/crop-information/potato/en/',
    verificationStatus: SoilReferenceVerificationStatus.terverifikasi,
    verificationNote:
        'Rentang pH tanah 5,0–6,5, batas risiko defisiensi kalsium pada pH <4,8, penekanan kudis umbi pada kondisi agak masam, serta kebutuhan tanah gembur (sandy loam–loam) dan larangan tanah liat berat terverifikasi.',
    keyBasis:
        'Acuan primer FAO untuk pH tanah masam–agak masam (5,0–6,5) dan kegemburan tanah pembesaran umbi kentang.',
  );

  static const SoilAgronomyReference _bptpKentang = SoilAgronomyReference(
    authors: 'Diwa, A.T., Dianawati, M., & Sinaga, A.',
    year: '2015',
    sourceTitle: 'Petunjuk Teknis Budidaya Kentang',
    publisher:
        'Balai Pengkajian Teknologi Pertanian (BPTP) Jawa Barat — Badan Litbang Pertanian Kementan RI',
    sectionOrPage:
        'Bagian Syarat Tumbuh & Lahan (repositori Kementan; nomor halaman PDF penuh belum diperiksa)',
    urlOrDoi: 'http://repository.pertanian.go.id/handle/123456789/6496',
    verificationStatus: SoilReferenceVerificationStatus.terverifikasiSebagian,
    verificationNote:
        'Identitas pustaka dan syarat pH tanah kentang 5,0–6,5 serta larangan rotasi langsung Solanaceae terverifikasi; halaman penuh PDF primer belum diperiksa langsung.',
    keyBasis:
        'Panduan teknis budidaya kentang dataran tinggi Kementerian Pertanian RI (pH 5,0–6,5).',
  );

  static const SoilAgronomyReference _avrdcSweetPepper = SoilAgronomyReference(
    authors:
        'Berke, T.G., Black, L.L., Green, S.K., Morris, R.A., Talekar, N.S., & Wang, J.-F.',
    year: '1999 (ed. 2003)',
    sourceTitle:
        'Suggested Cultural Practices for Field Cultivation of Sweet Peppers',
    publisher: 'World Vegetable Center (AVRDC)',
    sectionOrPage: 'Bagian Climate & Soil Requirements (WorldVeg TIND #39495)',
    urlOrDoi: 'https://worldveg.tind.io/record/39495/',
    verificationStatus: SoilReferenceVerificationStatus.terverifikasi,
    verificationNote:
        'Rentang pH tanah 5,5–6,8 serta preferensi tanah loam/silty-loam berdaya simpan air baik dengan drainase lancar untuk paprika lapangan terverifikasi; adaptasi media substrat greenhouse belum terverifikasi pada dokumen ini.',
    keyBasis:
        'Acuan primer pH tanah 5,5–6,8 dan tekstur tanah untuk paprika lapangan (Capsicum annuum).',
  );

  static const Map<SpaceCropId, CropSoilRule> rules = {
    SpaceCropId.cabaiMerahBesar: CropSoilRule(
      cropId: SpaceCropId.cabaiMerahBesar,
      phThreshold: SoilPhThreshold(
        optimalMin: 5.5,
        optimalMax: 6.8,
        literatureCautionLow: 5.5,
        verificationStatus: SoilReferenceVerificationStatus.terverifikasi,
        basisNote:
            'pH 5,5–6,8 merujuk Berke et al. (2005, WorldVeg #05-620); Sumarni & Muharam (2005, Balitsa) menganjurkan pH optimal 6,0–6,8 dan pengapuran dolomit bila pH <5,5.',
      ),
      moistureGuidance: SoilMoistureGuidance(
        evidenceLevel: SoilParameterEvidenceLevel.belumTerverifikasi,
        qualitativeLiteratureNote:
            'Membutuhkan kelembapan tanah setara kapasitas lapang (lembap merata, tidak kering dan tidak tergenang) sesuai Sumarni & Muharam (2005) serta WorldVeg #05-620.',
        measurementCautionNote: _sharedMoistureCautionNote,
      ),
      textureGuidance: SoilTextureGuidance(
        literatureAlignedTextures: [
          SoilTexture.lempungGembur,
          SoilTexture.lempungBerpasir,
        ],
        conditionalTextures: [
          SoilTexture.andosolHumus,
          SoilTexture.lempungBerliat,
        ],
        limitingTextures: [SoilTexture.tanahLiatBerat, SoilTexture.berpasir],
        evidenceLevel: SoilParameterEvidenceLevel.adaptasiHeuristik,
        literatureTextureNote:
            'WorldVeg #05-620 merekomendasikan tanah loam/silt loam berdaya simpan air dan drainase baik serta menghindari tanah berat yang mudah jenuh air.',
        heuristicMappingNote:
            'Pemetaan ke 6 kategori dropdown SOLASOIL (termasuk Andosol/Humus, Lempung Berliat sebagai kondisional, dan Berpasir sebagai pembatas retensi air) merupakan adaptasi heuristik.',
      ),
      soilProfileNote:
          'Cabai merah besar berakar dangkal dan peka terhadap genangan maupun tanah terlalu masam (<5,5).',
      literatureThresholdNote:
          'Ambang pH 5,5–6,8 dan larangan tanah berat tergenang terverifikasi dari WorldVeg #05-620 (2005) & Balitsa PTT No. 2 (2005).',
      heuristicAndUnverifiedNote:
          'Ambang numerik persen (%) kelembapan tanah belum terverifikasi lintas jenis alat ukur (tidak menggunakan RH udara); pemetaan kategori tekstur Andosol/Humus, Lempung Berliat, dan Berpasir bersifat adaptasi heuristik.',
      references: [_avrdcChili, _balitsaCabai],
    ),
    SpaceCropId.cabaiRawit: CropSoilRule(
      cropId: SpaceCropId.cabaiRawit,
      phThreshold: SoilPhThreshold(
        optimalMin: 5.5,
        optimalMax: 6.8,
        literatureCautionLow: 5.5,
        verificationStatus:
            SoilReferenceVerificationStatus.terverifikasiSebagian,
        basisNote:
            'Menggunakan rentang umum Capsicum spp. 5,5–6,8 dari Berke et al. (2005, WorldVeg #05-620) dan acuan pengapuran <5,5 Balitsa (2005); monograf primer khusus Capsicum frutescens belum diperiksa terpisah.',
      ),
      moistureGuidance: SoilMoistureGuidance(
        evidenceLevel: SoilParameterEvidenceLevel.belumTerverifikasi,
        qualitativeLiteratureNote:
            'Mengacu kebutuhan umum Capsicum: tanah lembap stabil pada kapasitas lapang dengan drainase baik untuk mencegah busuk akar dan layu (WorldVeg #05-620).',
        measurementCautionNote: _sharedMoistureCautionNote,
      ),
      textureGuidance: SoilTextureGuidance(
        literatureAlignedTextures: [
          SoilTexture.lempungGembur,
          SoilTexture.lempungBerpasir,
        ],
        conditionalTextures: [
          SoilTexture.andosolHumus,
          SoilTexture.lempungBerliat,
        ],
        limitingTextures: [SoilTexture.tanahLiatBerat, SoilTexture.berpasir],
        evidenceLevel: SoilParameterEvidenceLevel.adaptasiHeuristik,
        literatureTextureNote:
            'WorldVeg #05-620 menyatakan cabai dapat beradaptasi pada berbagai tekstur selama berdrainase baik, dengan performa terbaik pada loam/silt loam dan menghindari tanah berat jenuh air.',
        heuristicMappingNote:
            'Penerapan langsung kategori cabai umum ke Cabai Rawit serta pemetaan 6 label tekstur dropdown merupakan adaptasi heuristik hingga rujukan khusus C. frutescens diverifikasi.',
      ),
      soilProfileNote:
          'Cabai rawit cukup adaptif pada berbagai jenis tanah tropis selama drainase lancar dan pH tidak ekstrem.',
      literatureThresholdNote:
          'Rentang pH 5,5–6,8 dan prinsip drainase baik mengacu pada panduan umum Capsicum (WorldVeg #05-620; Balitsa 2005).',
      heuristicAndUnverifiedNote:
          'Belum terverifikasi literatur primer khusus Cabai Rawit; ambang persen (%) kelembapan tanah belum terverifikasi (bukan RH udara) dan pemetaan 6 tekstur bersifat heuristik.',
      references: [_avrdcChili, _balitsaCabai],
    ),
    SpaceCropId.tomatDeterminate: CropSoilRule(
      cropId: SpaceCropId.tomatDeterminate,
      phThreshold: SoilPhThreshold(
        optimalMin: 6.0,
        optimalMax: 6.8,
        literatureCautionLow: 5.0,
        literatureTolerableMax: 7.0,
        verificationStatus: SoilReferenceVerificationStatus.terverifikasi,
        basisNote:
            'pH optimal 6,0–6,8 mengacu panduan tanah FAO untuk tomat (pH <5,0 menghambat fosfor & mengganggu keseimbangan kalsium); WorldVeg #00-508 (Hanson et al., 2000) menyatakan toleransi hingga pH 7,0.',
      ),
      moistureGuidance: SoilMoistureGuidance(
        evidenceLevel: SoilParameterEvidenceLevel.belumTerverifikasi,
        qualitativeLiteratureNote:
            'Membutuhkan pasokan air tanah konsisten tanpa genangan; fluktuasi kering-basah mendadak dan drainase buruk memicu stres akar dan gangguan buah (FAO; WorldVeg #00-508).',
        measurementCautionNote: _sharedMoistureCautionNote,
      ),
      textureGuidance: SoilTextureGuidance(
        literatureAlignedTextures: [
          SoilTexture.lempungGembur,
          SoilTexture.lempungBerpasir,
        ],
        conditionalTextures: [
          SoilTexture.andosolHumus,
          SoilTexture.lempungBerliat,
        ],
        limitingTextures: [SoilTexture.tanahLiatBerat, SoilTexture.berpasir],
        evidenceLevel: SoilParameterEvidenceLevel.adaptasiHeuristik,
        literatureTextureNote:
            'FAO & WorldVeg #00-508 merekomendasikan tanah dalam berdrainase baik bertekstur ringan–sedang (sandy loam, loam, silt loam) serta menghindari genangan.',
        heuristicMappingNote:
            'Literatur primer tidak memisahkan ambang tekstur antara tomat Determinate dan Indeterminate; pengelompokan Andosol/Humus, Lempung Berliat, dan Berpasir pada 6 kategori dropdown bersifat heuristik.',
      ),
      soilProfileNote:
          'Tomat determinate tumbuh serempak sehingga memerlukan pH netral–agak masam (6,0–6,8) dan drainase lancar agar penyerapan kalsium serta fosfor optimal.',
      literatureThresholdNote:
          'pH 6,0–6,8 (toleran hingga 7,0; risiko <5,0) dan kesesuaian loam/sandy loam berdrainase baik terverifikasi dari FAO dan WorldVeg #00-508 (2000).',
      heuristicAndUnverifiedNote:
          'Ambang persen (%) kelembapan tanah belum terverifikasi (tidak menyalin RH udara); pemisahan profil tipe determinate dan pemetaan 6 tekstur dropdown merupakan adaptasi heuristik.',
      references: [_avrdcTomato, _faoTomatoSoil],
    ),
    SpaceCropId.tomatIndeterminate: CropSoilRule(
      cropId: SpaceCropId.tomatIndeterminate,
      phThreshold: SoilPhThreshold(
        optimalMin: 6.0,
        optimalMax: 6.8,
        literatureCautionLow: 5.0,
        literatureTolerableMax: 7.0,
        verificationStatus: SoilReferenceVerificationStatus.terverifikasi,
        basisNote:
            'pH optimal 6,0–6,8 merujuk panduan tanah FAO untuk Solanum lycopersicum (risiko <5,0 pada ketersediaan P dan Ca) serta WorldVeg #00-508 (6,0–7,0).',
      ),
      moistureGuidance: SoilMoistureGuidance(
        evidenceLevel: SoilParameterEvidenceLevel.belumTerverifikasi,
        qualitativeLiteratureNote:
            'Tipe panen panjang membutuhkan kelembapan zona akar stabil tanpa genangan untuk menjaga serapan kalsium dan kesehatan akar (FAO; WorldVeg #00-508).',
        measurementCautionNote: _sharedMoistureCautionNote,
      ),
      textureGuidance: SoilTextureGuidance(
        literatureAlignedTextures: [
          SoilTexture.lempungGembur,
          SoilTexture.lempungBerpasir,
        ],
        conditionalTextures: [
          SoilTexture.andosolHumus,
          SoilTexture.lempungBerliat,
        ],
        limitingTextures: [SoilTexture.tanahLiatBerat, SoilTexture.berpasir],
        evidenceLevel: SoilParameterEvidenceLevel.adaptasiHeuristik,
        literatureTextureNote:
            'FAO & WorldVeg #00-508 menganjurkan tanah dalam, gembur, dan berdrainase baik (sandy loam, loam, silt loam) serta menghindari genangan.',
        heuristicMappingNote:
            'Literatur primer berlaku umum bagi Solanum lycopersicum; penekanan stabilitas struktur tanah jangka panjang untuk tipe indeterminate dan pemetaan 6 kategori dropdown bersifat heuristik.',
      ),
      soilProfileNote:
          'Tomat indeterminate memiliki siklus panen lebih panjang sehingga stabilitas pH (6,0–6,8), bahan organik, dan aerasi akar sangat menentukan keberlanjutan produksi.',
      literatureThresholdNote:
          'pH 6,0–6,8 (toleran hingga 7,0; risiko <5,0) dan syarat tanah loam/sandy loam berdrainase baik terverifikasi dari FAO dan WorldVeg #00-508 (2000).',
      heuristicAndUnverifiedNote:
          'Ambang persen (%) kelembapan tanah belum terverifikasi (tidak menyalin RH udara); penyesuaian spesifik tipe indeterminate dan pemetaan 6 kategori tekstur bersifat heuristik.',
      references: [_avrdcTomato, _faoTomatoSoil],
    ),
    SpaceCropId.terongUngu: CropSoilRule(
      cropId: SpaceCropId.terongUngu,
      phThreshold: SoilPhThreshold(
        optimalMin: 5.5,
        optimalMax: 6.8,
        verificationStatus: SoilReferenceVerificationStatus.terverifikasi,
        basisNote:
            'pH tanah 5,5–6,8 merujuk langsung Chen et al. (2002, WorldVeg TIND #39458) untuk Solanum melongena.',
      ),
      moistureGuidance: SoilMoistureGuidance(
        evidenceLevel: SoilParameterEvidenceLevel.belumTerverifikasi,
        qualitativeLiteratureNote:
            'Membutuhkan tanah lembap merata dengan drainase baik; genangan air harus dihindari karena memicu busuk akar dan layu bakteri (Chen et al., 2002).',
        measurementCautionNote: _sharedMoistureCautionNote,
      ),
      textureGuidance: SoilTextureGuidance(
        literatureAlignedTextures: [
          SoilTexture.lempungGembur,
          SoilTexture.lempungBerpasir,
          SoilTexture.andosolHumus,
        ],
        conditionalTextures: [SoilTexture.lempungBerliat],
        limitingTextures: [SoilTexture.tanahLiatBerat, SoilTexture.berpasir],
        evidenceLevel: SoilParameterEvidenceLevel.adaptasiHeuristik,
        literatureTextureNote:
            'Chen et al. (2002, WorldVeg) menyatakan terong menyukai tanah dalam, subur, kaya bahan organik, dan berdrainase baik (sandy loam ideal untuk panen awal) serta harus menghindari tanah liat berat.',
        heuristicMappingNote:
            'Pengelompokan Tanah Liat Berat sebagai pembatas terverifikasi dari WorldVeg; pemetaan Lempung Berliat (kondisional) dan Berpasir (pembatas daya ikat air) merupakan adaptasi heuristik.',
      ),
      soilProfileNote:
          'Terong ungu menyukai tanah dalam, kaya bahan organik, ber-pH 5,5–6,8, dan bebas genangan agar tidak rentan layu bakteri.',
      literatureThresholdNote:
          'pH 5,5–6,8, kebutuhan tanah kaya bahan organik/sandy loam berdrainase baik, serta larangan tanah liat berat terverifikasi dari Chen et al. (2002, WorldVeg).',
      heuristicAndUnverifiedNote:
          'Ambang persen (%) kelembapan tanah belum terverifikasi (tidak menyalin RH udara); pemetaan kategori Lempung Berliat dan Berpasir bersifat adaptasi heuristik.',
      references: [_avrdcEggplant],
    ),
    SpaceCropId.kentangKonsumsi: CropSoilRule(
      cropId: SpaceCropId.kentangKonsumsi,
      phThreshold: SoilPhThreshold(
        optimalMin: 5.0,
        optimalMax: 6.5,
        literatureCautionLow: 4.8,
        verificationStatus: SoilReferenceVerificationStatus.terverifikasi,
        basisNote:
            'pH 5,0–6,5 merujuk FAO Potato Soil Guidelines (pH <4,8 berisiko defisiensi kalsium; pH agak masam ~5,2–5,5 membantu menekan kudis umbi) serta Diwa et al. (2015, BPTP Jawa Barat).',
      ),
      moistureGuidance: SoilMoistureGuidance(
        evidenceLevel: SoilParameterEvidenceLevel.belumTerverifikasi,
        qualitativeLiteratureNote:
            'Membutuhkan kelembapan tanah merata dan aerasi tinggi terutama saat inisiasi serta pembesaran umbi, tanpa kondisi jenuh/becek yang memicu busuk umbi (FAO).',
        measurementCautionNote: _sharedMoistureCautionNote,
      ),
      textureGuidance: SoilTextureGuidance(
        literatureAlignedTextures: [
          SoilTexture.lempungGembur,
          SoilTexture.lempungBerpasir,
          SoilTexture.andosolHumus,
        ],
        conditionalTextures: [SoilTexture.lempungBerliat],
        limitingTextures: [SoilTexture.tanahLiatBerat, SoilTexture.berpasir],
        evidenceLevel: SoilParameterEvidenceLevel.adaptasiHeuristik,
        literatureTextureNote:
            'FAO menyatakan kentang membutuhkan tanah gembur, remah, dan beraerasi baik (sandy loam hingga loam) serta melarang tanah liat berat karena menghambat pembesaran umbi dan menyulitkan panen.',
        heuristicMappingNote:
            'Kesesuaian Andosol/Humus mengacu konteks lahan kentang dataran tinggi vulkanik, sementara penempatan Lempung Berliat (kondisional) dan Berpasir (pembatas air/hara) adalah adaptasi heuristik.',
      ),
      soilProfileNote:
          'Kentang toleran terhadap tanah agak masam (pH 5,0–6,5) dan sangat menuntut tanah gembur-remah agar umbi berkembang simetris tanpa hambatan fisik.',
      literatureThresholdNote:
          'pH 5,0–6,5 (batas bahaya <4,8) serta syarat tanah gembur (sandy loam–loam) dan larangan tanah liat berat terverifikasi dari FAO dan BPTP Jawa Barat (2015).',
      heuristicAndUnverifiedNote:
          'Ambang persen (%) kelembapan tanah belum terverifikasi (tidak menyalin RH udara); pemetaan kategori tekstur Indonesia di luar sandy loam/loam/heavy clay bersifat adaptasi heuristik.',
      references: [_faoPotatoSoil, _bptpKentang],
    ),
    SpaceCropId.paprika: CropSoilRule(
      cropId: SpaceCropId.paprika,
      phThreshold: SoilPhThreshold(
        optimalMin: 5.5,
        optimalMax: 6.8,
        verificationStatus: SoilReferenceVerificationStatus.terverifikasi,
        basisNote:
            'pH 5,5–6,8 merujuk panduan lapangan Sweet Peppers WorldVeg TIND #39495 (Berke et al., 1999/ed. 2003); kisaran FAO untuk Capsicum juga selaras pada 6,0–6,8.',
      ),
      moistureGuidance: SoilMoistureGuidance(
        evidenceLevel: SoilParameterEvidenceLevel.belumTerverifikasi,
        qualitativeLiteratureNote:
            'Membutuhkan kelembapan media/tanah stabil dengan daya ikat air baik namun berdrainase lancar untuk mencegah genangan dan gangguan kalsium pada buah (WorldVeg #39495; FAO).',
        measurementCautionNote: _sharedMoistureCautionNote,
      ),
      textureGuidance: SoilTextureGuidance(
        literatureAlignedTextures: [
          SoilTexture.lempungGembur,
          SoilTexture.lempungBerpasir,
        ],
        conditionalTextures: [
          SoilTexture.andosolHumus,
          SoilTexture.lempungBerliat,
        ],
        limitingTextures: [SoilTexture.tanahLiatBerat, SoilTexture.berpasir],
        evidenceLevel: SoilParameterEvidenceLevel.adaptasiHeuristik,
        literatureTextureNote:
            'WorldVeg #39495 merekomendasikan tanah loam atau silty-loam dengan daya simpan air tinggi dan drainase baik untuk paprika lapangan.',
        heuristicMappingNote:
            'Panduan WorldVeg #39495 ditujukan untuk budidaya lahan terbuka; pemetaan 6 kategori dropdown (termasuk Andosol/Humus, Lempung Berliat, dan Berpasir) serta penggunaan pada substrat greenhouse bersifat heuristik/belum terverifikasi.',
      ),
      soilProfileNote:
          'Paprika sensitif terhadap genangan dan fluktuasi air tanah; membutuhkan pH 5,5–6,8 serta struktur tanah gembur kaya bahan organik.',
      literatureThresholdNote:
          'pH 5,5–6,8 dan preferensi loam/silty-loam berdrainase baik terverifikasi dari WorldVeg TIND #39495 (Berke et al., 1999/ed. 2003).',
      heuristicAndUnverifiedNote:
          'Ambang persen (%) kelembapan tanah belum terverifikasi (tidak menyalin RH udara); pemetaan kategori tekstur tambahan dan konteks media substrat greenhouse bersifat heuristik.',
      references: [_avrdcSweetPepper, _avrdcChili],
    ),
  };

  /// Mengambil aturan tanah untuk komoditas [cropId].
  static CropSoilRule ruleFor(SpaceCropId cropId) => rules[cropId]!;

  /// Memetakan nama umum tanaman (misalnya dari Katalog Tanaman 5 komoditas)
  /// ke [SpaceCropId] tanpa membentuk enum komoditas baru.
  static SpaceCropId mapGeneralPlantNameToCropId(String plantName) {
    final normalized = plantName.trim().toLowerCase();
    if (normalized.contains('rawit')) return SpaceCropId.cabaiRawit;
    if (normalized.contains('cabai')) return SpaceCropId.cabaiMerahBesar;
    if (normalized.contains('indeterminate')) {
      return SpaceCropId.tomatIndeterminate;
    }
    if (normalized.contains('tomat')) return SpaceCropId.tomatDeterminate;
    if (normalized.contains('terong')) return SpaceCropId.terongUngu;
    if (normalized.contains('kentang')) return SpaceCropId.kentangKonsumsi;
    if (normalized.contains('paprika')) return SpaceCropId.paprika;
    return SpaceCropId.cabaiMerahBesar;
  }
}
