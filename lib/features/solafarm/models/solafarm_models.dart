// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// 5 komoditas awal khusus simulasi edukatif SOLA FARM.
///
/// Objek permainan virtual ini terpisah sepenuhnya dari data tanaman nyata
/// pada modul SOLAGROW dan SOLAHARVEST.
enum FarmSeedId {
  cabai,
  tomat,
  selada,
  bayam,
  terong;

  String get displayName {
    switch (this) {
      case FarmSeedId.cabai:
        return 'Cabai';
      case FarmSeedId.tomat:
        return 'Tomat';
      case FarmSeedId.selada:
        return 'Selada';
      case FarmSeedId.bayam:
        return 'Bayam';
      case FarmSeedId.terong:
        return 'Terong';
    }
  }

  static FarmSeedId fromKey(String? raw) {
    final key = (raw ?? '').trim().toLowerCase();
    for (final v in FarmSeedId.values) {
      if (v.name == key) return v;
    }
    return FarmSeedId.cabai;
  }
}

/// 4 tahapan visual pertumbuhan tanaman virtual SOLA FARM.
enum FarmGrowthStage {
  seed,
  sprout,
  mature,
  harvest;

  int get stageNumber => index + 1;

  String get label {
    switch (this) {
      case FarmGrowthStage.seed:
        return 'Seed';
      case FarmGrowthStage.sprout:
        return 'Sprout';
      case FarmGrowthStage.mature:
        return 'Mature Plant';
      case FarmGrowthStage.harvest:
        return 'Harvest';
    }
  }

  String get subtitle {
    switch (this) {
      case FarmGrowthStage.seed:
        return 'Benih baru ditanam';
      case FarmGrowthStage.sprout:
        return 'Mulai berkecambah';
      case FarmGrowthStage.mature:
        return 'Daun & batang berkembang';
      case FarmGrowthStage.harvest:
        return 'Tanaman siap dipanen';
    }
  }

  FarmGrowthStage? get nextStage {
    switch (this) {
      case FarmGrowthStage.seed:
        return FarmGrowthStage.sprout;
      case FarmGrowthStage.sprout:
        return FarmGrowthStage.mature;
      case FarmGrowthStage.mature:
        return FarmGrowthStage.harvest;
      case FarmGrowthStage.harvest:
        return null;
    }
  }

  static FarmGrowthStage fromKey(String? raw) {
    final key = (raw ?? '').trim().toLowerCase();
    for (final v in FarmGrowthStage.values) {
      if (v.name == key) return v;
    }
    return FarmGrowthStage.seed;
  }
}

/// Jenis aktivitas perawatan pada lahan virtual SOLA FARM.
enum FarmCareActionType {
  water,
  fertilize,
  weed,
  inspect;

  String get label {
    switch (this) {
      case FarmCareActionType.water:
        return 'Siram';
      case FarmCareActionType.fertilize:
        return 'Pupuk';
      case FarmCareActionType.weed:
        return 'Gulma';
      case FarmCareActionType.inspect:
        return 'Periksa';
    }
  }

  String get description {
    switch (this) {
      case FarmCareActionType.water:
        return 'Gunakan 1 Water Point untuk menjaga kelembapan media.';
      case FarmCareActionType.fertilize:
        return 'Gunakan 5 SOLA Coins untuk memberi nutrisi seimbang.';
      case FarmCareActionType.weed:
        return 'Bersihkan gulma di sekitar pangkal tanaman.';
      case FarmCareActionType.inspect:
        return 'Periksa daun & batang dari gejala hama atau penyakit.';
    }
  }

  IconData get icon {
    switch (this) {
      case FarmCareActionType.water:
        return Icons.water_drop_rounded;
      case FarmCareActionType.fertilize:
        return Icons.science_rounded;
      case FarmCareActionType.weed:
        return Icons.content_cut_rounded;
      case FarmCareActionType.inspect:
        return Icons.search_rounded;
    }
  }
}

