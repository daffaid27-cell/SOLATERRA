import 'package:flutter/foundation.dart';

import 'package:solaterra/features/solafarm/data/solafarm_catalog.dart';
import 'package:solaterra/features/solafarm/models/solafarm_models.dart';
import 'package:solaterra/features/solafarm/services/solafarm_storage_service.dart';

/// Hasil satu interaksi di SOLAFARM (dipakai UI untuk umpan balik & animasi).
class SolaFarmActionFeedback {
  final bool success;
  final String message;
  final FarmCareActionType? careAction;
  final FarmVisualEffectType? visualEffect;
  final bool leveledUp;
  final List<FarmBadgeId> newBadges;
  final FarmHarvestLog? harvestLog;
  final String? correctOptionText;
  final String? explanation;
  final int? attemptCount;
  final bool rewardGranted;

  const SolaFarmActionFeedback({
    required this.success,
    required this.message,
    this.careAction,
    this.visualEffect,
    this.leveledUp = false,
    this.newBadges = const [],
    this.harvestLog,
    this.correctOptionText,
    this.explanation,
    this.attemptCount,
    this.rewardGranted = false,
  });
}

/// Controller logika permainan edukatif **SOLAFARM**.
///
/// Mengatur:
/// - Pemilihan & pembukaan benih (5 komoditas awal).
/// - 4 tahap pertumbuhan yang terhubung pada aktivitas perawatan & kuis edukasi.
/// - Misi harian/mingguan dengan perlindungan anti-klaim-ganda.
/// - Water Points, XP & Level, SOLA Coins, dan Badges.
/// - Siklus panen tunggal per tanaman (tidak bisa dipanen berulang kali).
class SolaFarmController extends ChangeNotifier {
  final SolaFarmStorageService storage;
  final DateTime Function() _clock;

  SolaFarmState _state = const SolaFarmState();
  bool _isLoading = true;
  bool _isDisposed = false;
  FarmVisualEffectType? _lastVisualEffect;
  int _effectRevision = 0;

