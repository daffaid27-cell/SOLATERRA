// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/solafarm/models/solafarm_models.dart';

/// Katalog data edukasi, 5 benih awal, kuis agronomi, dan definisi misi SOLA FARM.
class SolaFarmCatalog {
  SolaFarmCatalog._();

  static const List<FarmSeedSpec> seeds = [
    FarmSeedSpec(
      id: FarmSeedId.cabai,
      shortDescription: 'Tanaman buah pedas favorit dengan perawatan rutin.',
      basicCultivationInfo:
          'Menyukai sinar matahari penuh, media gembur berdrainase baik, dan penyiraman teratur tanpa genangan.',
      careNeeds: 'Siram rutin, beri pupuk saat fase vegetatif, bersihkan gulma.',
      accentColor: Color(0xFFC62828),
      tintColor: Color(0xFFFDECEC),
      unlockCostCoins: 0,
      harvestRewardXp: 60,
      harvestRewardCoins: 35,
    ),
    FarmSeedSpec(
      id: FarmSeedId.tomat,
      shortDescription: 'Buah merah segar yang responsif terhadap cahaya & air.',
      basicCultivationInfo:
          'Membutuhkan cahaya cukup, sirkulasi udara baik, serta penyiraman langsung ke media agar daun tetap kering.',
      careNeeds: 'Jaga kelembapan stabil, pupuk bertahap, pantau bercak daun.',
      accentColor: Color(0xFFE53935),
      tintColor: Color(0xFFFFEBEE),
      unlockCostCoins: 0,
      harvestRewardXp: 60,
      harvestRewardCoins: 35,
    ),
    FarmSeedSpec(
      id: FarmSeedId.selada,
      shortDescription: 'Sayuran daun renyah yang cepat tumbuh di media lembap.',
      basicCultivationInfo:
          'Cocok untuk pemula, menyukai media lembap namun tidak becek, serta naungan ringan saat terik siang.',
      careNeeds: 'Siram halus rutin, jaga kebersihan gulma dan ulat daun.',
      accentColor: Color(0xFF2E7D32),
      tintColor: Color(0xFFE8F5E9),
      unlockCostCoins: 0,
      harvestRewardXp: 50,
      harvestRewardCoins: 30,
    ),
    FarmSeedSpec(
      id: FarmSeedId.bayam,
      shortDescription: 'Sayuran daun kaya hijau yang adaptif & cepat panen.',
      basicCultivationInfo:
          'Tumbuh baik di media gembur kaya bahan organik dengan paparan cahaya pagi yang cukup.',
      careNeeds: 'Siram teratur, bersihkan gulma sejak dini, panen daun muda.',
      accentColor: Color(0xFF1B5E20),
      tintColor: Color(0xFFEAF4EC),
      unlockCostCoins: 25,
      harvestRewardXp: 65,
      harvestRewardCoins: 40,
    ),
    FarmSeedSpec(
      id: FarmSeedId.terong,
      shortDescription: 'Tanaman daun lebar dengan buah ungu mengilap.',
      basicCultivationInfo:
          'Menyukai suhu hangat, ruang perakaran lega, dan pemantauan hama di balik daun.',
      careNeeds: 'Siram konsisten, pupuk seimbang, periksa kutu & penggerek.',
      accentColor: Color(0xFF6A1B9A),
      tintColor: Color(0xFFF3E5F5),
      unlockCostCoins: 35,
      harvestRewardXp: 75,
      harvestRewardCoins: 45,
    ),
  ];

  static FarmSeedSpec seedById(FarmSeedId id) {
    return seeds.firstWhere((s) => s.id == id);
  }