/// Spesifikasi edukatif & persyaratan pertumbuhan untuk 1 benih virtual.
class FarmSeedSpec {
  final FarmSeedId id;
  final String shortDescription;
  final String basicCultivationInfo;
  final String careNeeds;
  final Color accentColor;
  final Color tintColor;
  final int unlockCostCoins;
  final int harvestRewardXp;
  final int harvestRewardCoins;
  final int requiredWaterPerStage;
  final int requiredQuizPerStage;

  const FarmSeedSpec({
    required this.id,
    required this.shortDescription,
    required this.basicCultivationInfo,
    required this.careNeeds,
    required this.accentColor,
    required this.tintColor,
    required this.unlockCostCoins,
    required this.harvestRewardXp,
    required this.harvestRewardCoins,
    this.requiredWaterPerStage = 1,
    this.requiredQuizPerStage = 1,
  });

  String get name => id.displayName;
}

/// Syarat konkret untuk naik dari satu tahap pertumbuhan ke tahap berikutnya.
class StageAdvancementRequirement {
  final int requiredWaterCount;
  final int requiredFertilizeCount;
  final int requiredWeedCount;
  final int requiredInspectCount;
  final int requiredQuizPassed;
  final String requiredQuizHint;

  const StageAdvancementRequirement({
    this.requiredWaterCount = 0,
    this.requiredFertilizeCount = 0,
    this.requiredWeedCount = 0,
    this.requiredInspectCount = 0,
    this.requiredQuizPassed = 0,
    this.requiredQuizHint = '',
  });
}

/// Tanaman virtual yang sedang ditanam pada lahan My Farm.
class FarmActivePlant {
  final String instanceId;
  final FarmSeedId seedId;
  final FarmGrowthStage stage;
  final DateTime plantedAt;
  final int waterCount;
  final int fertilizeCount;
  final int weedCount;
  final int inspectCount;
  final int quizzesPassedInCycle;
  final bool hasWeeds;
  final bool needsInspection;
  final bool isHarvested;
  final String lastConditionMessage;

  const FarmActivePlant({
    required this.instanceId,
    required this.seedId,
    required this.stage,
    required this.plantedAt,
    this.waterCount = 0,
    this.fertilizeCount = 0,
    this.weedCount = 0,
    this.inspectCount = 0,
    this.quizzesPassedInCycle = 0,
    this.hasWeeds = false,
    this.needsInspection = false,
    this.isHarvested = false,
    this.lastConditionMessage = 'Benih baru ditanam. Siram untuk mulai tumbuh!',
  });

  int get totalCareActions =>
      waterCount + fertilizeCount + weedCount + inspectCount;

  /// Progress keseluruhan menuju panen (0.0–1.0) berbasis tahap & aktivitas.
  double get harvestProgress {
    if (isHarvested || stage == FarmGrowthStage.harvest) return 1.0;
    final base = stage.index / 3.0;
    final bonus = (totalCareActions.clamp(0, 6) / 6.0) * (1 / 6.0);
    return (base + bonus).clamp(0.05, 0.95);
  }

  FarmActivePlant copyWith({
    String? instanceId,
    FarmSeedId? seedId,
    FarmGrowthStage? stage,
    DateTime? plantedAt,
    int? waterCount,
    int? fertilizeCount,
    int? weedCount,
    int? inspectCount,
    int? quizzesPassedInCycle,
    bool? hasWeeds,
    bool? needsInspection,
    bool? isHarvested,
    String? lastConditionMessage,
  }) {
    return FarmActivePlant(
      instanceId: instanceId ?? this.instanceId,
      seedId: seedId ?? this.seedId,
      stage: stage ?? this.stage,
      plantedAt: plantedAt ?? this.plantedAt,
      waterCount: waterCount ?? this.waterCount,
      fertilizeCount: fertilizeCount ?? this.fertilizeCount,
      weedCount: weedCount ?? this.weedCount,
      inspectCount: inspectCount ?? this.inspectCount,
      quizzesPassedInCycle: quizzesPassedInCycle ?? this.quizzesPassedInCycle,
      hasWeeds: hasWeeds ?? this.hasWeeds,
      needsInspection: needsInspection ?? this.needsInspection,
      isHarvested: isHarvested ?? this.isHarvested,
      lastConditionMessage: lastConditionMessage ?? this.lastConditionMessage,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'instanceId': instanceId,
      'seedId': seedId.name,
      'stage': stage.name,
      'plantedAt': plantedAt.toIso8601String(),
      'waterCount': waterCount,
      'fertilizeCount': fertilizeCount,
      'weedCount': weedCount,
      'inspectCount': inspectCount,
      'quizzesPassedInCycle': quizzesPassedInCycle,
      'hasWeeds': hasWeeds,
      'needsInspection': needsInspection,
      'isHarvested': isHarvested,
      'lastConditionMessage': lastConditionMessage,
    };
  }

