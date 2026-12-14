// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/core/theme/solaterra_design_system.dart';
import 'package:solaterra/features/solafarm/data/solafarm_catalog.dart';
import 'package:solaterra/features/solafarm/models/solafarm_models.dart';
import 'package:solaterra/features/solafarm/services/solafarm_controller.dart';
import 'package:solaterra/features/solafarm/widgets/solafarm_scene_widget.dart';

/// Halaman utama **SOLAFARM** ("Your Virtual Farming Journey").
///
/// Menyediakan 5 bagian internal tanpa menambah tab utama SOLATERRA:
/// 1. My Farm — lahan virtual, pemilihan benih, perawatan, pertumbuhan & panen.
/// 2. Learn — 8 materi edukasi pertanian & kuis agronomi interaktif.
/// 3. Missions — misi harian & mingguan dengan klaim hadiah satu kali.
/// 4. Achievements — level, XP, SOLA Coins, Water Points, badges & riwayat panen.
/// 5. Community — tampilan Coming Soon tanpa backend.
class SolaFarmPage extends StatefulWidget {
  final SolaFarmController? controller;

  const SolaFarmPage({super.key, this.controller});

  @override
  State<SolaFarmPage> createState() => _SolaFarmPageState();
}

class _SolaFarmPageState extends State<SolaFarmPage> {
  static const Color _forestGreen = Color(0xFFD97706);
  static const Color _cream = Color(0xFFFFFFFF);
  static const Color _soilBrown = Color(0xFF8B5E3C);