  /// Persyaratan naik tahap yang menghubungkan aktivitas perawatan & edukasi/kuis.
  static StageAdvancementRequirement requirementForStage(
    FarmGrowthStage stage,
  ) {
    switch (stage) {
      case FarmGrowthStage.seed:
        return const StageAdvancementRequirement(
          requiredWaterCount: 1,
          requiredQuizPassed: 1,
          requiredQuizHint: 'Selesaikan 1 kuis edukasi (mis. Pemilihan Benih / Media Tanam)',
        );
      case FarmGrowthStage.sprout:
        return const StageAdvancementRequirement(
          requiredWaterCount: 2,
          requiredFertilizeCount: 1,
          requiredWeedCount: 1,
          requiredQuizPassed: 2,
          requiredQuizHint: 'Selesaikan total 2 kuis edukasi (mis. Pemupukan / Kebutuhan Air)',
        );
      case FarmGrowthStage.mature:
        return const StageAdvancementRequirement(
          requiredWaterCount: 3,
          requiredFertilizeCount: 1,
          requiredWeedCount: 1,
          requiredInspectCount: 1,
          requiredQuizPassed: 3,
          requiredQuizHint: 'Selesaikan total 3 kuis edukasi (mis. Hama & Pemanenan)',
        );
      case FarmGrowthStage.harvest:
        return const StageAdvancementRequirement();
    }
  }