  factory FarmActivePlant.fromJson(Map<String, dynamic> json) {
    return FarmActivePlant(
      instanceId:
          json['instanceId']?.toString() ??
          'farm_${DateTime.now().millisecondsSinceEpoch}',
      seedId: FarmSeedId.fromKey(json['seedId']?.toString()),
      stage: FarmGrowthStage.fromKey(json['stage']?.toString()),
      plantedAt:
          DateTime.tryParse(json['plantedAt']?.toString() ?? '') ??
          DateTime.now(),
      waterCount: (json['waterCount'] as num?)?.toInt() ?? 0,
      fertilizeCount: (json['fertilizeCount'] as num?)?.toInt() ?? 0,
      weedCount: (json['weedCount'] as num?)?.toInt() ?? 0,
      inspectCount: (json['inspectCount'] as num?)?.toInt() ?? 0,
      quizzesPassedInCycle:
          (json['quizzesPassedInCycle'] as num?)?.toInt() ?? 0,
      hasWeeds: json['hasWeeds'] == true,
      needsInspection: json['needsInspection'] == true,
      isHarvested: json['isHarvested'] == true,
      lastConditionMessage:
          json['lastConditionMessage']?.toString() ??
          'Tanaman virtual siap dirawat.',
    );
  }
}

/// Materi edukasi pertanian beserta kuis singkatnya.
class FarmEducationTopic {
  final String id;
  final String category;
  final String title;
  final String summary;
  final List<String> keyPoints;
  final FarmQuizQuestion quiz;

  const FarmEducationTopic({
    required this.id,
    required this.category,
    required this.title,
    required this.summary,
    required this.keyPoints,
    required this.quiz,
  });
}

class FarmQuizQuestion {
  final String id;
  final String question;
  final List<String> options;
  final int correctIndex;
  final String explanation;
  final int rewardXp;
  final int rewardWater;
  final int rewardCoins;

  const FarmQuizQuestion({
    required this.id,
    required this.question,
    required this.options,
    required this.correctIndex,
    required this.explanation,
    this.rewardXp = 25,
    this.rewardWater = 2,
    this.rewardCoins = 10,
  });
}

/// Misi harian & mingguan pada SOLA FARM.
class FarmMission {
  final String id;
  final String title;
  final String description;
  final bool isWeekly;
  final int target;
  final int progress;
  final int rewardXp;
  final int rewardWater;
  final int rewardCoins;
  final bool isClaimed;

  const FarmMission({
    required this.id,
    required this.title,
    required this.description,
    this.isWeekly = false,
    required this.target,
    this.progress = 0,
    required this.rewardXp,
    required this.rewardWater,
    required this.rewardCoins,
    this.isClaimed = false,
  });

  bool get isCompleted => progress >= target;
  bool get canClaim => isCompleted && !isClaimed;
  double get ratio => target <= 0 ? 1.0 : (progress / target).clamp(0.0, 1.0);

