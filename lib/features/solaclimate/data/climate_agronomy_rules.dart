import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';

/// Status verifikasi keterlacakan pustaka atau standar yang dirujuk.
enum ReferenceVerificationStatus {
  terverifikasi('Terverifikasi'),
  terverifikasiSebagian('Terverifikasi Sebagian'),
  belumTerverifikasi('Belum Terverifikasi');

  final String label;

  const ReferenceVerificationStatus(this.label);
}

/// Sumber rujukan agronomi/meteorologi resmi untuk penetapan ambang batas iklim.
class AgronomyReference {
  final String authors;
  final String? year;
  final String sourceTitle;
  final String publisher;
  final String? sectionOrPage;
  final String? urlOrDoi;
  final ReferenceVerificationStatus verificationStatus;
  final String verificationNote;
  final String keyBasis;

  const AgronomyReference({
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

/// Ambang batas parameter iklim deterministik untuk satu komoditas Solanaceae.
///
/// Memisahkan secara tegas:
/// 1) Ambang berbasis literatur ilmiah yang dapat ditelusuri
/// 2) Standar klasifikasi meteorologi BMKG / WMO
/// 3) Heuristik agronomi adaptif aplikasi & angka yang belum terverifikasi penuh.
class CropClimateRule {
  final SpaceCropId cropId;
  final double optimalTempMinC;
  final double optimalTempMaxC;
  final double cautionTempLowC;
  final double dangerTempLowC;
  final double cautionTempHighC;
  final double dangerTempHighC;

  final int optimalHumidityMin;
  final int optimalHumidityMax;
  final int lowHumidityCaution;
  final int highHumidityCaution;
  final int highHumidityDanger;

  final double currentRainCautionMm;
  final double currentRainDangerMm;
  final double dailyRainCautionMm;
  final double dailyRainDangerMm;
  final int rainProbabilityCaution;
  final int rainProbabilityDanger;

  final double windCautionKmh;
  final double windDangerKmh;

  final String agronomicProfileNote;
  final String literatureThresholdNote;
  final String meteorologyStandardNote;
  final String heuristicThresholdNote;
  final String thresholdBasis;
  final List<AgronomyReference> references;

  const CropClimateRule({
    required this.cropId,
    required this.optimalTempMinC,
    required this.optimalTempMaxC,
    required this.cautionTempLowC,
    required this.dangerTempLowC,
    required this.cautionTempHighC,
    required this.dangerTempHighC,
    required this.optimalHumidityMin,
    required this.optimalHumidityMax,
    required this.lowHumidityCaution,
    required this.highHumidityCaution,
    required this.highHumidityDanger,
    required this.currentRainCautionMm,
    required this.currentRainDangerMm,
    required this.dailyRainCautionMm,
    required this.dailyRainDangerMm,
    required this.rainProbabilityCaution,
    required this.rainProbabilityDanger,
    required this.windCautionKmh,
    required this.windDangerKmh,
    required this.agronomicProfileNote,
    required this.literatureThresholdNote,
    required this.meteorologyStandardNote,
    required this.heuristicThresholdNote,
    required this.thresholdBasis,
    required this.references,
  });
}

/// Katalog aturan iklim untuk ketujuh komoditas Solanaceae SOLATERRA.
class ClimateAgronomyRules {
  ClimateAgronomyRules._();

  static const String _sharedBmkgWmoNote =
      'Standar meteorologi (BMKG & WMO): Harian BMKG — Ringan 0,5–<20, Sedang 20–<50, Lebat 50–100, Sangat Lebat >100 mm/hari (Peraturan BMKG No. 9 Tahun 2022 menetapkan hujan lebat ≥50 mm/24 jam); per jam — Ringan 1–<5, Sedang 5–<10, Lebat 10–20, Sangat Lebat >20 mm/jam; Skala Angin Beaufort 4 (20–28 km/j) & 5 (29–38 km/j).';

  static const AgronomyReference _bmkgStandar = AgronomyReference(
    authors: 'Badan Meteorologi, Klimatologi, dan Geofisika (BMKG)',
    year: '2022',
    sourceTitle:
        'Peraturan BMKG Nomor 9 Tahun 2022 tentang Penyediaan dan Penyebarluasan Peringatan Dini Cuaca Ekstrem & Klasifikasi Intensitas Curah Hujan BMKG',
    publisher: 'BMKG Republik Indonesia',
    sectionOrPage:
        'Klasifikasi intensitas curah hujan harian & per jam (menggantikan Perka BMKG No. KEP.009 Tahun 2010)',
    urlOrDoi: 'https://www.bmkg.go.id/',
    verificationStatus: ReferenceVerificationStatus.terverifikasi,
    verificationNote:
        'Ambang hujan harian (Sedang 20–50, Lebat 50–100, Sangat Lebat >100 mm/hari) & per jam (Sedang 5–10, Lebat 10–20, Sangat Lebat >20 mm/jam) terverifikasi; batas bawah Ringan 0,5 mm/hari & 1,0 mm/jam ditetapkan non-tumpang tindih pada model.',
    keyBasis:
        'Acuan resmi BMKG untuk peringatan intensitas hujan sedang, hujan lebat (≥50 mm/hari atau ≥10 mm/jam), dan hujan sangat lebat.',
  );

  static const AgronomyReference _wmoBeaufort = AgronomyReference(
    authors: 'World Meteorological Organization (WMO)',
    sourceTitle: 'Skala Angin Beaufort (Beaufort Wind Scale 4–5)',
    publisher: 'World Meteorological Organization (WMO)',
    sectionOrPage:
        'Skala 4 (Moderate Breeze: 20–28 km/j) & Skala 5 (Fresh Breeze: 29–38 km/j)',
    verificationStatus: ReferenceVerificationStatus.terverifikasiSebagian,
    verificationNote:
        'Rentang kecepatan Skala Beaufort 4–5 terverifikasi secara meteorologi (tahun edisi publikasi manual tidak dicantumkan karena naskah asli belum diperiksa), tetapi pemetaannya ke risiko patah cabang/ajir tiap komoditas adalah heuristik aplikasi.',
    keyBasis:
        'Mengaitkan kecepatan angin 20–28 km/j (cabang kecil bergoyang) dan 29–38 km/j (pohon kecil berdaun bergoyang) sebagai rujukan bahaya ajir.',
  );

  static const AgronomyReference _balitsaCabai = AgronomyReference(
    authors: 'Sumarni, N., & Muharam, A.',
    year: '2005',
    sourceTitle:
        'Budidaya Tanaman Cabai Merah (Panduan Teknis PTT Cabai Merah No. 2, ISBN 979-8304-40-3)',
    publisher:
        'Balai Penelitian Tanaman Sayuran (Balitsa), Badan Litbang Pertanian, Lembang',
    sectionOrPage:
        '37 hlm.; bagian pengelolaan air & syarat tumbuh (nomor halaman spesifik belum terverifikasi dari PDF primer)',
    verificationStatus: ReferenceVerificationStatus.terverifikasiSebagian,
    verificationNote:
        'Identitas buku, RH/kapasitas lapang optimal 60–80%, serta kerentanan gugur bunga akibat suhu tinggi + kelembapan rendah terverifikasi; rentang suhu exact 24–30°C dan batas ekstrem 15°C/35°C belum terverifikasi pada halaman PDF primer.',
    keyBasis:
        'Kebutuhan air/kelembapan optimal 60–80% kapasitas lapang, cekaman panas + udara kering memicu gugur bunga, dan kepekaan terhadap curah hujan berlebih.',
  );

  static const AgronomyReference _avrdcChili = AgronomyReference(
    authors:
        'Berke, T., Black, L.L., Talekar, N.S., Wang, J.F., Gniffke, P., Green, S.K., Wang, T.C., & Morris, R.',
    year: '2005',
    sourceTitle:
        'Suggested Cultural Practices for Chili Pepper (International Cooperators\' Guide, AVRDC Pub. #05-620)',
    publisher: 'World Vegetable Center (AVRDC)',
    sectionOrPage:
        'Bagian Climate & Soil Requirements (nomor halaman spesifik belum diperiksa pada PDF)',
    urlOrDoi: 'https://worldveg.tind.io/record/39488',
    verificationStatus: ReferenceVerificationStatus.terverifikasiSebagian,
    verificationNote:
        'Kisaran pertumbuhan siang cabai 20–30°C dan gangguan fruit set saat suhu malam >24°C terverifikasi dari repositori WorldVeg; angka batas 14–15°C & 35–37°C serta penyesuaian khusus Cabai Rawit belum terverifikasi.',
    keyBasis:
        'Pertumbuhan cabai dataran rendah pada suhu 20–30°C dengan kerontokan/kegagalan pembentukan buah saat cekaman panas.',
  );

  static const AgronomyReference _avrdcTomato = AgronomyReference(
    authors: 'Hanson, P., Chen, J.T., Kuo, C.G., Morris, R., & Opeña, R.T.',
    year: '2000',
    sourceTitle:
        'Suggested Cultural Practices for Tomato (International Cooperators\' Guide, AVRDC Pub. #00-508)',
    publisher: 'World Vegetable Center (AVRDC), Shanhua, Tainan',
    sectionOrPage: '8 hlm.; bagian Climate & Soil Requirements',
    urlOrDoi: 'https://worldveg.tind.io/record/39591',
    verificationStatus: ReferenceVerificationStatus.terverifikasi,
    verificationNote:
        'Suhu optimum 20–27°C dan penurunan drastis/kegagalan fruit set di atas 30°C atau di bawah 10°C terverifikasi; pemisahan RH/angin Determinate vs Indeterminate merupakan heuristik.',
    keyBasis:
        'Suhu pertumbuhan optimum tomat 20–27°C; pembentukan buah terganggu >30°C atau <10°C; anjuran drainase bedengan & ajir pada musim hujan tropis.',
  );

  static const AgronomyReference _faoTomato = AgronomyReference(
    authors: 'Doorenbos, J., & Kassam, A.H. / FAO Land and Water Division',
    year: '1979',
    sourceTitle:
        'Yield Response to Water (FAO Irrigation and Drainage Paper No. 33) & Crop Water Information: Tomato',
    publisher: 'Food and Agriculture Organization of the United Nations (FAO)',
    sectionOrPage: 'Chapter 2 — Tomato Climate & Growing Period',
    urlOrDoi:
        'https://www.fao.org/land-water/databases-and-software/crop-information/tomato/en/',
    verificationStatus: ReferenceVerificationStatus.terverifikasi,
    verificationNote:
        'Suhu rata-rata harian optimum 18–25°C, sensitif embun beku (<10°C), dan gangguan penyerbukan/likopen pada suhu tinggi (>32–35°C) terverifikasi.',
    keyBasis:
        'Suhu harian rata-rata 18–25°C mendukung pembungaan; suhu panas ekstrem bersama kelembapan/angin menghambat penyerbukan dan kualitas warna.',
  );

  static const AgronomyReference _balitsaTomatUmum = AgronomyReference(
    authors: 'Balai Penelitian Tanaman Sayuran (Balitsa) — Kementan RI',
    sourceTitle:
        'Pedoman Budidaya Tanaman Tomat (rujukan sekunder literatur Kementan)',
    publisher: 'Kementerian Pertanian RI',
    sectionOrPage:
        'Dokumen primer (penulis, tahun terbit, dan nomor halaman spesifik belum terverifikasi)',
    verificationStatus: ReferenceVerificationStatus.belumTerverifikasi,
    verificationNote:
        'Angka RH ideal sekitar 80% dan suhu 20–27°C hanya terpantau di rujukan sekunder universitas/Kementan; dokumen asli lengkap Balitsa belum terverifikasi pada sesi ini.',
    keyBasis:
        'Rujukan sekunder umum terkait RH sekitar 80% dan kepekaan terhadap hujan berlebih.',
  );

  static const AgronomyReference _avrdcEggplant = AgronomyReference(
    authors: 'Chen, N.-C., Kalb, T.J., Talekar, N.S., Wang, J.-F., & Ma, C.-H.',
    year: '2002',
    sourceTitle:
        'Suggested Cultural Practices for Eggplant (International Cooperators\' Guide)',
    publisher: 'World Vegetable Center (AVRDC)',
    sectionOrPage:
        'Bagian Climate & Soil Requirements (nomor halaman spesifik belum terverifikasi dari PDF)',
    urlOrDoi: 'https://worldveg.tind.io/record/39458/',
    verificationStatus: ReferenceVerificationStatus.terverifikasiSebagian,
    verificationNote:
        'Suhu optimum terong 21–29°C, pertumbuhan melambat <16°C atau >30°C, serta pertumbuhan terlalu vegetatif bila suhu & RH sama-sama tinggi terverifikasi; rentang 22–30°C di rule adalah pembulatan dan batas RH 65–80% / bahaya 15°C & 36°C belum terverifikasi.',
    keyBasis:
        'Suhu ideal pertumbuhan terong 21–29°C; terhambat pada malam dingin <16°C dan panas berkelanjutan >30°C.',
  );

  static const AgronomyReference _faoPotato = AgronomyReference(
    authors:
        'FAO Land and Water Division (mengacu Doorenbos, J., & Kassam, A.H., 1979)',
    year: '1979',
    sourceTitle:
        'Crop Water Information: Potato & Yield Response to Water (FAO Irrigation and Drainage Paper No. 33)',
    publisher: 'Food and Agriculture Organization of the United Nations (FAO)',
    sectionOrPage: 'Potato Climate & Tuber Formation section',
    urlOrDoi:
        'https://www.fao.org/land-water/databases-and-software/crop-information/potato/en/',
    verificationStatus: ReferenceVerificationStatus.terverifikasi,
    verificationNote:
        'Suhu udara rata-rata optimum 15–20°C dan penghentian pembentukan umbi >30–32°C terverifikasi; perluasan batas atas optimum 22°C, batas dingin 5°C, dan RH 70–85% belum terverifikasi pada laman FAO ini.',
    keyBasis:
        'Kentang adalah tanaman beriklim sejuk (rata-rata 15–20°C); suhu tinggi (>30°C) menghambat pembentukan umbi.',
  );

  static const AgronomyReference _bptpKentang = AgronomyReference(
    authors: 'Diwa, A.T., Dianawati, M., & Sinaga, A.',
    year: '2015',
    sourceTitle: 'Petunjuk Teknis Budidaya Kentang',
    publisher:
        'Balai Pengkajian Teknologi Pertanian (BPTP) Jawa Barat — Badan Litbang Pertanian Kementan RI',
    sectionOrPage:
        'Repositori Kementerian Pertanian (nomor halaman spesifik belum diperiksa dari PDF penuh)',
    urlOrDoi: 'http://repository.pertanian.go.id/handle/123456789/6496',
    verificationStatus: ReferenceVerificationStatus.terverifikasiSebagian,
    verificationNote:
        'Judul, penulis, tahun 2015, penerbit BPTP Jabar, dan tautan repositori resmi Kementan terverifikasi; naskah PDF penuh untuk memverifikasi halaman & angka exact RH 70–85%, 24/28°C, serta 5°C belum diakses.',
    keyBasis:
        'Panduan teknis budidaya kentang dataran tinggi Kementerian Pertanian RI.',
  );

  static const AgronomyReference _avrdcSweetPepper = AgronomyReference(
    authors:
        'Berke, T.G., Black, L.L., Green, S.K., Morris, R.A., Talekar, N.S., & Wang, J.-F.',
    year: '1999 (ed. 2003)',
    sourceTitle:
        'Suggested Cultural Practices for Field Cultivation of Sweet Peppers',
    publisher: 'World Vegetable Center (AVRDC)',
    sectionOrPage:
        'Repositori WorldVeg TIND #39495 (halaman spesifik & angka exact suhu/RH belum terverifikasi)',
    urlOrDoi: 'https://worldveg.tind.io/record/39495/',
    verificationStatus: ReferenceVerificationStatus.belumTerverifikasi,
    verificationNote:
        'Identitas penulis, judul, dan URL repositori WorldVeg TIND #39495 terverifikasi, namun angka suhu exact 18–26°C, stres 28,5/32°C, dan RH 60–75% untuk budidaya paprika lapangan belum terverifikasi langsung dari teks penuh.',
    keyBasis:
        'Panduan lapangan paprika/sweet pepper AVRDC; ambang numerik aplikasi masih membutuhkan verifikasi halaman penuh.',
  );

  static const Map<SpaceCropId, CropClimateRule> rules = {
    SpaceCropId.cabaiMerahBesar: CropClimateRule(
      cropId: SpaceCropId.cabaiMerahBesar,
      optimalTempMinC: 24.0,
      optimalTempMaxC: 30.0,
      cautionTempLowC: 19.0,
      dangerTempLowC: 15.0,
      cautionTempHighC: 32.0,
      dangerTempHighC: 35.0,
      optimalHumidityMin: 60,
      optimalHumidityMax: 80,
      lowHumidityCaution: 45,
      highHumidityCaution: 82,
      highHumidityDanger: 90,
      currentRainCautionMm: 2.5,
      currentRainDangerMm: 10.0,
      dailyRainCautionMm: 15.0,
      dailyRainDangerMm: 40.0,
      rainProbabilityCaution: 65,
      rainProbabilityDanger: 80,
      windCautionKmh: 22.0,
      windDangerKmh: 35.0,
      agronomicProfileNote:
          'Peka terhadap kelembapan berlebih (>80–82%) dan genangan akar; membutuhkan ajir stabil karena tajuk bercabang lebar.',
      literatureThresholdNote:
          'Ambang berbasis literatur: suhu siang pertumbuhan cabai 20–30°C & cekaman pembungaan pada panas berlebih (Berke et al., 2005, WorldVeg #05-620); rentang air/kelembapan 60–80% dan kerentanan bunga terhadap suhu tinggi + RH rendah (Sumarni & Muharam, 2005, Balitsa PTT No. 2).',
      meteorologyStandardNote: _sharedBmkgWmoNote,
      heuristicThresholdNote:
          'Heuristik & belum terverifikasi penuh: batas bawah optimum 24°C, batas dingin/panas exact ≤15°C & ≥35°C, waspada kering ≤45%, RH tinggi 82/90%, serta hujan komoditas 2,5/10 mm/jam & 15/40 mm/hari dan angin 22/35 km/j.',
      thresholdBasis:
          'Kombinasi rujukan WorldVeg (2005) & Balitsa (2005) untuk suhu pertumbuhan/kelembapan 60–80%, klasifikasi BMKG, serta heuristik agronomi pada batas ekstrem hujan, angin, dan suhu.',
      references: [_balitsaCabai, _avrdcChili, _bmkgStandar, _wmoBeaufort],
    ),
    SpaceCropId.cabaiRawit: CropClimateRule(
      cropId: SpaceCropId.cabaiRawit,
      optimalTempMinC: 22.0,
      optimalTempMaxC: 32.0,
      cautionTempLowC: 18.0,
      dangerTempLowC: 14.0,
      cautionTempHighC: 34.0,
      dangerTempHighC: 37.0,
      optimalHumidityMin: 60,
      optimalHumidityMax: 80,
      lowHumidityCaution: 42,
      highHumidityCaution: 84,
      highHumidityDanger: 90,
      currentRainCautionMm: 3.0,
      currentRainDangerMm: 12.0,
      dailyRainCautionMm: 18.0,
      dailyRainDangerMm: 45.0,
      rainProbabilityCaution: 65,
      rainProbabilityDanger: 85,
      windCautionKmh: 24.0,
      windDangerKmh: 38.0,
      agronomicProfileNote:
          'Relatif lebih adaptif pada dataran rendah hangat (hingga 32°C), tetapi tetap rentan gugur bunga bila suhu >34–37°C atau kering ekstrem.',
      literatureThresholdNote:
          'Ambang berbasis literatur kerabat Capsicum: pertumbuhan cabai di dataran rendah hangat 20–30°C (Berke et al., 2005, WorldVeg #05-620) dan kisaran 60–80% / dampak panas + udara kering pada cabai (Sumarni & Muharam, 2005).',
      meteorologyStandardNote: _sharedBmkgWmoNote,
      heuristicThresholdNote:
          'Belum terverifikasi literatur khusus C. frutescens / heuristik: penyesuaian suhu optimum 22–32°C, batas bahaya ≤14°C atau ≥37°C, kering ≤42%, RH 84/90%, hujan 3/12 mm/jam & 18/45 mm/hari, serta angin 24/38 km/j.',
      thresholdBasis:
          'Menggunakan acuan umum Capsicum (WorldVeg 2005; Balitsa 2005) dengan penyesuaian heuristik adaptasi dataran rendah hangat yang belum terverifikasi monograf khusus Cabai Rawit.',
      references: [_avrdcChili, _balitsaCabai, _bmkgStandar, _wmoBeaufort],
    ),
    SpaceCropId.tomatDeterminate: CropClimateRule(
      cropId: SpaceCropId.tomatDeterminate,
      optimalTempMinC: 20.0,
      optimalTempMaxC: 27.0,
      cautionTempLowC: 16.0,
      dangerTempLowC: 12.0,
      cautionTempHighC: 30.0,
      dangerTempHighC: 33.0,
      optimalHumidityMin: 60,
      optimalHumidityMax: 78,
      lowHumidityCaution: 45,
      highHumidityCaution: 80,
      highHumidityDanger: 88,
      currentRainCautionMm: 2.0,
      currentRainDangerMm: 8.0,
      dailyRainCautionMm: 12.0,
      dailyRainDangerMm: 35.0,
      rainProbabilityCaution: 60,
      rainProbabilityDanger: 80,
      windCautionKmh: 25.0,
      windDangerKmh: 38.0,
      agronomicProfileNote:
          'Bertajuk semak serempak sehingga lebih tahan angin dibanding tipe indeterminate, namun sangat peka terhadap lonjakan curah hujan yang memicu pecah buah.',
      literatureThresholdNote:
          'Ambang berbasis literatur terverifikasi: suhu pertumbuhan optimum tomat 20–27°C dan kegagalan fruit set >30°C atau <10°C (Hanson et al., 2000, WorldVeg #00-508), serta suhu rata-rata harian 18–25°C dan gangguan warna >32–35°C (Doorenbos & Kassam, 1979 / FAO 33).',
      meteorologyStandardNote: _sharedBmkgWmoNote,
      heuristicThresholdNote:
          'Heuristik & belum terverifikasi penuh: pemisahan tipe Determinate (batas atas RH optimum 78%, bahaya 88%, kering ≤45%, suhu bahaya 12°C & 33°C), hujan pecah buah 2/8 mm/jam & 12/35 mm/hari, serta angin semak 25/38 km/j.',
      thresholdBasis:
          'Suhu optimum 20–27°C & batas >30°C merujuk langsung Hanson et al. (2000) dan FAO 33; batas RH ≤78%, hujan, dan angin tipe semak merupakan heuristik agronomi.',
      references: [
        _avrdcTomato,
        _faoTomato,
        _balitsaTomatUmum,
        _bmkgStandar,
        _wmoBeaufort,
      ],
    ),
    SpaceCropId.tomatIndeterminate: CropClimateRule(
      cropId: SpaceCropId.tomatIndeterminate,
      optimalTempMinC: 18.0,
      optimalTempMaxC: 26.0,
      cautionTempLowC: 15.0,
      dangerTempLowC: 11.0,
      cautionTempHighC: 29.0,
      dangerTempHighC: 32.0,
      optimalHumidityMin: 60,
      optimalHumidityMax: 75,
      lowHumidityCaution: 45,
      highHumidityCaution: 80,
      highHumidityDanger: 86,
      currentRainCautionMm: 2.0,
      currentRainDangerMm: 8.0,
      dailyRainCautionMm: 12.0,
      dailyRainDangerMm: 30.0,
      rainProbabilityCaution: 60,
      rainProbabilityDanger: 75,
      windCautionKmh: 18.0,
      windDangerKmh: 30.0,
      agronomicProfileNote:
          'Tipe merambat tinggi dengan umur panen panjang; membutuhkan ajir/tali kuat terhadap angin ≥18 km/j serta perempelan rutin agar tajuk tidak lembap.',
      literatureThresholdNote:
          'Ambang berbasis literatur terverifikasi: tomat rata-rata 18–25°C (FAO 33) dan optimum 20–27°C dengan stres >30°C serta anjuran ajir/drainase musim basah (Hanson et al., 2000, WorldVeg #00-508).',
      meteorologyStandardNote: _sharedBmkgWmoNote,
      heuristicThresholdNote:
          'Heuristik khusus tipe Indeterminate: batas optimum 18–26°C dan RH 60–75% (bahaya 86%, kering ≤45%), batas dingin 11°C/panas 32°C, hujan 2/8 mm/jam & 12/30 mm/hari, serta angin ajir 18/30 km/j.',
      thresholdBasis:
          'Memadukan rentang FAO 33 (18–25°C) & WorldVeg #00-508 (20–27°C, >30°C) dengan pengetatan heuristik internal untuk kanopi rambat tinggi dan ketahanan ajir.',
      references: [
        _avrdcTomato,
        _faoTomato,
        _balitsaTomatUmum,
        _bmkgStandar,
        _wmoBeaufort,
      ],
    ),
    SpaceCropId.terongUngu: CropClimateRule(
      cropId: SpaceCropId.terongUngu,
      optimalTempMinC: 22.0,
      optimalTempMaxC: 30.0,
      cautionTempLowC: 18.0,
      dangerTempLowC: 15.0,
      cautionTempHighC: 33.0,
      dangerTempHighC: 36.0,
      optimalHumidityMin: 65,
      optimalHumidityMax: 80,
      lowHumidityCaution: 45,
      highHumidityCaution: 85,
      highHumidityDanger: 92,
      currentRainCautionMm: 3.0,
      currentRainDangerMm: 12.0,
      dailyRainCautionMm: 18.0,
      dailyRainDangerMm: 45.0,
      rainProbabilityCaution: 65,
      rainProbabilityDanger: 85,
      windCautionKmh: 22.0,
      windDangerKmh: 36.0,
      agronomicProfileNote:
          'Adaptif pada suhu hangat 22–30°C, namun sensitif terhadap suhu malam dingin <16°C dan tanah tergenang dalam waktu lama.',
      literatureThresholdNote:
          'Ambang berbasis literatur terverifikasi: terong tumbuh optimal pada 21–29°C dan pertumbuhan terhambat saat malam <16°C atau suhu berkelanjutan >30°C, serta cenderung terlalu vegetatif bila suhu & RH sama-sama tinggi (Chen et al., 2002, WorldVeg TIND #39458).',
      meteorologyStandardNote: _sharedBmkgWmoNote,
      heuristicThresholdNote:
          'Heuristik & belum terverifikasi primer: pembulatan optimum ke 22–30°C, batas bahaya 15°C & 36°C, RH 65–80% (waspada/bahaya 85/92%, kering ≤45%), hujan 3/12 mm/jam & 18/45 mm/hari, serta angin 22/36 km/j.',
      thresholdBasis:
          'Basis suhu hangat & batas <16°C/>30°C merujuk langsung Chen et al. (2002, WorldVeg); angka pembulatan 22–30°C, RH, hujan, dan angin merupakan heuristik agronomi.',
      references: [_avrdcEggplant, _bmkgStandar, _wmoBeaufort],
    ),
    SpaceCropId.kentangKonsumsi: CropClimateRule(
      cropId: SpaceCropId.kentangKonsumsi,
      optimalTempMinC: 15.0,
      optimalTempMaxC: 22.0,
      cautionTempLowC: 10.0,
      dangerTempLowC: 5.0,
      cautionTempHighC: 24.0,
      dangerTempHighC: 28.0,
      optimalHumidityMin: 70,
      optimalHumidityMax: 85,
      lowHumidityCaution: 55,
      highHumidityCaution: 86,
      highHumidityDanger: 92,
      currentRainCautionMm: 2.5,
      currentRainDangerMm: 9.0,
      dailyRainCautionMm: 14.0,
      dailyRainDangerMm: 35.0,
      rainProbabilityCaution: 60,
      rainProbabilityDanger: 80,
      windCautionKmh: 24.0,
      windDangerKmh: 36.0,
      agronomicProfileNote:
          'Komoditas iklim sejuk (15–22°C); suhu >25–28°C menekan pembentukan umbi, sedangkan kelembapan ≥86% berisiko memicu kondisi kondusif busuk daun.',
      literatureThresholdNote:
          'Ambang berbasis literatur terverifikasi: kentang beriklim sejuk dengan rata-rata suhu udara optimum 15–20°C dan penghentian pembentukan umbi pada suhu tinggi >30–32°C (FAO Crop Information / Doorenbos & Kassam, 1979); teknis dataran tinggi oleh Diwa et al. (2015, BPTP Jabar).',
      meteorologyStandardNote: _sharedBmkgWmoNote,
      heuristicThresholdNote:
          'Heuristik & belum terverifikasi teks penuh: batas atas optimum 22°C, waspada/bahaya panas 24/28°C, dingin 10/5°C, RH 70–85% (kering ≤55%, tinggi 86/92%), hujan guludan 2,5/9 mm/jam & 14/35 mm/hari, serta angin 24/36 km/j.',
      thresholdBasis:
          'Suhu sejuk 15–20°C berdasar FAO Paper 33; rujukan dataran tinggi Kementan (Diwa et al., 2015) terverifikasi secara bibliografi tetapi angka RH & batas ekstrem memakai heuristik hingga teks PDF penuh diperiksa.',
      references: [_faoPotato, _bptpKentang, _bmkgStandar, _wmoBeaufort],
    ),
    SpaceCropId.paprika: CropClimateRule(
      cropId: SpaceCropId.paprika,
      optimalTempMinC: 18.0,
      optimalTempMaxC: 26.0,
      cautionTempLowC: 15.0,
      dangerTempLowC: 12.0,
      cautionTempHighC: 28.5,
      dangerTempHighC: 32.0,
      optimalHumidityMin: 60,
      optimalHumidityMax: 75,
      lowHumidityCaution: 48,
      highHumidityCaution: 80,
      highHumidityDanger: 88,
      currentRainCautionMm: 1.5,
      currentRainDangerMm: 7.0,
      dailyRainCautionMm: 10.0,
      dailyRainDangerMm: 28.0,
      rainProbabilityCaution: 55,
      rainProbabilityDanger: 75,
      windCautionKmh: 18.0,
      windDangerKmh: 30.0,
      agronomicProfileNote:
          'Sangat sensitif terhadap hujan langsung (tanpa naungan), fluktuasi suhu >28,5°C, dan angin yang menggoyang cabang berbuah berat.',
      literatureThresholdNote:
          'Rujukan bibliografi ditemukan: panduan lapangan Sweet Pepper AVRDC (Berke et al., 1999/ed. 2003, WorldVeg #39495) dan acuan kerabat Capsicum (Berke et al., 2005), namun teks penuh halaman dokumen Sweet Pepper belum diperiksa langsung.',
      meteorologyStandardNote: _sharedBmkgWmoNote,
      heuristicThresholdNote:
          'Belum terverifikasi per halaman & heuristik (non-greenhouse): suhu 18–26°C (stres 28,5/32°C, dingin 15/12°C), RH 60–75% (kering ≤48%, tinggi 80/88%), hujan terbuka 1,5/7 mm/jam & 10/28 mm/hari, serta angin 18/30 km/j.',
      thresholdBasis:
          'Menggunakan panduan Sweet Pepper AVRDC (#39495) sebagai rujukan bibliografi awal sementara seluruh angka batas spesifik aplikasi tetap ditandai heuristik/belum terverifikasi halaman penuh.',
      references: [
        _avrdcSweetPepper,
        _avrdcChili,
        _bmkgStandar,
        _wmoBeaufort,
      ],
    ),
  };

  static CropClimateRule ruleFor(SpaceCropId cropId) => rules[cropId]!;
}