  /// 8 topik edukasi pertanian akurat secara agronomis + kuis singkat.
  static const List<FarmEducationTopic> educationTopics = [
    FarmEducationTopic(
      id: 'topic_seed',
      category: 'Pemilihan Benih',
      title: 'Memilih Benih Sehat & Seragam',
      summary:
          'Benih bermutu memiliki bentuk bernas, warna seragam, bersih dari jamur, dan disimpan di tempat kering.',
      keyPoints: [
        'Hindari benih yang keriput, pecah, atau berbercak jamur.',
        'Simpan benih dalam wadah tertutup rapat, sejuk, dan tidak lembap.',
        'Pemeriksaan visual awal membantu menyortir fisik benih sebelum semai.',
      ],
      quiz: FarmQuizQuestion(
        id: 'quiz_seed',
        question: 'Ciri fisik benih kering yang baik sebelum disemai adalah?',
        options: [
          'Bernas, warna seragam, dan bersih dari jamur',
          'Lembap, lunak, dan berbau apek',
          'Retak dan bercampur serpihan tanah basah',
        ],
        correctIndex: 0,
        explanation:
            'Benih bernas, seragam, dan bebas jamur memiliki potensi pertumbuhan awal yang lebih baik.',
      ),
    ),
    FarmEducationTopic(
      id: 'topic_soil',
      category: 'Media Tanam & Tanah',
      title: 'Media Gembur & Drainase Baik',
      summary:
          'Akar tanaman membutuhkan oksigen sekaligus air; media yang gembur mencegah akar membusuk.',
      keyPoints: [
        'Campuran tanah gembur, kompos matang, dan sekam membantu aerasi akar.',
        'Pastikan pot atau bedengan memiliki lubang/saluran drainase.',
        'Tanah terlalu padat atau tergenang menghambat penyerapan hara.',
      ],
      quiz: FarmQuizQuestion(
        id: 'quiz_soil',
        question: 'Mengapa drainase yang baik penting bagi media tanam?',
        options: [
          'Agar air tergenang terus-menerus di dasar pot',
          'Agar akar tetap mendapat oksigen dan tidak mudah busuk',
          'Agar tanah menjadi sangat keras dan kedap air',
        ],
        correctIndex: 1,
        explanation:
            'Drainase yang lancar mencegah genangan sehingga akar tetap bernapas dan terhindar dari busuk akar.',
      ),
    ),
    FarmEducationTopic(
      id: 'topic_water',
      category: 'Kebutuhan Air',
      title: 'Teknik Penyiraman yang Tepat',
      summary:
          'Penyiraman sebaiknya dilakukan pagi atau sore hari langsung ke area media tanam secara terukur.',
      keyPoints: [
        'Siram pagi hari membantu tanaman menghadapi penguapan siang hari.',
        'Arahkan air ke media tanam, hindari membasahi daun di malam hari.',
        'Periksa kelembapan media sebelum menyiram agar tidak berlebihan.',
      ],
      quiz: FarmQuizQuestion(
        id: 'quiz_water',
        question: 'Waktu penyiraman tanaman yang umumnya paling dianjurkan adalah?',
        options: [
          'Siang terik saat penguapan tertinggi',
          'Pagi atau sore hari langsung ke area media tanam',
          'Tengah malam dengan membasahi seluruh daun',
        ],
        correctIndex: 1,
        explanation:
            'Menyiram pagi atau sore mengurangi kehilangan air akibat penguapan dan menekan risiko jamur daun.',
      ),
    ),
    FarmEducationTopic(
      id: 'topic_sunlight',
      category: 'Cahaya Matahari',
      title: 'Peran Cahaya bagi Fotosintesis',
      summary:
          'Cahaya matahari mendorong fotosintesis; kekurangan cahaya menyebabkan batang memanjang lemah (etiolasi).',
      keyPoints: [
        'Tanaman buah seperti cabai, tomat, dan terong memerlukan cahaya matahari cukup.',
        'Sayuran daun seperti selada tetap butuh cahaya terang meski toleran naungan ringan.',
        'Bibit yang kekurangan cahaya akan tumbuh kurus memanjang dan pucat.',
      ],
      quiz: FarmQuizQuestion(
        id: 'quiz_sunlight',
        question: 'Apa tanda utama bibit tanaman kekurangan cahaya matahari?',
        options: [
          'Batang memanjang kurus (etiolasi) dan daun tampak pucat',
          'Batang pendek, kokoh, dan daun hijau segar',
          'Akar tumbuh sangat tebal di atas permukaan media',
        ],
        correctIndex: 0,
        explanation:
            'Etiolasi terjadi saat bibit memanjang mencari sumber cahaya, membuat batang lemah.',
      ),
    ),
    FarmEducationTopic(
      id: 'topic_fertilizer',
      category: 'Pemupukan',
      title: 'Pemupukan Seimbang Sesuai Fase',
      summary:
          'Fase vegetatif fokus pada pertumbuhan daun/batang, sedangkan fase generatif mendukung bunga dan buah.',
      keyPoints: [
        'Berikan pupuk sesuai dosis anjuran, hindari dosis berlebihan.',
        'Kompos matang membantu memperbaiki struktur dan kehidupan mikroba media.',
        'Siram media secukupnya agar nutrisi mudah diserap akar.',
      ],
      quiz: FarmQuizQuestion(
        id: 'quiz_fertilizer',
        question: 'Prinsip aman dalam pemberian pupuk pada tanaman budidaya adalah?',
        options: [
          'Memberikan dosis sebanyak mungkin agar langsung berbuah',
          'Memberikan dosis seimbang sesuai fase pertumbuhan tanaman',
          'Menaburkan pupuk pekat menempel langsung pada batang muda',
        ],
        correctIndex: 1,
        explanation:
            'Pemupukan seimbang sesuai fase mencegah keracunan akar (terbakar) dan mendukung pertumbuhan optimal.',
      ),
    ),
    FarmEducationTopic(
      id: 'topic_care',
      category: 'Pemeliharaan Tanaman',
      title: 'Penyiangan Gulma & Sanitasi Kebun',
      summary:
          'Gulma bersaing memperebutkan air, cahaya, dan nutrisi sekaligus dapat menjadi sarang hama.',
      keyPoints: [
        'Cabut gulma secara berkala di sekitar pangkal tanaman.',
        'Buang daun tua atau rusak yang menyentuh permukaan media.',
        'Menjaga sirkulasi udara antar tanaman membantu menekan penyakit.',
      ],
      quiz: FarmQuizQuestion(
        id: 'quiz_care',
        question: 'Mengapa gulma di sekitar tanaman budidaya perlu dibersihkan?',
        options: [
          'Karena gulma memperebutkan air, nutrisi, dan bisa menjadi inang hama',
          'Karena gulma menambah hasil panen buah utama',
          'Karena gulma menggantikan kebutuhan penyiraman',
        ],
        correctIndex: 0,
        explanation:
            'Membersihkan gulma mengurangi persaingan hara/air serta menjaga sanitasi kebun.',
      ),
    ),
    FarmEducationTopic(
      id: 'topic_pest',
      category: 'Hama & Penyakit',
      title: 'Deteksi Dini Hama & Gejala Daun',
      summary:
          'Memeriksa bagian atas dan bawah daun secara rutin membantu mengenali serangan kutu, ulat, atau bercak lebih awal.',
      keyPoints: [
        'Periksa balik daun tempat kutu daun dan kutu kebul sering bersembunyi.',
        'Pisahkan atau tangani segera tanaman yang menunjukkan gejala bercak menyebar.',
        'Jaga kebersihan alat pangkas untuk mencegah penularan penyakit.',
      ],
      quiz: FarmQuizQuestion(
        id: 'quiz_pest',
        question: 'Bagian tanaman mana yang penting diperiksa untuk deteksi dini kutu daun?',
        options: [
          'Hanya bagian luar pot',
          'Permukaan bawah daun dan pucuk muda',
          'Hanya ujung ajir kayu',
        ],
        correctIndex: 1,
        explanation:
            'Kutu daun dan kutu kebul sering berkumpul di balik daun dan pucuk muda.',
      ),
    ),
    FarmEducationTopic(
      id: 'topic_harvest',
      category: 'Pemanenan',
      title: 'Panen Tepat Waktu & Penanganan',
      summary:
          'Pemanenan dilakukan saat tanaman mencapai kematangan fisiologis/konsumsi yang sesuai menggunakan alat bersih.',
      keyPoints: [
        'Gunakan gunting atau pisau bersih agar tangkai tidak robek.',
        'Panen sebaiknya pagi hari saat jaringan tanaman masih segar.',
        'Catat hasil panen untuk mengevaluasi keberhasilan siklus budidaya.',
      ],
      quiz: FarmQuizQuestion(
        id: 'quiz_harvest',
        question: 'Mengapa panen buah seperti cabai, tomat, atau terong disarankan memakai alat potong bersih?',
        options: [
          'Agar cabang tanaman tidak rusak dan mengurangi risiko infeksi luka',
          'Agar tanaman langsung mati setelah panen pertama',
          'Agar ukuran buah membesar setelah dipetik',
        ],
        correctIndex: 0,
        explanation:
            'Alat potong bersih menghasilkan potongan rapi dan mencegah kerusakan batang serta infeksi.',
      ),
    ),
  ];