  FarmMission copyWith({int? progress, bool? isClaimed}) {
    return FarmMission(
      id: id,
      title: title,
      description: description,
      isWeekly: isWeekly,
      target: target,
      progress: progress ?? this.progress,
      rewardXp: rewardXp,
      rewardWater: rewardWater,
      rewardCoins: rewardCoins,
      isClaimed: isClaimed ?? this.isClaimed,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'progress': progress,
      'isClaimed': isClaimed,
    };
  }
}

/// Badge pencapaian pada SOLA FARM.
enum FarmBadgeId {
  firstPlant,
  quizScholar,
  diligentCaretaker,
  firstHarvest,
  masterFarmer;

  String get title {
    switch (this) {
      case FarmBadgeId.firstPlant:
        return 'Penanam Pertama';
      case FarmBadgeId.quizScholar:
        return 'Pelajar Agronomi';
      case FarmBadgeId.diligentCaretaker:
        return 'Perawat Rajin';
      case FarmBadgeId.firstHarvest:
        return 'Panen Pertama';
      case FarmBadgeId.masterFarmer:
        return 'Petani Virtual Andal';
    }
  }

  String get description {
    switch (this) {
      case FarmBadgeId.firstPlant:
        return 'Menanam benih pertama di lahan virtual SOLA FARM.';
      case FarmBadgeId.quizScholar:
        return 'Menjawab benar minimal 3 kuis edukasi pertanian.';
      case FarmBadgeId.diligentCaretaker:
        return 'Menyelesaikan minimal 5 aktivitas perawatan tanaman.';
      case FarmBadgeId.firstHarvest:
        return 'Berhasil memanen tanaman virtual pertama kali.';
      case FarmBadgeId.masterFarmer:
        return 'Berhasil menyelesaikan 3 siklus panen virtual.';
    }
  }

  IconData get icon {
    switch (this) {
      case FarmBadgeId.firstPlant:
        return Icons.spa_rounded;
      case FarmBadgeId.quizScholar:
        return Icons.school_rounded;
      case FarmBadgeId.diligentCaretaker:
        return Icons.water_drop_rounded;
      case FarmBadgeId.firstHarvest:
        return Icons.emoji_events_rounded;
      case FarmBadgeId.masterFarmer:
        return Icons.workspace_premium_rounded;
    }
  }

  static FarmBadgeId? tryFromKey(String? raw) {
    final key = (raw ?? '').trim().toLowerCase();
    for (final v in FarmBadgeId.values) {
      if (v.name.toLowerCase() == key) return v;
    }
    return null;
  }
}

/// Riwayat satu siklus panen virtual yang selesai.
class FarmHarvestLog {
  final String instanceId;
  final FarmSeedId seedId;
  final DateTime harvestedAt;
  final int earnedXp;
  final int earnedCoins;
  final int totalCareActions;

  const FarmHarvestLog({
    required this.instanceId,
    required this.seedId,
    required this.harvestedAt,
    required this.earnedXp,
    required this.earnedCoins,
    required this.totalCareActions,
  });

  Map<String, dynamic> toJson() {
    return {
      'instanceId': instanceId,
      'seedId': seedId.name,
      'harvestedAt': harvestedAt.toIso8601String(),
      'earnedXp': earnedXp,
      'earnedCoins': earnedCoins,
      'totalCareActions': totalCareActions,
    };
  }