  SolaFarmController({
    this.storage = const SolaFarmStorageService(),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  SolaFarmState get state => _state;
  bool get isLoading => _isLoading;
  FarmVisualEffectType? get lastVisualEffect => _lastVisualEffect;
  int get effectRevision => _effectRevision;

  FarmVisualEffectType _effectFromCare(FarmCareActionType action) {
    switch (action) {
      case FarmCareActionType.water:
        return FarmVisualEffectType.water;
      case FarmCareActionType.fertilize:
        return FarmVisualEffectType.fertilize;
      case FarmCareActionType.weed:
        return FarmVisualEffectType.weed;
      case FarmCareActionType.inspect:
        return FarmVisualEffectType.inspect;
    }
  }

  List<FarmMission> get missions => SolaFarmCatalog.buildMissions(
    progressMap: _state.missionProgressMap,
    claimedIds: _state.claimedMissionIds,
  );

  int get completedDailyMissionCount =>
      missions.where((m) => !m.isWeekly && m.isCompleted).length;

  int get totalDailyMissionCount => missions.where((m) => !m.isWeekly).length;

  @override
  void notifyListeners() {
    if (_isDisposed) return;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }

  String _todayKey() {
    final now = _clock();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Future<void> initialize() async {
    final loaded = await storage.loadState();
    final today = _todayKey();

    var nextState = loaded;
    final isNewerDay = loaded.missionDateKey.isEmpty ||
        today.compareTo(loaded.missionDateKey) > 0;
    if (isNewerDay) {
      // Reset hanya misi harian saat tanggal benar-benar maju (tahan mundur jam perangkat);
      // pertahankan misi mingguan, XP, level, coins, badges, dan tanaman.
      final keptProgress = <String, int>{};
      final keptClaimed = <String>{};
      for (final entry in loaded.missionProgressMap.entries) {
        if (entry.key.startsWith('weekly_')) {
          keptProgress[entry.key] = entry.value;
        }
      }
      for (final id in loaded.claimedMissionIds) {
        if (id.startsWith('weekly_')) {
          keptClaimed.add(id);
        }
      }
      nextState = loaded.copyWith(
        missionProgressMap: keptProgress,
        claimedMissionIds: keptClaimed,
        missionDateKey: today,
      );
      await storage.saveState(nextState);
    }

    if (_isDisposed) return;
    _state = nextState;
    _isLoading = false;
    notifyListeners();
  }

  /// Membuka benih terkunci menggunakan SOLA Coins.
  Future<SolaFarmActionFeedback> unlockSeed(FarmSeedId seedId) async {
    if (_state.unlockedSeeds.contains(seedId)) {
      return SolaFarmActionFeedback(
        success: true,
        message: 'Benih ${seedId.displayName} sudah terbuka.',
      );
    }
    final spec = SolaFarmCatalog.seedById(seedId);
    if (_state.solaCoins < spec.unlockCostCoins) {
      return SolaFarmActionFeedback(
        success: false,
        message:
            'SOLA Coins belum cukup. Butuh ${spec.unlockCostCoins} SOLA Coins untuk membuka ${spec.name}.',
      );
    }

    _state = _state.copyWith(
      solaCoins: _state.solaCoins - spec.unlockCostCoins,
      unlockedSeeds: {..._state.unlockedSeeds, seedId},
    );
    await storage.saveState(_state);
    notifyListeners();
    return SolaFarmActionFeedback(
      success: true,
      message: 'Benih ${spec.name} berhasil dibuka!',
    );
  }

  /// Menanam benih pilihan pada lahan virtual.
  Future<SolaFarmActionFeedback> plantSeed(FarmSeedId seedId) async {
    if (!_state.unlockedSeeds.contains(seedId)) {
      return SolaFarmActionFeedback(
        success: false,
        message:
            'Benih ${seedId.displayName} belum dibuka. Buka terlebih dahulu dengan SOLA Coins.',
      );
    }
    final existing = _state.activePlant;
    if (existing != null && !existing.isHarvested) {
      return const SolaFarmActionFeedback(
        success: false,
        message: 'Selesaikan atau panen tanaman yang sedang tumbuh terlebih dahulu.',
      );
    }

    final now = _clock();
    final newPlant = FarmActivePlant(
      instanceId: 'farm_${seedId.name}_${now.microsecondsSinceEpoch}',
      seedId: seedId,
      stage: FarmGrowthStage.seed,
      plantedAt: now,
      lastConditionMessage:
          'Benih ${seedId.displayName} ditanam! Siram dan selesaikan 1 kuis untuk berkecambah.',
    );

    final prevLevel = _state.level;
    final newBadges = <FarmBadgeId>[];
    final badges = {..._state.earnedBadges};
    if (!badges.contains(FarmBadgeId.firstPlant)) {
      badges.add(FarmBadgeId.firstPlant);
      newBadges.add(FarmBadgeId.firstPlant);
    }

    _state = _state.copyWith(
      activePlant: newPlant,
      xp: _state.xp + 10,
      earnedBadges: badges,
    );
    _lastVisualEffect = FarmVisualEffectType.plant;
    _effectRevision++;
    await storage.saveState(_state);
    notifyListeners();

    return SolaFarmActionFeedback(
      success: true,
      message: 'Benih ${seedId.displayName} berhasil ditanam! (+10 XP)',
      visualEffect: FarmVisualEffectType.plant,
      leveledUp: _state.level > prevLevel,
      newBadges: newBadges,
      rewardGranted: true,
    );
  }

  /// Melakukan aktivitas perawatan (siram, pupuk, gulma, periksa).
  Future<SolaFarmActionFeedback> performCare(FarmCareActionType action) async {
    final plant = _state.activePlant;
    if (plant == null || plant.isHarvested) {
      return const SolaFarmActionFeedback(
        success: false,
        message: 'Belum ada tanaman di lahan. Pilih dan tanam benih terlebih dahulu.',
      );
    }
    if (plant.stage == FarmGrowthStage.harvest) {
      return const SolaFarmActionFeedback(
        success: false,
        message: 'Tanaman sudah siap dipanen! Tekan tombol Panen sekarang.',
      );
    }

    var waterPoints = _state.waterPoints;
    var coins = _state.solaCoins;
    var updatedPlant = plant;
    var message = '';
    var xpGain = 8;

    switch (action) {
      case FarmCareActionType.water:
        if (waterPoints < 1) {
          return const SolaFarmActionFeedback(
            success: false,
            message:
                'Water Points habis. Jawab kuis di tab Learn atau klaim misi untuk mendapatkan Water Points.',
          );
        }
        waterPoints -= 1;
        updatedPlant = plant.copyWith(
          waterCount: plant.waterCount + 1,
          lastConditionMessage:
              'Media lembap segar! Penyiraman tercatat (${plant.waterCount + 1}x).',
        );
        message = 'Tanaman disiram! (-1 Water Point, +8 XP)';
        break;
      case FarmCareActionType.fertilize:
        const fertilizerCost = 5;
        if (coins < fertilizerCost) {
          return const SolaFarmActionFeedback(
            success: false,
            message:
                'SOLA Coins tidak cukup (butuh 5 SOLA Coins untuk pupuk). Selesaikan kuis atau misi.',
          );
        }
        coins -= fertilizerCost;
        updatedPlant = plant.copyWith(
          fertilizeCount: plant.fertilizeCount + 1,
          lastConditionMessage:
              'Nutrisi seimbang diberikan! Pemupukan tercatat (${plant.fertilizeCount + 1}x).',
        );
        message = 'Pupuk diberikan! (-5 SOLA Coins, +10 XP)';
        xpGain = 10;
        break;
      case FarmCareActionType.weed:
        updatedPlant = plant.copyWith(
          weedCount: plant.weedCount + 1,
          hasWeeds: false,
          lastConditionMessage:
              'Gulma dibersihkan! Akar kini bebas persaingan nutrisi.',
        );
        message = 'Gulma berhasil dibersihkan! (+8 XP)';
        break;
      case FarmCareActionType.inspect:
        updatedPlant = plant.copyWith(
          inspectCount: plant.inspectCount + 1,
          needsInspection: false,
          lastConditionMessage:
              'Pemeriksaan selesai: daun & pangkal batang tampak terpantau baik.',
        );
        message = 'Kondisi & potensi hama diperiksa! (+8 XP)';
        break;
    }

    final prevLevel = _state.level;
    final nextProgress = Map<String, int>.from(_state.missionProgressMap);
    nextProgress['daily_care_3'] = (nextProgress['daily_care_3'] ?? 0) + 1;
    if (action == FarmCareActionType.water) {
      nextProgress['daily_water_plant'] =
          (nextProgress['daily_water_plant'] ?? 0) + 1;
    }
    if (action == FarmCareActionType.inspect) {
      nextProgress['daily_inspect_pest'] =
          (nextProgress['daily_inspect_pest'] ?? 0) + 1;
    }

    final totalCare = _state.totalCareActionsAllTime + 1;
    final badges = {..._state.earnedBadges};
    final newBadges = <FarmBadgeId>[];
    if (totalCare >= 5 && !badges.contains(FarmBadgeId.diligentCaretaker)) {
      badges.add(FarmBadgeId.diligentCaretaker);
      newBadges.add(FarmBadgeId.diligentCaretaker);
    }

    _state = _state.copyWith(
      waterPoints: waterPoints,
      solaCoins: coins,
      xp: _state.xp + xpGain,
      activePlant: updatedPlant,
      totalCareActionsAllTime: totalCare,
      missionProgressMap: nextProgress,
      earnedBadges: badges,
    );
    final visualEffect = _effectFromCare(action);
    _lastVisualEffect = visualEffect;
    _effectRevision++;
    await storage.saveState(_state);
    notifyListeners();

    return SolaFarmActionFeedback(
      success: true,
      message: message,
      careAction: action,
      visualEffect: visualEffect,
      leveledUp: _state.level > prevLevel,
      newBadges: newBadges,
      rewardGranted: true,
    );
  }

  /// Mengembalikan daftar syarat yang belum terpenuhi untuk naik tahap berikutnya.
  List<String> missingStageRequirements() {
    final plant = _state.activePlant;
    if (plant == null ||
        plant.isHarvested ||
        plant.stage == FarmGrowthStage.harvest) {
      return const [];
    }
    final req = SolaFarmCatalog.requirementForStage(plant.stage);
    final missing = <String>[];

    if (plant.waterCount < req.requiredWaterCount) {
      missing.add('Siram ${plant.waterCount}/${req.requiredWaterCount}x');
    }
    if (plant.fertilizeCount < req.requiredFertilizeCount) {
      missing.add('Pupuk ${plant.fertilizeCount}/${req.requiredFertilizeCount}x');
    }
    if (plant.weedCount < req.requiredWeedCount) {
      missing.add(
        'Bersihkan gulma ${plant.weedCount}/${req.requiredWeedCount}x',
      );
    }
    if (plant.inspectCount < req.requiredInspectCount) {
      missing.add(
        'Periksa hama ${plant.inspectCount}/${req.requiredInspectCount}x',
      );
    }
    final quizCount = _state.answeredQuizIds.length;
    if (quizCount < req.requiredQuizPassed) {
      missing.add('Kuis edukasi $quizCount/${req.requiredQuizPassed}');
    }
    return missing;
  }

  bool get canAdvanceStage {
    final plant = _state.activePlant;
    if (plant == null ||
        plant.isHarvested ||
        plant.stage == FarmGrowthStage.harvest) {
      return false;
    }
    return missingStageRequirements().isEmpty;
  }

  /// Membuka tahapan pertumbuhan berikutnya setelah seluruh syarat aktivitas & edukasi terpenuhi.
  Future<SolaFarmActionFeedback> advanceStage() async {
    final plant = _state.activePlant;
    if (plant == null || plant.isHarvested) {
      return const SolaFarmActionFeedback(
        success: false,
        message: 'Tidak ada tanaman aktif.',
      );
    }
    final next = plant.stage.nextStage;
    if (next == null) {
      return const SolaFarmActionFeedback(
        success: false,
        message: 'Tanaman sudah berada pada tahap siap panen.',
      );
    }
    final missing = missingStageRequirements();
    if (missing.isNotEmpty) {
      return SolaFarmActionFeedback(
        success: false,
        message: 'Lengkapi syarat dulu: ${missing.join(', ')}.',
      );
    }

    final prevLevel = _state.level;
    final updated = plant.copyWith(
      stage: next,
      hasWeeds: next == FarmGrowthStage.sprout,
      needsInspection: next == FarmGrowthStage.mature,
      lastConditionMessage: next == FarmGrowthStage.harvest
          ? 'Selamat! ${plant.seedId.displayName} siap dipanen!'
          : 'Tanaman berkembang ke tahap ${next.label} (${next.subtitle})!',
    );

    _state = _state.copyWith(
      activePlant: updated,
      xp: _state.xp + 20,
    );
    await storage.saveState(_state);
    notifyListeners();

    return SolaFarmActionFeedback(
      success: true,
      message: 'Tahap ${next.label} terbuka! (+20 XP)',
      leveledUp: _state.level > prevLevel,
    );
  }

  /// Menandai materi edukasi sudah dibaca (hadiah XP hanya diberikan sekali per topik).
  Future<SolaFarmActionFeedback> markTopicRead(String topicId) async {
    if (_state.readTopicIds.contains(topicId)) {
      return const SolaFarmActionFeedback(
        success: true,
        message: 'Materi ini sudah pernah Anda pelajari.',
      );
    }

    final prevLevel = _state.level;
    final nextProgress = Map<String, int>.from(_state.missionProgressMap);
    nextProgress['daily_read_topic'] =
        (nextProgress['daily_read_topic'] ?? 0) + 1;

    _state = _state.copyWith(
      readTopicIds: {..._state.readTopicIds, topicId},
      xp: _state.xp + 15,
      waterPoints: _state.waterPoints + 1,
      missionProgressMap: nextProgress,
    );
    await storage.saveState(_state);
    notifyListeners();

    return SolaFarmActionFeedback(
      success: true,
      message: 'Materi selesai dibaca! (+15 XP, +1 Water Point)',
      leveledUp: _state.level > prevLevel,
    );
  }

  /// Menilai jawaban kuis edukasi.
  /// - Jawaban salah tidak menghasilkan reward dan tetap boleh diulang.
  /// - Riwayat jumlah percobaan per kuis disimpan secara persisten.
  /// - Reward hanya diberikan sekali per ID kuis agar tidak bisa di-farming.
  Future<SolaFarmActionFeedback> submitQuizAnswer({
    required FarmQuizQuestion quiz,
    required int selectedIndex,
  }) async {
    final nextAttempts = Map<String, int>.from(_state.quizAttemptCounts);
    final attemptCount = (nextAttempts[quiz.id] ?? 0) + 1;
    nextAttempts[quiz.id] = attemptCount;

    final isCorrect = selectedIndex == quiz.correctIndex;
    final correctText =
        quiz.correctIndex >= 0 && quiz.correctIndex < quiz.options.length
        ? quiz.options[quiz.correctIndex]
        : '';

    if (!isCorrect) {
      _state = _state.copyWith(quizAttemptCounts: nextAttempts);
      await storage.saveState(_state);
      notifyListeners();
      return SolaFarmActionFeedback(
        success: false,
        message: 'Belum tepat. Jawaban benar: $correctText. ${quiz.explanation}',
        correctOptionText: correctText,
        explanation: quiz.explanation,
        attemptCount: attemptCount,
        rewardGranted: false,
      );
    }

    if (_state.answeredQuizIds.contains(quiz.id)) {
      _state = _state.copyWith(quizAttemptCounts: nextAttempts);
      await storage.saveState(_state);
      notifyListeners();
      return SolaFarmActionFeedback(
        success: true,
        message: 'Jawaban benar! (Reward kuis ini sudah pernah diterima.)',
        correctOptionText: correctText,
        explanation: quiz.explanation,
        attemptCount: attemptCount,
        rewardGranted: false,
      );
    }

    final prevLevel = _state.level;
    final nextAnswered = {..._state.answeredQuizIds, quiz.id};
    final nextProgress = Map<String, int>.from(_state.missionProgressMap);
    nextProgress['daily_quiz_3'] = (nextProgress['daily_quiz_3'] ?? 0) + 1;

    final badges = {..._state.earnedBadges};
    final newBadges = <FarmBadgeId>[];
    if (nextAnswered.length >= 3 && !badges.contains(FarmBadgeId.quizScholar)) {
      badges.add(FarmBadgeId.quizScholar);
      newBadges.add(FarmBadgeId.quizScholar);
    }

    final updatedPlant = _state.activePlant?.copyWith(
      quizzesPassedInCycle: _state.activePlant!.quizzesPassedInCycle + 1,
    );

    _state = _state.copyWith(
      answeredQuizIds: nextAnswered,
      quizAttemptCounts: nextAttempts,
      xp: _state.xp + quiz.rewardXp,
      waterPoints: _state.waterPoints + quiz.rewardWater,
      solaCoins: _state.solaCoins + quiz.rewardCoins,
      missionProgressMap: nextProgress,
      earnedBadges: badges,
      activePlant: updatedPlant,
    );
    await storage.saveState(_state);
    notifyListeners();

    return SolaFarmActionFeedback(
      success: true,
      message:
          'Benar! +${quiz.rewardXp} XP, +${quiz.rewardWater} Water Points, +${quiz.rewardCoins} SOLA Coins.',
      leveledUp: _state.level > prevLevel,
      newBadges: newBadges,
      correctOptionText: correctText,
      explanation: quiz.explanation,
      attemptCount: attemptCount,
      rewardGranted: true,
    );
  }

  /// Mengklaim hadiah misi jika syarat terpenuhi & belum pernah diklaim.
  Future<SolaFarmActionFeedback> claimMission(String missionId) async {
    final mission = missions.firstWhere(
      (m) => m.id == missionId,
      orElse: () => const FarmMission(
        id: '',
        title: '',
        description: '',
        target: 1,
        rewardXp: 0,
        rewardWater: 0,
        rewardCoins: 0,
      ),
    );
    if (mission.id.isEmpty) {
      return const SolaFarmActionFeedback(
        success: false,
        message: 'Misi tidak ditemukan.',
      );
    }
    if (mission.isClaimed) {
      return const SolaFarmActionFeedback(
        success: false,
        message: 'Hadiah misi ini sudah pernah diklaim.',
      );
    }
    if (!mission.isCompleted) {
      return const SolaFarmActionFeedback(
        success: false,
        message: 'Progress misi belum memenuhi syarat.',
      );
    }

    final prevLevel = _state.level;
    _state = _state.copyWith(
      xp: _state.xp + mission.rewardXp,
      waterPoints: _state.waterPoints + mission.rewardWater,
      solaCoins: _state.solaCoins + mission.rewardCoins,
      claimedMissionIds: {..._state.claimedMissionIds, missionId},
    );
    await storage.saveState(_state);
    notifyListeners();

    return SolaFarmActionFeedback(
      success: true,
      message:
          'Hadiah diklaim! +${mission.rewardXp} XP, +${mission.rewardWater} Water, +${mission.rewardCoins} Coins.',
      leveledUp: _state.level > prevLevel,
    );
  }

  /// Memanen tanaman pada tahap Harvest (hanya dapat dilakukan satu kali per instance tanaman).
  Future<SolaFarmActionFeedback> harvestActivePlant() async {
    final plant = _state.activePlant;
    if (plant == null) {
      return const SolaFarmActionFeedback(
        success: false,
        message: 'Belum ada tanaman di lahan.',
      );
    }
    if (plant.stage != FarmGrowthStage.harvest) {
      return const SolaFarmActionFeedback(
        success: false,
        message: 'Tanaman belum mencapai tahap Harvest.',
      );
    }
    if (plant.isHarvested ||
        _state.harvestedInstanceIds.contains(plant.instanceId)) {
      return const SolaFarmActionFeedback(
        success: false,
        message: 'Tanaman ini sudah dipanen. Mulai siklus tanam baru!',
      );
    }

    final spec = SolaFarmCatalog.seedById(plant.seedId);
    final prevLevel = _state.level;
    final log = FarmHarvestLog(
      instanceId: plant.instanceId,
      seedId: plant.seedId,
      harvestedAt: _clock(),
      earnedXp: spec.harvestRewardXp,
      earnedCoins: spec.harvestRewardCoins,
      totalCareActions: plant.totalCareActions,
    );

    final nextHistory = [log, ..._state.harvestHistory];
    final badges = {..._state.earnedBadges};
    final newBadges = <FarmBadgeId>[];
    if (!badges.contains(FarmBadgeId.firstHarvest)) {
      badges.add(FarmBadgeId.firstHarvest);
      newBadges.add(FarmBadgeId.firstHarvest);
    }
    if (nextHistory.length >= 3 && !badges.contains(FarmBadgeId.masterFarmer)) {
      badges.add(FarmBadgeId.masterFarmer);
      newBadges.add(FarmBadgeId.masterFarmer);
    }

    final nextProgress = Map<String, int>.from(_state.missionProgressMap);
    nextProgress['weekly_harvest_1'] =
        (nextProgress['weekly_harvest_1'] ?? 0) + 1;

    _state = _state.copyWith(
      xp: _state.xp + spec.harvestRewardXp,
      solaCoins: _state.solaCoins + spec.harvestRewardCoins,
      waterPoints: _state.waterPoints + 2,
      activePlant: plant.copyWith(
        isHarvested: true,
        lastConditionMessage:
            'Panen ${spec.name} selesai! Pilih benih baru untuk memulai siklus berikutnya.',
      ),
      harvestHistory: nextHistory,
      harvestedInstanceIds: {..._state.harvestedInstanceIds, plant.instanceId},
      earnedBadges: badges,
      missionProgressMap: nextProgress,
    );
    _lastVisualEffect = FarmVisualEffectType.harvest;
    _effectRevision++;
    await storage.saveState(_state);
    notifyListeners();

    return SolaFarmActionFeedback(
      success: true,
      message:
          'Panen ${spec.name} berhasil! +${spec.harvestRewardXp} XP, +${spec.harvestRewardCoins} SOLA Coins, +2 Water.',
      visualEffect: FarmVisualEffectType.harvest,
      leveledUp: _state.level > prevLevel,
      newBadges: newBadges,
      harvestLog: log,
      rewardGranted: true,
    );
  }

  /// Mengosongkan lahan setelah panen untuk memulai siklus penanaman baru.
  Future<void> startNewCycle() async {
    _state = _state.copyWith(clearActivePlant: true);
    await storage.saveState(_state);
    notifyListeners();
  }
}