  /// Daftar misi harian & mingguan standar SOLA FARM.
  static List<FarmMission> buildMissions({
    required Map<String, int> progressMap,
    required Set<String> claimedIds,
  }) {
    const definitions = <FarmMission>[
      FarmMission(
        id: 'daily_read_topic',
        title: 'Baca 1 Materi Edukasi',
        description: 'Pelajari satu topik pertanian di tab Learn.',
        target: 1,
        rewardXp: 20,
        rewardWater: 2,
        rewardCoins: 10,
      ),
      FarmMission(
        id: 'daily_quiz_3',
        title: 'Selesaikan 3 Kuis Pertanian',
        description: 'Jawab benar 3 pertanyaan kuis edukasi.',
        target: 3,
        rewardXp: 40,
        rewardWater: 3,
        rewardCoins: 20,
      ),
      FarmMission(
        id: 'daily_water_plant',
        title: 'Siram Tanaman Virtual',
        description: 'Lakukan penyiraman pada tanaman di My Farm.',
        target: 1,
        rewardXp: 15,
        rewardWater: 2,
        rewardCoins: 10,
      ),
      FarmMission(
        id: 'daily_inspect_pest',
        title: 'Identifikasi Kondisi & Hama',
        description: 'Gunakan aksi Periksa pada tanaman virtual.',
        target: 1,
        rewardXp: 20,
        rewardWater: 1,
        rewardCoins: 10,
      ),
      FarmMission(
        id: 'daily_care_3',
        title: 'Selesaikan 3 Aktivitas Perawatan',
        description: 'Lakukan total 3 aksi siram, pupuk, gulma, atau periksa.',
        target: 3,
        rewardXp: 30,
        rewardWater: 2,
        rewardCoins: 15,
      ),
      FarmMission(
        id: 'weekly_harvest_1',
        title: 'Panen 1 Tanaman Virtual',
        description: 'Bimbing tanaman dari benih hingga panen di My Farm.',
        isWeekly: true,
        target: 1,
        rewardXp: 80,
        rewardWater: 4,
        rewardCoins: 40,
      ),
    ];

    return definitions
        .map(
          (m) => m.copyWith(
            progress: progressMap[m.id] ?? 0,
            isClaimed: claimedIds.contains(m.id),
          ),
        )
        .toList(growable: false);
  }
}