  factory FarmHarvestLog.fromJson(Map<String, dynamic> json) {
    return FarmHarvestLog(
      instanceId: json['instanceId']?.toString() ?? '',
      seedId: FarmSeedId.fromKey(json['seedId']?.toString()),
      harvestedAt:
          DateTime.tryParse(json['harvestedAt']?.toString() ?? '') ??
          DateTime.now(),
      earnedXp: (json['earnedXp'] as num?)?.toInt() ?? 0,
      earnedCoins: (json['earnedCoins'] as num?)?.toInt() ?? 0,
      totalCareActions: (json['totalCareActions'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Efek visual animasi untuk 6 aktivitas utama di panggung SOLA FARM.
enum FarmVisualEffectType {
  plant,
  water,
  fertilize,
  weed,
  inspect,
  harvest;

  String get label {
    switch (this) {
      case FarmVisualEffectType.plant:
        return 'Benih Ditanam!';
      case FarmVisualEffectType.water:
        return 'Disiram Segar!';
      case FarmVisualEffectType.fertilize:
        return 'Pupuk Diberikan!';
      case FarmVisualEffectType.weed:
        return 'Gulma Bersih!';
      case FarmVisualEffectType.inspect:
        return 'Kondisi Diperiksa!';
      case FarmVisualEffectType.harvest:
        return 'Panen Berhasil!';
    }
  }
}

/// State persisten lengkap SOLA FARM.
class SolaFarmState {
  static const int xpPerLevel = 100;

  final int waterPoints;
  final int xp;
  final int solaCoins;
  final Set<FarmSeedId> unlockedSeeds;
  final FarmActivePlant? activePlant;
  final Set<String> readTopicIds;
  final Set<String> answeredQuizIds;
  final Map<String, int> quizAttemptCounts;
  final int totalCareActionsAllTime;
  final Map<String, int> missionProgressMap;
  final Set<String> claimedMissionIds;
  final Set<FarmBadgeId> earnedBadges;
  final List<FarmHarvestLog> harvestHistory;
  final Set<String> harvestedInstanceIds;
  final String missionDateKey;

  const SolaFarmState({
    this.waterPoints = 5,
    this.xp = 0,
    this.solaCoins = 25,
    this.unlockedSeeds = const {
      FarmSeedId.cabai,
      FarmSeedId.tomat,
      FarmSeedId.selada,
    },
    this.activePlant,
    this.readTopicIds = const {},
    this.answeredQuizIds = const {},
    this.quizAttemptCounts = const {},
    this.totalCareActionsAllTime = 0,
    this.missionProgressMap = const {},
    this.claimedMissionIds = const {},
    this.earnedBadges = const {},
    this.harvestHistory = const [],
    this.harvestedInstanceIds = const {},
    this.missionDateKey = '',
  });

  int get level => 1 + (xp ~/ xpPerLevel);
  int get xpInCurrentLevel => xp % xpPerLevel;
  double get levelProgress => (xpInCurrentLevel / xpPerLevel).clamp(0.0, 1.0);

  SolaFarmState copyWith({
    int? waterPoints,
    int? xp,
    int? solaCoins,
    Set<FarmSeedId>? unlockedSeeds,
    FarmActivePlant? activePlant,
    bool clearActivePlant = false,
    Set<String>? readTopicIds,
    Set<String>? answeredQuizIds,
    Map<String, int>? quizAttemptCounts,
    int? totalCareActionsAllTime,
    Map<String, int>? missionProgressMap,
    Set<String>? claimedMissionIds,
    Set<FarmBadgeId>? earnedBadges,
    List<FarmHarvestLog>? harvestHistory,
    Set<String>? harvestedInstanceIds,
    String? missionDateKey,
  }) {
    return SolaFarmState(
      waterPoints: waterPoints ?? this.waterPoints,
      xp: xp ?? this.xp,
      solaCoins: solaCoins ?? this.solaCoins,
      unlockedSeeds: unlockedSeeds ?? this.unlockedSeeds,
      activePlant: clearActivePlant ? null : (activePlant ?? this.activePlant),
      readTopicIds: readTopicIds ?? this.readTopicIds,
      answeredQuizIds: answeredQuizIds ?? this.answeredQuizIds,
      quizAttemptCounts: quizAttemptCounts ?? this.quizAttemptCounts,
      totalCareActionsAllTime:
          totalCareActionsAllTime ?? this.totalCareActionsAllTime,
      missionProgressMap: missionProgressMap ?? this.missionProgressMap,
      claimedMissionIds: claimedMissionIds ?? this.claimedMissionIds,
      earnedBadges: earnedBadges ?? this.earnedBadges,
      harvestHistory: harvestHistory ?? this.harvestHistory,
      harvestedInstanceIds: harvestedInstanceIds ?? this.harvestedInstanceIds,
      missionDateKey: missionDateKey ?? this.missionDateKey,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'waterPoints': waterPoints,
      'xp': xp,
      'solaCoins': solaCoins,
      'unlockedSeeds': unlockedSeeds.map((e) => e.name).toList(),
      if (activePlant != null) 'activePlant': activePlant!.toJson(),
      'readTopicIds': readTopicIds.toList(),
      'answeredQuizIds': answeredQuizIds.toList(),
      'quizAttemptCounts': quizAttemptCounts,
      'totalCareActionsAllTime': totalCareActionsAllTime,
      'missionProgressMap': missionProgressMap,
      'claimedMissionIds': claimedMissionIds.toList(),
      'earnedBadges': earnedBadges.map((e) => e.name).toList(),
      'harvestHistory': harvestHistory.map((e) => e.toJson()).toList(),
      'harvestedInstanceIds': harvestedInstanceIds.toList(),
      'missionDateKey': missionDateKey,
    };
  }

  factory SolaFarmState.fromJson(Map<String, dynamic> json) {
    final unlocked = <FarmSeedId>{
      FarmSeedId.cabai,
      FarmSeedId.tomat,
      FarmSeedId.selada,
    };
    if (json['unlockedSeeds'] is List) {
      for (final raw in json['unlockedSeeds'] as List) {
        unlocked.add(FarmSeedId.fromKey(raw?.toString()));
      }
    }

    FarmActivePlant? plant;
    if (json['activePlant'] is Map) {
      plant = FarmActivePlant.fromJson(
        Map<String, dynamic>.from(json['activePlant'] as Map),
      );
    }

    final missionProgress = <String, int>{};
    if (json['missionProgressMap'] is Map) {
      (json['missionProgressMap'] as Map).forEach((k, v) {
        missionProgress[k.toString()] = (v as num?)?.toInt() ?? 0;
      });
    }

    final badges = <FarmBadgeId>{};
    if (json['earnedBadges'] is List) {
      for (final raw in json['earnedBadges'] as List) {
        final parsed = FarmBadgeId.tryFromKey(raw?.toString());
        if (parsed != null) badges.add(parsed);
      }
    }

    final harvests = <FarmHarvestLog>[];
    if (json['harvestHistory'] is List) {
      for (final item in json['harvestHistory'] as List) {
        if (item is Map) {
          harvests.add(
            FarmHarvestLog.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    Set<String> readStringSet(Object? raw) {
      if (raw is! List) return const {};
      return raw.map((e) => e.toString()).where((e) => e.isNotEmpty).toSet();
    }

    final quizAttempts = <String, int>{};
    if (json['quizAttemptCounts'] is Map) {
      (json['quizAttemptCounts'] as Map).forEach((k, v) {
        final count = (v as num?)?.toInt() ?? 0;
        if (count > 0) quizAttempts[k.toString()] = count;
      });
    }

    return SolaFarmState(
      waterPoints: (json['waterPoints'] as num?)?.toInt() ?? 5,
      xp: (json['xp'] as num?)?.toInt() ?? 0,
      solaCoins: (json['solaCoins'] as num?)?.toInt() ?? 25,
      unlockedSeeds: unlocked,
      activePlant: plant,
      readTopicIds: readStringSet(json['readTopicIds']),
      answeredQuizIds: readStringSet(json['answeredQuizIds']),
      quizAttemptCounts: quizAttempts,
      totalCareActionsAllTime:
          (json['totalCareActionsAllTime'] as num?)?.toInt() ?? 0,
      missionProgressMap: missionProgress,
      claimedMissionIds: readStringSet(json['claimedMissionIds']),
      earnedBadges: badges,
      harvestHistory: harvests,
      harvestedInstanceIds: readStringSet(json['harvestedInstanceIds']),
      missionDateKey: json['missionDateKey']?.toString() ?? '',
    );
  }
}