  late final SolaFarmController _controller;
  late final bool _ownsController;
  int _selectedSection = 0;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? SolaFarmController();
    _controller.initialize();
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  void _showFeedback(SolaFarmActionFeedback fb) {
    if (!mounted) return;
    final extra = <String>[];
    if (fb.leveledUp) extra.add('Naik ke Level ${_controller.state.level}!');
    if (fb.newBadges.isNotEmpty) {
      extra.add(
        'Badge baru: ${fb.newBadges.map((b) => b.title).join(', ')}',
      );
    }
    final text = extra.isEmpty ? fb.message : '${fb.message} • ${extra.join(' • ')}';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          backgroundColor: fb.success ? _forestGreen : const Color(0xFFC62828),
        ),
      );
  }

  Future<void> _handleHarvest() async {
    final fb = await _controller.harvestActivePlant();
    _showFeedback(fb);
    if (!fb.success || fb.harvestLog == null || !mounted) return;

    final log = fb.harvestLog!;
    final spec = SolaFarmCatalog.seedById(log.seedId);

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            const Icon(
              Icons.celebration_rounded,
              color: Color(0xFFD97706),
              size: 26,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Panen ${spec.name} Berhasil!',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: _forestGreen,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Ringkasan perjalanan penanaman virtual Anda:',
              style: TextStyle(fontSize: 12.5, color: Colors.black54),
            ),
            const SizedBox(height: 10),
            Text('• Komoditas: ${spec.name}'),
            Text('• Total aktivitas perawatan: ${log.totalCareActions}x'),
            Text('• Reward: +${log.earnedXp} XP, +${log.earnedCoins} SOLA Coins, +2 Water Points'),
            if (fb.newBadges.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '• Badge terbuka: ${fb.newBadges.map((b) => b.title).join(', ')}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: _forestGreen,
                  ),
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup'),
          ),
          ElevatedButton(
            key: const Key('solafarm_replant_dialog_button'),
            onPressed: () async {
              Navigator.pop(ctx);
              await _controller.startNewCycle();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: _forestGreen,
              foregroundColor: Colors.white,
            ),
            child: const Text('Tanam Kembali'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final state = _controller.state;
        final palette = SolaterraModulePalette.of(SolaterraModuleId.solafarm);

        return Scaffold(
          extendBodyBehindAppBar: true,
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            foregroundColor: palette.primary,
            elevation: 0,
            title: Row(
              children: [
                SolaterraShapedLogo(
                  assetPath: palette.assetPath,
                  width: 30,
                  height: 30,
                  shadowColor: palette.primary,
                  shadowOpacity: 0.24,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'SOLAFARM',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                          color: palette.primary,
                        ),
                      ),
                      const Text(
                        'Your Virtual Farming Journey',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: Colors.black54,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          body: SolaterraGlassBackground(
            palette: palette,
            child: SafeArea(
              child: _controller.isLoading
                  ? Center(
                      child: CircularProgressIndicator(color: palette.primary),
                    )
                  : Column(
                      children: [
                        _buildResourceStrip(state),
                        const SizedBox(height: 8),
                        _buildSectionTabs(),
                        const SizedBox(height: 6),
                        Expanded(
                          child: switch (_selectedSection) {
                            0 => _buildMyFarmTab(state),
                            1 => _buildLearnTab(state),
                            2 => _buildMissionsTab(),
                            3 => _buildAchievementsTab(state),
                            _ => _buildCommunityTab(),
                          },
                        ),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildResourceStrip(SolaFarmState state) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(
            child: _resourceChip(
              key: const Key('solafarm_water_badge'),
              icon: Icons.water_drop_rounded,
              label: '${state.waterPoints} Water',
              color: const Color(0xFF0284C7),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _resourceChip(
              key: const Key('solafarm_coins_badge'),
              icon: Icons.monetization_on_rounded,
              label: '${state.solaCoins} Coins',
              color: const Color(0xFFD97706),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _resourceChip(
              key: const Key('solafarm_level_badge'),
              icon: Icons.star_rounded,
              label: 'Lv.${state.level} • ${state.xp} XP',
              color: _forestGreen,
            ),
          ),
        ],
      ),
    );
  }

  Widget _resourceChip({
    Key? key,
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.20)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTabs() {
    const items = [
      (0, 'My Farm', Icons.grass_rounded),
      (1, 'Learn', Icons.menu_book_rounded),
      (2, 'Missions', Icons.flag_rounded),
      (3, 'Achievements', Icons.emoji_events_rounded),
      (4, 'Community', Icons.groups_rounded),
    ];

    return SizedBox(
      height: 40,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, index) {
          final (tabIndex, label, icon) = items[index];
          final selected = _selectedSection == tabIndex;
          return ChoiceChip(
            key: Key('solafarm_tab_$tabIndex'),
            selected: selected,
            onSelected: (_) => setState(() => _selectedSection = tabIndex),
            avatar: Icon(
              icon,
              size: 15,
              color: selected ? Colors.white : _forestGreen,
            ),
            label: Text(label),
            selectedColor: _forestGreen,
            backgroundColor: Colors.white,
            labelStyle: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : _forestGreen,
            ),
            showCheckmark: false,
          );
        },
      ),
    );
  }

  // ===========================================================================
  // 1. MY FARM TAB
  // ===========================================================================
  Widget _buildMyFarmTab(SolaFarmState state) {
    final plant = state.activePlant;
    final hasLivingPlant = plant != null && !plant.isHarvested;
    final missingReqs = _controller.missingStageRequirements();

    return ListView(
      key: const Key('solafarm_myfarm_list'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        // Fokus utama: Lahan Pertanian Virtual
        SolaFarmSceneWidget(
          plant: plant,
          activeEffect: _controller.lastVisualEffect,
          effectRevision: _controller.effectRevision,
        ),
        const SizedBox(height: 12),

        if (hasLivingPlant) ...[
          _buildStageTrackerCard(plant, missingReqs),
          const SizedBox(height: 12),
          if (plant.stage == FarmGrowthStage.harvest)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                key: const Key('solafarm_harvest_button'),
                onPressed: _handleHarvest,
                icon: const Icon(Icons.agriculture_rounded),
                label: Text(
                  'Panen ${plant.seedId.displayName} Sekarang!',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFD97706),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            )
          else ...[
            _buildCareActionsCard(),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                key: const Key('solafarm_advance_stage_button'),
                onPressed: _controller.canAdvanceStage
                    ? () async => _showFeedback(await _controller.advanceStage())
                    : null,
                icon: const Icon(Icons.upgrade_rounded),
                label: Text(
                  _controller.canAdvanceStage
                      ? 'Buka Tahap ${plant.stage.nextStage!.label}!'
                      : 'Lengkapi Syarat untuk Tahap ${plant.stage.nextStage!.label}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _forestGreen,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          _buildDailyProgressCard(),
        ] else ...[
          if (plant != null && plant.isHarvested) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.check_circle_rounded,
                    color: Color(0xFF1B7F46),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Panen selesai! Pilih benih baru di bawah untuk siklus berikutnya.',
                      style: TextStyle(fontSize: 12.5),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          _buildSeedPickerSection(state),
        ],
      ],
    );
  }

  Widget _buildStageTrackerCard(
    FarmActivePlant plant,
    List<String> missingReqs,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Progress Menuju Panen (${(plant.harvestProgress * 100).round()}%)',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: _forestGreen,
                  ),
                ),
              ),
              Text(
                'Tahap ${plant.stage.stageNumber}/4',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: _soilBrown,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: plant.harvestProgress,
              minHeight: 7,
              backgroundColor: _cream,
              valueColor: const AlwaysStoppedAnimation<Color>(_forestGreen),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: FarmGrowthStage.values.map((s) {
              final reached = s.index <= plant.stage.index;
              return Expanded(
                child: Column(
                  children: [
                    Icon(
                      reached
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      size: 16,
                      color: reached ? _forestGreen : Colors.black26,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      s.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: reached ? FontWeight.w700 : FontWeight.w500,
                        color: reached ? _forestGreen : Colors.black45,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          Text(
            plant.lastConditionMessage,
            style: const TextStyle(fontSize: 12, color: Colors.black87),
          ),
          if (missingReqs.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Syarat tahap berikutnya: ${missingReqs.join(' • ')}',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: _soilBrown,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCareActionsCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Aktivitas Perawatan',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: _forestGreen,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: FarmCareActionType.values.map((action) {
              final costLabel = switch (action) {
                FarmCareActionType.water => '1 Water',
                FarmCareActionType.fertilize => '5 Coins',
                FarmCareActionType.weed => 'Gratis',
                FarmCareActionType.inspect => 'Gratis',
              };
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Material(
                    color: _cream,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      key: Key('solafarm_care_${action.name}'),
                      borderRadius: BorderRadius.circular(14),
                      onTap: () async {
                        final fb = await _controller.performCare(action);
                        _showFeedback(fb);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 10,
                          horizontal: 4,
                        ),
                        child: Column(
                          children: [
                            Icon(action.icon, color: _forestGreen, size: 22),
                            const SizedBox(height: 4),
                            Text(
                              action.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: _forestGreen,
                              ),
                            ),
                            Text(
                              costLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 9.5,
                                color: Colors.black54,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildDailyProgressCard() {
    final done = _controller.completedDailyMissionCount;
    final total = _controller.totalDailyMissionCount;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          const Icon(Icons.flag_rounded, color: _forestGreen),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Aktivitas Harian',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: _forestGreen,
                  ),
                ),
                Text(
                  '$done / $total misi harian selesai • Kunjungi tab Learn & Missions untuk ekstra Water Points.',
                  style: const TextStyle(fontSize: 11.5, color: Colors.black54),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => setState(() => _selectedSection = 2),
            child: const Text('Misi'),
          ),
        ],
      ),
    );
  }

  Widget _buildSeedPickerSection(SolaFarmState state) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Pilih Benih untuk Ditanam (5 Tanaman Awal)',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: _forestGreen,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Tanaman virtual ini merupakan simulasi edukasi dan terpisah dari data nyata SOLAGROW.',
          style: TextStyle(fontSize: 11.5, color: Colors.black54),
        ),
        const SizedBox(height: 10),
        for (final spec in SolaFarmCatalog.seeds)
          _buildSeedCard(
            spec: spec,
            isUnlocked: state.unlockedSeeds.contains(spec.id),
          ),
      ],
    );
  }

  Widget _buildSeedCard({
    required FarmSeedSpec spec,
    required bool isUnlocked,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: spec.accentColor.withValues(alpha: 0.22)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: spec.tintColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.eco_rounded, color: spec.accentColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        spec.name,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: spec.accentColor,
                        ),
                      ),
                      Text(
                        spec.shortDescription,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                isUnlocked
                    ? ElevatedButton(
                        key: Key('solafarm_plant_seed_${spec.id.name}'),
                        onPressed: () async {
                          final fb = await _controller.plantSeed(spec.id);
                          _showFeedback(fb);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _forestGreen,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Tanam',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      )
                    : OutlinedButton(
                        key: Key('solafarm_unlock_seed_${spec.id.name}'),
                        onPressed: () async {
                          final fb = await _controller.unlockSeed(spec.id);
                          _showFeedback(fb);
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFD97706),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          '${spec.unlockCostCoins} Coins',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Budidaya: ${spec.basicCultivationInfo}',
              style: const TextStyle(fontSize: 11.5, color: Colors.black54),
            ),
            const SizedBox(height: 2),
            Text(
              'Perawatan: ${spec.careNeeds}',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: _soilBrown,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // 2. LEARN TAB (8 MATERI + KUIS)
  // ===========================================================================
  Widget _buildLearnTab(SolaFarmState state) {
    return ListView.separated(
      key: const Key('solafarm_learn_list'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      itemCount: SolaFarmCatalog.educationTopics.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, index) {
        final topic = SolaFarmCatalog.educationTopics[index];
        final isRead = state.readTopicIds.contains(topic.id);
        final quizDone = state.answeredQuizIds.contains(topic.quiz.id);
        final attempts = state.quizAttemptCounts[topic.quiz.id] ?? 0;

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isRead
                  ? const Color(0xFF1B7F46).withValues(alpha: 0.22)
                  : Colors.black.withValues(alpha: 0.05),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF3EC),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      topic.category,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: _forestGreen,
                      ),
                    ),
                  ),
                  Container(
                    key: Key('solafarm_read_status_${topic.id}'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: isRead
                          ? const Color(0xFFE8F5E9)
                          : const Color(0xFFF3F4F6),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isRead
                              ? Icons.check_circle_rounded
                              : Icons.menu_book_outlined,
                          size: 12,
                          color: isRead
                              ? const Color(0xFF1B7F46)
                              : Colors.black54,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          isRead ? 'Sudah Dibaca' : 'Belum Dibaca',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: isRead
                                ? const Color(0xFF1B7F46)
                                : Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (quizDone)
                    const Icon(
                      Icons.verified_rounded,
                      size: 18,
                      color: Color(0xFF1B7F46),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                topic.title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: _forestGreen,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                topic.summary,
                style: const TextStyle(fontSize: 12.5, color: Colors.black87),
              ),
              if (attempts > 0) ...[
                const SizedBox(height: 4),
                Text(
                  'Riwayat kuis: $attempts percobaan${quizDone ? ' • Lulus' : ''}',
                  style: const TextStyle(fontSize: 11, color: Colors.black54),
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    key: Key('solafarm_read_${topic.id}'),
                    onPressed: () => _openMaterialReader(topic),
                    icon: Icon(
                      isRead ? Icons.auto_stories_rounded : Icons.menu_book_rounded,
                      size: 16,
                    ),
                    label: Text(isRead ? 'Baca Ulang' : 'Baca Materi'),
                  ),
                  ElevatedButton.icon(
                    key: Key('solafarm_open_quiz_${topic.quiz.id}'),
                    onPressed: () => _openQuizDialog(topic),
                    icon: const Icon(Icons.quiz_outlined, size: 16),
                    label: Text(quizDone ? 'Ulangi Kuis' : 'Jawab Kuis'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _forestGreen,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openMaterialReader(FarmEducationTopic topic) async {
    final alreadyRead = _controller.state.readTopicIds.contains(topic.id);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _EducationMaterialReaderSheet(
        topic: topic,
        initiallyRead: alreadyRead,
        onCompletedReading: () async {
          if (_controller.state.readTopicIds.contains(topic.id)) return;
          final fb = await _controller.markTopicRead(topic.id);
          if (mounted) _showFeedback(fb);
        },
        onOpenQuiz: () {
          Navigator.pop(ctx);
          _openQuizDialog(topic);
        },
      ),
    );
  }

  Future<void> _openQuizDialog(FarmEducationTopic topic) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => _SolaFarmQuizDialog(
        topic: topic,
        controller: _controller,
        onFeedback: _showFeedback,
      ),
    );
  }

  // ===========================================================================
  // 3. MISSIONS TAB
  // ===========================================================================
  Widget _buildMissionsTab() {
    final allMissions = _controller.missions;
    return ListView.separated(
      key: const Key('solafarm_missions_list'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      itemCount: allMissions.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, index) {
        final m = allMissions[index];
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: m.isWeekly
                          ? const Color(0xFFFEF3C7)
                          : const Color(0xFFEAF3EC),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      m.isWeekly ? 'Misi Mingguan' : 'Misi Harian',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: m.isWeekly
                            ? const Color(0xFFB45309)
                            : _forestGreen,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${m.progress.clamp(0, m.target)}/${m.target}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: _forestGreen,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                m.title,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: _forestGreen,
                ),
              ),
              Text(
                m.description,
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: m.ratio,
                  minHeight: 6,
                  backgroundColor: _cream,
                  valueColor: const AlwaysStoppedAnimation<Color>(_forestGreen),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Hadiah: +${m.rewardXp} XP • +${m.rewardWater} Water • +${m.rewardCoins} Coins',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: _soilBrown,
                      ),
                    ),
                  ),
                  ElevatedButton(
                    key: Key('solafarm_claim_${m.id}'),
                    onPressed: m.canClaim
                        ? () async =>
                            _showFeedback(await _controller.claimMission(m.id))
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _forestGreen,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      m.isClaimed
                          ? 'Diklaim'
                          : (m.isCompleted ? 'Klaim' : 'Berjalan'),
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  // ===========================================================================
  // 4. ACHIEVEMENTS TAB
  // ===========================================================================
  Widget _buildAchievementsTab(SolaFarmState state) {
    return ListView(
      key: const Key('solafarm_achievements_list'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [_forestGreen, Color(0xFF1A3E2B)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Level ${state.level}',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              Text(
                '${state.xpInCurrentLevel} / ${SolaFarmState.xpPerLevel} XP menuju Level ${state.level + 1} (Total ${state.xp} XP)',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.white.withValues(alpha: 0.85),
                ),
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: state.levelProgress,
                  minHeight: 8,
                  backgroundColor: Colors.white.withValues(alpha: 0.2),
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    Color(0xFFA7F3D0),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Koleksi Badges',
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            color: _forestGreen,
          ),
        ),
        const SizedBox(height: 8),
        for (final badge in FarmBadgeId.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: state.earnedBadges.contains(badge)
                          ? const Color(0xFFFEF3C7)
                          : const Color(0xFFF3F4F6),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      badge.icon,
                      color: state.earnedBadges.contains(badge)
                          ? const Color(0xFFD97706)
                          : Colors.black26,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          badge.title,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: _forestGreen,
                          ),
                        ),
                        Text(
                          badge.description,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    state.earnedBadges.contains(badge)
                        ? Icons.check_circle_rounded
                        : Icons.lock_outline_rounded,
                    color: state.earnedBadges.contains(badge)
                        ? const Color(0xFF1B7F46)
                        : Colors.black26,
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 14),
        Text(
          'Riwayat Panen Virtual (${state.harvestHistory.length})',
          style: const TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            color: _forestGreen,
          ),
        ),
        const SizedBox(height: 8),
        if (state.harvestHistory.isEmpty)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Text(
              'Belum ada panen virtual. Selesaikan perjalanan tanam di My Farm!',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
          )
        else
          for (final log in state.harvestHistory.take(10))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  '${log.seedId.displayName} • +${log.earnedXp} XP • +${log.earnedCoins} Coins (${log.totalCareActions} perawatan)',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: _forestGreen,
                  ),
                ),
              ),
            ),
      ],
    );
  }

  // ===========================================================================
  // 5. COMMUNITY TAB (COMING SOON)
  // ===========================================================================
  Widget _buildCommunityTab() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
          ),
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.groups_rounded, size: 48, color: _forestGreen),
              SizedBox(height: 12),
              Text(
                'Community — Coming Soon',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: _forestGreen,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'Ruang berbagi kebun virtual dan kolaborasi edukasi pertanian bersama pengguna SOLATERRA sedang disiapkan untuk tahap pengembangan berikutnya.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  color: Colors.black54,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Lembar baca materi edukasi SOLAFARM.
/// Status otomatis berubah menjadi "Sudah Dibaca" setelah pengguna menyelesaikan
/// pembacaan (menggulir sampai akhir materi atau membaca seluruh poin kunci),
/// tanpa memerlukan tombol manual "Tandai Sudah Dibaca".
class _EducationMaterialReaderSheet extends StatefulWidget {
  final FarmEducationTopic topic;
  final bool initiallyRead;
  final Future<void> Function() onCompletedReading;
  final VoidCallback onOpenQuiz;

  const _EducationMaterialReaderSheet({
    required this.topic,
    required this.initiallyRead,
    required this.onCompletedReading,
    required this.onOpenQuiz,
  });

  @override
  State<_EducationMaterialReaderSheet> createState() =>
      _EducationMaterialReaderSheetState();
}

class _EducationMaterialReaderSheetState
    extends State<_EducationMaterialReaderSheet> {
  static const Color _forestGreen = Color(0xFFD97706);

  final ScrollController _scrollController = ScrollController();
  late bool _isRead;
  bool _completionTriggered = false;
  double _scrollProgress = 0.0;
  final Set<int> _readPointIndices = <int>{};

  @override
  void initState() {
    super.initState();
    _isRead = widget.initiallyRead;
    if (_isRead) {
      _scrollProgress = 1.0;
      for (var i = 0; i < widget.topic.keyPoints.length; i++) {
        _readPointIndices.add(i);
      }
    }
    _scrollController.addListener(_handleScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
    final maxExtent = _scrollController.position.maxScrollExtent;
    if (maxExtent <= 0) return;
    final ratio = (_scrollController.offset / maxExtent).clamp(0.0, 1.0);
    if (ratio > _scrollProgress) {
      setState(() => _scrollProgress = ratio);
    }
    if (ratio >= 0.88 && !_isRead) {
      _completeReadingAutomatically();
    }
  }

  void _togglePointRead(int index) {
    if (_readPointIndices.contains(index)) return;
    setState(() {
      _readPointIndices.add(index);
    });
    if (_readPointIndices.length >= widget.topic.keyPoints.length && !_isRead) {
      _completeReadingAutomatically();
    }
  }

  Future<void> _completeReadingAutomatically() async {
    if (_completionTriggered || _isRead) return;
    _completionTriggered = true;
    await widget.onCompletedReading();
    if (!mounted) return;
    setState(() {
      _isRead = true;
      _scrollProgress = 1.0;
    });
  }

  double get _overallProgress {
    if (_isRead) return 1.0;
    final totalPoints = widget.topic.keyPoints.length;
    final pointProgress = totalPoints == 0
        ? 0.0
        : (_readPointIndices.length / totalPoints).clamp(0.0, 1.0);
    return pointProgress > _scrollProgress ? pointProgress : _scrollProgress;
  }

  @override
  Widget build(BuildContext context) {
    final progress = _overallProgress;
    final percent = (progress * 100).round();

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.82,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.black12,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEAF3EC),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            widget.topic.category,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: _forestGreen,
                            ),
                          ),
                        ),
                        Container(
                          key: Key('solafarm_reader_status_${widget.topic.id}'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _isRead
                                ? const Color(0xFFE8F5E9)
                                : const Color(0xFFFFF8E1),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            _isRead ? 'Sudah Dibaca' : 'Progres Baca $percent%',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: _isRead
                                  ? const Color(0xFF1B7F46)
                                  : const Color(0xFFB45309),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const Key('solafarm_reader_close'),
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, size: 20),
                    tooltip: 'Tutup',
                  ),
                ],
              ),
              const SizedBox(height: 6),
              LinearProgressIndicator(
                value: progress,
                minHeight: 5,
                backgroundColor: const Color(0xFFE6ECE7),
                valueColor: AlwaysStoppedAnimation<Color>(
                  _isRead ? const Color(0xFF1B7F46) : _forestGreen,
                ),
                borderRadius: BorderRadius.circular(999),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView(
                  key: Key('solafarm_reader_scroll_${widget.topic.id}'),
                  controller: _scrollController,
                  children: [
                    Text(
                      widget.topic.title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: _forestGreen,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.topic.summary,
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: Colors.black87,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      _isRead
                          ? 'Poin Kunci Materi (Selesai Dipelajari)'
                          : 'Poin Kunci — Ketuk tiap poin atau gulir hingga akhir materi:',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _forestGreen,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (var i = 0; i < widget.topic.keyPoints.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: InkWell(
                          key: Key('solafarm_reader_point_${widget.topic.id}_$i'),
                          onTap: () => _togglePointRead(i),
                          borderRadius: BorderRadius.circular(14),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: (_isRead || _readPointIndices.contains(i))
                                  ? const Color(0xFFEAF6EE)
                                  : const Color(0xFFF7F8F5),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color:
                                    (_isRead || _readPointIndices.contains(i))
                                    ? const Color(0xFF1B7F46).withValues(
                                        alpha: 0.35,
                                      )
                                    : Colors.black12,
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  (_isRead || _readPointIndices.contains(i))
                                      ? Icons.check_circle_rounded
                                      : Icons.radio_button_unchecked_rounded,
                                  size: 18,
                                  color:
                                      (_isRead || _readPointIndices.contains(i))
                                      ? const Color(0xFF1B7F46)
                                      : Colors.black38,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    widget.topic.keyPoints[i],
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: Colors.black87,
                                      height: 1.45,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3F7F4),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _isRead
                                ? Icons.verified_rounded
                                : Icons.info_outline_rounded,
                            size: 18,
                            color: _forestGreen,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _isRead
                                  ? 'Status materi otomatis tercatat sebagai Sudah Dibaca. Lanjutkan ke kuis untuk menguji pemahaman!'
                                  : 'Selesaikan membaca seluruh poin di atas atau gulir hingga bawah agar status otomatis berubah menjadi Sudah Dibaca.',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.black87,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  key: Key('solafarm_reader_quiz_btn_${widget.topic.quiz.id}'),
                  onPressed: widget.onOpenQuiz,
                  icon: const Icon(Icons.quiz_outlined, size: 17),
                  label: const Text('Lanjut ke Kuis Materi'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _forestGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dialog kuis interaktif SOLAFARM yang mendukung pengulangan setelah salah,
/// menampilkan jawaban benar + penjelasan singkat, dan menjaga aturan anti-farming.
class _SolaFarmQuizDialog extends StatefulWidget {
  final FarmEducationTopic topic;
  final SolaFarmController controller;
  final void Function(SolaFarmActionFeedback) onFeedback;

  const _SolaFarmQuizDialog({
    required this.topic,
    required this.controller,
    required this.onFeedback,
  });

  @override
  State<_SolaFarmQuizDialog> createState() => _SolaFarmQuizDialogState();
}

class _SolaFarmQuizDialogState extends State<_SolaFarmQuizDialog> {
  static const Color _forestGreen = Color(0xFFD97706);

  int? _selectedIndex;
  SolaFarmActionFeedback? _result;
  bool _isSubmitting = false;

  Future<void> _selectOption(int index) async {
    if (_isSubmitting || _result != null) return;
    setState(() {
      _selectedIndex = index;
      _isSubmitting = true;
    });
    final fb = await widget.controller.submitQuizAnswer(
      quiz: widget.topic.quiz,
      selectedIndex: index,
    );
    if (!mounted) return;
    setState(() {
      _isSubmitting = false;
      _result = fb;
    });
    if (fb.success && fb.rewardGranted) {
      widget.onFeedback(fb);
    }
  }

  void _retry() {
    setState(() {
      _selectedIndex = null;
      _result = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final quiz = widget.topic.quiz;
    final attempts = widget.controller.state.quizAttemptCounts[quiz.id] ?? 0;
    final result = _result;

    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          Expanded(
            child: Text(
              'Kuis • ${widget.topic.category}',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: _forestGreen,
              ),
            ),
          ),
          if (attempts > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF3EC),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'Percobaan #$attempts',
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: _forestGreen,
                ),
              ),
            ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              quiz.question,
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < quiz.options.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SizedBox(
                  width: double.infinity,
                  child: _buildOptionButton(quiz, i),
                ),
              ),
            if (result != null) ...[
              const SizedBox(height: 6),
              Container(
                key: Key('solafarm_quiz_feedback_${quiz.id}'),
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: result.success
                      ? const Color(0xFFE8F5E9)
                      : const Color(0xFFFFEBEE),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: result.success
                        ? const Color(0xFF1B7F46).withValues(alpha: 0.35)
                        : const Color(0xFFC62828).withValues(alpha: 0.35),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      result.success
                          ? 'Jawaban Benar!'
                          : 'Belum Tepat — Anda Bisa Coba Lagi',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: result.success
                            ? const Color(0xFF1B7F46)
                            : const Color(0xFFB71C1C),
                      ),
                    ),
                    if (!result.success &&
                        (result.correctOptionText ?? '').isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Jawaban benar: ${result.correctOptionText}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1B5E20),
                        ),
                      ),
                    ],
                    if ((result.explanation ?? '').isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        result.explanation!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                    if (result.success) ...[
                      const SizedBox(height: 4),
                      Text(
                        result.message,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: _forestGreen,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        if (result == null)
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Tutup'),
          )
        else if (!result.success) ...[
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Tutup'),
          ),
          ElevatedButton.icon(
            key: Key('solafarm_quiz_retry_${quiz.id}'),
            onPressed: _retry,
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: const Text('Coba Lagi'),
            style: ElevatedButton.styleFrom(
              backgroundColor: _forestGreen,
              foregroundColor: Colors.white,
            ),
          ),
        ] else
          ElevatedButton(
            key: Key('solafarm_quiz_done_${quiz.id}'),
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: _forestGreen,
              foregroundColor: Colors.white,
            ),
            child: const Text('Selesai'),
          ),
      ],
    );
  }

  Widget _buildOptionButton(FarmQuizQuestion quiz, int index) {
    final result = _result;
    Color borderColor = Colors.black26;
    Color bgColor = Colors.white;
    Color fgColor = _forestGreen;

    if (result != null) {
      if (index == quiz.correctIndex) {
        borderColor = const Color(0xFF1B7F46);
        bgColor = const Color(0xFFE8F5E9);
        fgColor = const Color(0xFF1B5E20);
      } else if (index == _selectedIndex && !result.success) {
        borderColor = const Color(0xFFC62828);
        bgColor = const Color(0xFFFFEBEE);
        fgColor = const Color(0xFFB71C1C);
      }
    }

    return OutlinedButton(
      key: Key('solafarm_quiz_option_${quiz.id}_$index'),
      onPressed: result == null ? () => _selectOption(index) : null,
      style: OutlinedButton.styleFrom(
        alignment: Alignment.centerLeft,
        backgroundColor: bgColor,
        disabledBackgroundColor: bgColor,
        foregroundColor: fgColor,
        disabledForegroundColor: fgColor,
        side: BorderSide(color: borderColor, width: 1.2),
        padding: const EdgeInsets.all(12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Text(quiz.options[index], style: const TextStyle(fontSize: 12.5)),
    );
  }
}
