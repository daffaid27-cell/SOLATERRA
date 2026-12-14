import 'dart:convert';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
// ignore: depend_on_referenced_packages
import 'package:timezone/data/latest.dart' as tz;
// ignore: depend_on_referenced_packages
import 'package:timezone/timezone.dart' as tz;
import 'package:solaterra/core/constants/solaterra_assets.dart';
import 'package:solaterra/core/theme/solaterra_design_system.dart';
import 'package:solaterra/features/home/widgets/home_redesign_widgets.dart';
import 'package:solaterra/features/auth/models/auth_account.dart';
import 'package:solaterra/features/auth/pages/auth_gate.dart';
import 'package:solaterra/features/auth/services/auth_service.dart';
import 'package:solaterra/features/auth/services/supabase_config.dart';
import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';
import 'package:solaterra/features/cultivation_flow/models/cultivation_flow_state.dart';
import 'package:solaterra/features/cultivation_flow/models/solaterra_crop_catalog.dart';
import 'package:solaterra/features/cultivation_flow/pages/cultivation_flow_page.dart';
import 'package:solaterra/features/cultivation_flow/services/cultivation_context_service.dart';
import 'package:solaterra/features/cultivation_flow/services/cultivation_flow_evaluator.dart';
import 'package:solaterra/features/plants/pages/plant_detail_page.dart';
import 'package:solaterra/features/plants/pages/plants_catalog_page.dart';
import 'package:solaterra/features/profile/pages/profile_page.dart';
export 'package:solaterra/features/profile/pages/profile_page.dart';
import 'package:solaterra/features/solacare/pages/solacare_page.dart';
import 'package:solaterra/features/solaclimate/pages/solaclimate_page.dart';
import 'package:solaterra/features/solafarm/pages/solafarm_page.dart';
import 'package:solaterra/features/solagrow/models/solagrow_models.dart';
import 'package:solaterra/features/solagrow/pages/solagrow_redesign_page.dart';
import 'package:solaterra/features/solaseed/pages/solaseed_page.dart';
import 'package:solaterra/features/solasoil/pages/solasoil_page.dart';
import 'package:solaterra/features/solaspace/pages/solaspace_page.dart';
import 'package:solaterra/features/splash/pages/solaterra_splash_page.dart';
import 'package:solaterra/features/solaly/pages/solaly_page.dart';
import 'package:solaterra/features/solainsight/pages/solainsight_page.dart';
import 'package:solaterra/features/solainsight/services/dashboard_controller.dart';
import 'package:solaterra/features/solainsight/widgets/home_info_banner.dart';
import 'package:solaterra/features/solainsight/widgets/home_kpi_section.dart';
import 'package:solaterra/features/solainsight/widgets/home_quick_access_section.dart';
import 'package:solaterra/features/solainsight/widgets/home_recent_activity_section.dart';
import 'package:solaterra/features/solainsight/widgets/home_weather_summary_card.dart';

Widget buildSolaterraStagePage(CultivationStageId stage) {
  switch (stage) {
    case CultivationStageId.solaspace:
      return const SolaspacePage();
    case CultivationStageId.solaclimate:
      return const SolaclimatePage();
    case CultivationStageId.solaseed:
      return const SolaseedPage();
    case CultivationStageId.solasoil:
      return const SolasoilPage();
    case CultivationStageId.solagrow:
      return const SolagrowPage();
    case CultivationStageId.solacare:
      return const SolacarePage();
    case CultivationStageId.solaharvest:
      return const SolaharvestPage();
  }
}
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SupabaseConfig.initializeIfConfigured();
  runApp(const SolaterraApp());
}

const Color forestGreen = Color(0xFF24543A);
const Color leafGreen = Color(0xFF79A95B);
const Color tomatoRed = Color(0xFFD94B45);
const Color eggplantPurple = Color(0xFF80518D);
const Color potatoGold = Color(0xFFE6C77A);
const Color botanicalCream = Color(0xFFF4F1E7);

class SolaterraApp extends StatelessWidget {
  final DashboardController? dashboardController;
  final AuthGateway? authGateway;
  final CloudSyncService? cloudSyncService;
  final bool showSplash;
  final bool showWelcome;
  final Duration splashDuration;

  const SolaterraApp({
    super.key,
    this.dashboardController,
    this.authGateway,
    this.cloudSyncService,
    this.showSplash = true,
    this.showWelcome = true,
    this.splashDuration = const Duration(milliseconds: 2200),
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'SOLATERRA',
      theme: SolaterraTheme.buildLightTheme(),
      home: SolaterraSplashGate(
        enabled: showSplash,
        displayDuration: splashDuration,
        childBuilder: (_) => AuthGate(
          authGateway: authGateway ?? const SupabaseAuthGateway(),
          cloudSyncService: cloudSyncService ?? CloudSyncService.instance,
          enableWelcomeScreen: showWelcome,
          enableUiPreviewMode: SupabaseConfig.uiPreviewEnabled,
          authenticatedBuilder: (context, account, onLogout) => MainNavigation(
            dashboardController: dashboardController,
            authAccount: account,
            onLogout: onLogout,
          ),
        ),
      ),
    );
  }
}

class MainNavigation extends StatefulWidget {
  final DashboardController? dashboardController;
  final AuthAccount? authAccount;
  final Future<void> Function()? onLogout;

  const MainNavigation({
    super.key,
    this.dashboardController,
    this.authAccount,
    this.onLogout,
  });

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int selectedIndex = 0;
  late final DashboardController _dashboardController;
  late final bool _ownsDashboardController;

  @override
  void initState() {
    super.initState();
    _ownsDashboardController = widget.dashboardController == null;
    _dashboardController = widget.dashboardController ?? DashboardController();
    if (_ownsDashboardController ||
        (!_dashboardController.hasLoadedOnce && !_dashboardController.isLoading)) {
      _dashboardController.initialize();
    }
  }

  @override
  void dispose() {
    if (_ownsDashboardController) {
      _dashboardController.dispose();
    }
    super.dispose();
  }

  void _selectTab(int index) {
    final previousIndex = selectedIndex;
    setState(() {
      selectedIndex = index;
    });
    if (index != previousIndex && (index == 0 || index == 3)) {
      _dashboardController.refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final tabs = <Widget>[
      HomePage(
        controller: _dashboardController,
        authAccount: widget.authAccount,
        onOpenPlantsTab: () => _selectTab(1),
        onOpenCultivationTab: () => _selectTab(2),
        onOpenInsightTab: () => _selectTab(3),
        onOpenProfileTab: () => _selectTab(4),
      ),
      const PlantsPage(),
      CultivationPage(
        onOpenInsightTab: () => _selectTab(3),
      ),
      InsightPage(
        controller: _dashboardController,
        isActive: selectedIndex == 3,
      ),
      ProfilePage(
        authAccount: widget.authAccount,
        onLogout: widget.onLogout,
      ),
    ];

    return Scaffold(
      extendBody: true,
      backgroundColor: SolaterraColors.white,
      body: Stack(
        children: [
          IndexedStack(
            index: selectedIndex,
            children: List.generate(tabs.length, (index) {
              final isActive = index == selectedIndex;
              return AnimatedOpacity(
                opacity: isActive ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                child: tabs[index],
              );
            }),
          ),
          // Floating SOLALY AI Assistant di kanan bawah di atas bottom nav
          Positioned(
            right: 16,
            bottom: 92,
            child: SafeArea(
              top: false,
              child: SolalyFloatingAssistant(
                onTap: () {
                  Navigator.push(
                    context,
                    buildSolaterraPageRoute(const SolalyPage()),
                  ).then((_) {
                    if (mounted) _dashboardController.refresh();
                  });
                },
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SolaterraFloatingGlassNav(
        selectedIndex: selectedIndex,
        onDestinationSelected: _selectTab,
      ),
    );
  }
}

// =============================
// BERANDA
// =============================

class HomePage extends StatefulWidget {
  final DashboardController? controller;
  final AuthAccount? authAccount;
  final VoidCallback? onOpenPlantsTab;
  final VoidCallback? onOpenCultivationTab;
  final VoidCallback? onOpenInsightTab;
  final VoidCallback? onOpenProfileTab;

  const HomePage({
    super.key,
    this.controller,
    this.authAccount,
    this.onOpenPlantsTab,
    this.onOpenCultivationTab,
    this.onOpenInsightTab,
    this.onOpenProfileTab,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final DashboardController _controller;
  late final bool _ownsController;
  final CultivationContextService _contextService =
      const CultivationContextService();
  final CultivationFlowEvaluator _flowEvaluator =
      const CultivationFlowEvaluator();
  final TextEditingController _searchController = TextEditingController();
  CultivationContext _activeContext = const CultivationContext();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? DashboardController();
    if (_ownsController ||
        (!_controller.hasLoadedOnce && !_controller.isLoading)) {
      _controller.initialize();
    }
    _loadActiveContext();
  }

  Future<void> _loadActiveContext() async {
    final ctx = await _contextService.loadContext();
    if (!mounted) return;
    setState(() => _activeContext = ctx);
  }

  @override
  void dispose() {
    _searchController.dispose();
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  Future<void> _openModuleAndRefresh(Widget page) async {
    await Navigator.push(
      context,
      buildSolaterraPageRoute(page),
    );
    if (!mounted) return;
    await Future.wait([
      _controller.refresh(),
      _loadActiveContext(),
    ]);
  }

  void _openPlantProfile(SolaterraCropProfile profile) {
    Navigator.push(
      context,
      buildSolaterraPageRoute(
        SolaterraPlantDetailPage(
          cropId: profile.cropId,
          stagePageBuilder: buildSolaterraStagePage,
        ),
      ),
    ).then((_) {
      if (mounted) _controller.refresh();
    });
  }

  Key _shortcutKeyForStage(CultivationStageId stage) {
    switch (stage) {
      case CultivationStageId.solaspace:
        return const Key('home_shortcut_solaspace');
      case CultivationStageId.solaclimate:
        return const Key('home_shortcut_solaclimate');
      case CultivationStageId.solaseed:
        return const Key('home_shortcut_solaseed');
      case CultivationStageId.solasoil:
        return const Key('home_shortcut_solasoil');
      case CultivationStageId.solagrow:
        return const Key('home_shortcut_solagrow');
      case CultivationStageId.solacare:
        return const Key('home_shortcut_solacare');
      case CultivationStageId.solaharvest:
        return const Key('home_shortcut_solaharvest');
    }
  }

  Color _accentForStage(CultivationStageId stage) {
    switch (stage) {
      case CultivationStageId.solaspace:
        return const Color(0xFF1E8E5A); // Hijau + Kuning
      case CultivationStageId.solasoil:
        return const Color(0xFF8D481C); // Coklat + Hijau + Kuning
      case CultivationStageId.solaseed:
        return const Color(0xFF7C3AED); // Ungu + Oranye/Kuning
      case CultivationStageId.solagrow:
        return const Color(0xFF2E9E47); // Hijau + Kuning/Oranye + Coklat
      case CultivationStageId.solaclimate:
        return const Color(0xFF7C3AED); // Ungu + Kuning
      case CultivationStageId.solacare:
        return const Color(0xFFD9383A); // Hijau + Merah
      case CultivationStageId.solaharvest:
        return const Color(0xFFD97706); // Amber
    }
  }

  Color _pastelForStage(CultivationStageId stage) {
    switch (stage) {
      case CultivationStageId.solaspace:
        return const Color(0xFFE7F7E8);
      case CultivationStageId.solasoil:
        return const Color(0xFFF6EBE1);
      case CultivationStageId.solaseed:
        return const Color(0xFFF3ECFF);
      case CultivationStageId.solagrow:
        return const Color(0xFFE8F9E8);
      case CultivationStageId.solaclimate:
        return const Color(0xFFF2EBFF);
      case CultivationStageId.solacare:
        return const Color(0xFFE9F8EA);
      case CultivationStageId.solaharvest:
        return const Color(0xFFFEF6E6);
    }
  }

  List<Color> _gradientForStage(CultivationStageId stage) {
    switch (stage) {
      case CultivationStageId.solaspace:
        // Hijau & Kuning
        return const [Color(0xFFE4F7E6), Color(0xFFFFF4D8)];
      case CultivationStageId.solasoil:
        // Coklat, Hijau & Kuning
        return const [
          Color(0xFFF5E7DA),
          Color(0xFFFFF5DB),
          Color(0xFFE9F7E4),
        ];
      case CultivationStageId.solaseed:
        // Ungu, Oranye & Kuning
        return const [Color(0xFFF2EAFF), Color(0xFFFFF2DC)];
      case CultivationStageId.solagrow:
        // Hijau, Oranye/Kuning & Coklat
        return const [
          Color(0xFFE6F8E6),
          Color(0xFFFFF2DB),
          Color(0xFFF4E6DA),
        ];
      case CultivationStageId.solaclimate:
        // Ungu & Kuning
        return const [Color(0xFFF2EAFF), Color(0xFFFFF6D6)];
      case CultivationStageId.solacare:
        // Hijau & Merah
        return const [Color(0xFFE8F7E9), Color(0xFFFFE8E8)];
      case CultivationStageId.solaharvest:
        return const [Color(0xFFFEF4DC), Color(0xFFFFFBF0)];
    }
  }

  void _openInsightModule() {
    if (widget.onOpenInsightTab != null) {
      widget.onOpenInsightTab!();
      return;
    }
    _openModuleAndRefresh(SolainsightPage(controller: _controller));
  }

  @override
  Widget build(BuildContext context) {
    final displayName = widget.authAccount?.displayName.trim() ?? '';
    final hour = DateTime.now().hour;
    final greetingPrefix = hour < 11
        ? 'Selamat pagi'
        : hour < 15
            ? 'Selamat siang'
            : hour < 18
                ? 'Selamat sore'
                : 'Selamat malam';
    final greetingText = displayName.isNotEmpty
        ? '$greetingPrefix, $displayName!'
        : '$greetingPrefix, Petani!';

    final allFiveCrops = <SolaterraCropProfile>[
      SolaterraCropCatalog.all.firstWhere(
        (c) => c.displayName == 'Cabai Merah Besar',
      ),
      SolaterraCropCatalog.all.firstWhere(
        (c) => c.displayName == 'Tomat Indeterminate',
      ),
      SolaterraCropCatalog.all.firstWhere(
        (c) => c.displayName == 'Terong Ungu',
      ),
      SolaterraCropCatalog.all.firstWhere(
        (c) => c.displayName == 'Kentang Konsumsi',
      ),
      SolaterraCropCatalog.all.firstWhere(
        (c) => c.displayName == 'Paprika',
      ),
    ];

    final normalizedQuery = _searchQuery.trim().toLowerCase();
    final featuredCrops = normalizedQuery.isEmpty
        ? allFiveCrops
        : allFiveCrops.where((crop) {
            return crop.displayName.toLowerCase().contains(normalizedQuery) ||
                crop.scientificName.toLowerCase().contains(normalizedQuery) ||
                crop.tagline.toLowerCase().contains(normalizedQuery);
          }).toList(growable: false);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SolaterraGlassBackground(
        palette: SolaterraModulePalette.of(SolaterraModuleId.solaly),
        child: SafeArea(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final snapshot = _controller.snapshot;
            final flow = _flowEvaluator.evaluate(
              snapshot: snapshot,
              context: _activeContext,
            );

            // 7 Modul Akses Cepat Budidaya (tanpa SOLAHARVEST;
            // rekap hasil & panen terintegrasi di SOLAINSIGHT).
            const orderedStages = <CultivationStageId>[
              CultivationStageId.solaspace,
              CultivationStageId.solasoil,
              CultivationStageId.solaseed,
              CultivationStageId.solagrow,
              CultivationStageId.solaclimate,
              CultivationStageId.solacare,
            ];

            final allShortcuts = <HomeModuleShortcut>[
              for (final stageId in orderedStages)
                () {
                  final stage = flow.stages.firstWhere((s) => s.id == stageId);
                  return HomeModuleShortcut(
                    tileKey: _shortcutKeyForStage(stage.id),
                    label: stage.id.moduleName,
                    caption: stage.id.shortTitle,
                    icon: stage.id.icon,
                    assetPath: SolaterraAssets.forStage(stage.id),
                    color: _accentForStage(stage.id),
                    pastelBackground: _pastelForStage(stage.id),
                    gradientColors: _gradientForStage(stage.id),
                    status: stage.status,
                    onTap: () => _openModuleAndRefresh(
                      buildSolaterraStagePage(stage.id),
                    ),
                  );
                }(),
              HomeModuleShortcut(
                tileKey: const Key('home_shortcut_solainsight'),
                label: 'SOLAINSIGHT',
                caption: 'Analisis & Panen',
                icon: Icons.insights_rounded,
                assetPath: SolaterraAssets.featureSolainsight,
                color: const Color(0xFF7C3AED),
                pastelBackground: const Color(0xFFECF8EB),
                gradientColors: const [
                  Color(0xFFECF8EB),
                  Color(0xFFFFF4DE),
                  Color(0xFFF3ECFF),
                ],
                onTap: _openInsightModule,
              ),
            ];

            final shortcuts = normalizedQuery.isEmpty
                ? allShortcuts
                : allShortcuts.where((item) {
                    return item.label.toLowerCase().contains(normalizedQuery) ||
                        item.caption.toLowerCase().contains(normalizedQuery);
                  }).toList(growable: false);

            final effectiveNextStage =
                flow.nextRecommendedStage.id == CultivationStageId.solaharvest
                    ? flow.stages.firstWhere(
                        (s) => s.id == CultivationStageId.solagrow,
                      )
                    : flow.nextRecommendedStage;

            return RefreshIndicator(
              color: SolaterraColors.forestGreen,
              onRefresh: _controller.refresh,
              child: SingleChildScrollView(
                key: const Key('home_scroll_view'),
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 124),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 960),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // 1. HEADER BERANDA
                        Row(
                          children: [
                            const SolaterraOfficialLogo(height: 38),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'SOLATERRA',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: SolaterraTheme.heading(
                                      size: 18,
                                      color: SolaterraColors.forestGreen,
                                    ).copyWith(
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                                  Text(
                                    greetingText,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: SolaterraTheme.caption(
                                      size: 11.5,
                                      color: SolaterraColors.mutedGray,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              key: const Key('home_refresh_button'),
                              tooltip: 'Muat Ulang Beranda',
                              onPressed: _controller.isLoading
                                  ? null
                                  : _controller.refresh,
                              icon: _controller.isLoading
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: SolaterraColors.forestGreen,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.refresh_rounded,
                                      color: SolaterraColors.charcoal,
                                      size: 21,
                                    ),
                            ),
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                IconButton(
                                  tooltip: 'Notifikasi',
                                  onPressed: () {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Pantau progres budidaya & cuaca terbaru di Beranda.',
                                        ),
                                      ),
                                    );
                                  },
                                  icon: const Icon(
                                    Icons.notifications_none_rounded,
                                    color: SolaterraColors.charcoal,
                                    size: 22,
                                  ),
                                ),
                                Positioned(
                                  top: 10,
                                  right: 10,
                                  child: Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: SolaterraColors.tomatoRed,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 1.3,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(width: 2),
                            InkWell(
                              key: const Key('home_profile_avatar_button'),
                              borderRadius: BorderRadius.circular(999),
                              onTap: widget.onOpenProfileTab,
                              child: Container(
                                padding: const EdgeInsets.all(2),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: SolaterraColors.botanicalGreen
                                        .withValues(alpha: 0.45),
                                    width: 1.5,
                                  ),
                                ),
                                child: CircleAvatar(
                                  radius: 16,
                                  backgroundColor: SolaterraColors.warmCream,
                                  child: Text(
                                    displayName.isNotEmpty
                                        ? displayName.characters.first
                                            .toUpperCase()
                                        : 'P',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: SolaterraColors.forestGreen,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // SEARCH BAR
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.68),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.90),
                              width: 1.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.04),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: TextField(
                            key: const Key('home_search_field'),
                            controller: _searchController,
                            onChanged: (value) =>
                                setState(() => _searchQuery = value),
                            style: const TextStyle(
                              fontFamily: SolaterraTheme.fontFamily,
                              fontSize: 13.5,
                              color: SolaterraColors.charcoal,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Cari tanaman, panduan, atau fitur...',
                              hintStyle: TextStyle(
                                fontFamily: SolaterraTheme.fontFamily,
                                fontSize: 13,
                                color: SolaterraColors.mutedGray
                                    .withValues(alpha: 0.9),
                              ),
                              prefixIcon: const Icon(
                                Icons.search_rounded,
                                color: SolaterraColors.forestGreen,
                                size: 20,
                              ),
                              suffixIcon: _searchQuery.trim().isNotEmpty
                                  ? IconButton(
                                      tooltip: 'Hapus pencarian',
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() => _searchQuery = '');
                                      },
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        size: 18,
                                        color: SolaterraColors.mutedGray,
                                      ),
                                    )
                                  : null,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              filled: false,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 13,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // 2. WEATHER CARD
                        HomeWeatherSummaryCard(
                          latestWeather: snapshot.latestWeatherEntry,
                          onOpenClimate: () =>
                              _openModuleAndRefresh(const SolaclimatePage()),
                        ),
                        const SizedBox(height: 20),

                        // 4. AKSES CEPAT BUDIDAYA (7 FITUR, TANPA SOLAHARVEST)
                        HomeQuickAccessSection(
                          shortcuts: shortcuts.isEmpty
                              ? allShortcuts
                              : shortcuts,
                          onOpenCultivationTab: widget.onOpenCultivationTab,
                          nextStage: effectiveNextStage,
                          completedStageCount: flow.completedCount,
                          totalStageCount: flow.totalStages,
                          onOpenNextStage: () => _openModuleAndRefresh(
                            buildSolaterraStagePage(effectiveNextStage.id),
                          ),
                        ),
                        const SizedBox(height: 18),

                        // 5. FEATURED HERO CARD BESAR (SOLAFARM)
                        HomeSolafarmHeroCard(
                          onOpenSolafarm: () =>
                              _openModuleAndRefresh(const SolaFarmPage()),
                        ),
                        const SizedBox(height: 22),

                        // 6. KOMODITAS UNGGULAN (HORIZONTAL COLORFUL CARDS)
                        HomeFeaturedCommoditiesStrip(
                          crops: featuredCrops.isEmpty
                              ? allFiveCrops
                              : featuredCrops,
                          onOpenCrop: _openPlantProfile,
                          onOpenPlantsTab: widget.onOpenPlantsTab,
                        ),
                        const SizedBox(height: 20),

                        // 7. RINGKASAN KEBUN & AKTIVITAS TERBARU
                        HomeKpiSection(
                          snapshot: snapshot,
                          onOpenInsightTab: widget.onOpenInsightTab,
                        ),
                        const SizedBox(height: 16),
                        HomeRecentActivitySection(
                          activities: snapshot.recentActivities(5),
                          onOpenInsightTab: widget.onOpenInsightTab,
                        ),
                        const SizedBox(height: 12),
                        HomeInfoBanner(snapshot: snapshot),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
      ),
    );
  }
}

// =============================
// KOMPONEN DASHBOARD
// =============================

class SectionHeader extends StatelessWidget {
  final String title;
  final String subtitle;

  const SectionHeader({
    super.key,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: forestGreen,
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          subtitle,
          style: const TextStyle(
            color: Colors.black54,
            fontSize: 11,
          ),
        ),
      ],
    );
  }
}

class SummaryCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final String description;
  final Color color;

  const SummaryCard({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    required this.description,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 25),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(
              color: Colors.black54,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            style: const TextStyle(
              color: forestGreen,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            description,
            style: const TextStyle(
              color: Colors.black45,
              fontSize: 9,
            ),
          ),
        ],
      ),
    );
  }
}

class QuickMenu extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color color;
  final VoidCallback? onTap;

  const QuickMenu({
    super.key,
    required this.icon,
    required this.title,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final content = Column(
      children: [
        Container(
          height: 53,
          width: 53,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Icon(icon, color: color, size: 25),
        ),
        const SizedBox(height: 7),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.bold,
            color: forestGreen,
          ),
        ),
      ],
    );

    if (onTap == null) return content;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: content,
    );
  }
}

class PlantMiniCard extends StatelessWidget {
  final String name;
  final String scientific;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  const PlantMiniCard({
    super.key,
    required this.name,
    required this.scientific,
    required this.icon,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final card = Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          Container(
            height: 43,
            width: 43,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: color, size: 23),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: forestGreen,
                    fontSize: 13,
                  ),
                ),
                Text(
                  scientific,
                  style: const TextStyle(
                    color: Colors.black54,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.arrow_forward_ios,
            color: forestGreen,
            size: 14,
          ),
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: onTap == null
          ? card
          : Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(15),
                onTap: onTap,
                child: card,
              ),
            ),
    );
  }
}

// =============================
// KATALOG TANAMAN
// =============================


// =============================
// KATALOG TANAMAN INTERAKTIF
// =============================

class PlantsPage extends StatelessWidget {
  const PlantsPage({super.key});

  static List<Map<String, Object>> get plants => SolaterraCropCatalog.all
      .map(
        (crop) => <String, Object>{
          'id': crop.id,
          'name': crop.displayName,
          'scientific': crop.scientificName,
          'description': crop.description,
          'character': crop.tagline,
          'color': crop.accentColor,
          'icon': crop.icon,
        },
      )
      .toList(growable: false);

  @override
  Widget build(BuildContext context) {
    return PlantsCatalogPage(stagePageBuilder: buildSolaterraStagePage);
  }
}

// =============================
// DETAIL TANAMAN
// =============================

class PlantDetailPage extends StatelessWidget {
  final Map<String, Object> plant;

  const PlantDetailPage({
    super.key,
    required this.plant,
  });

  @override
  Widget build(BuildContext context) {
    final color = plant['color'] as Color;

    return Scaffold(
      backgroundColor: botanicalCream,
      appBar: AppBar(
        backgroundColor: botanicalCream,
        foregroundColor: forestGreen,
        title: Text(plant['name'] as String),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(23),
              ),
              child: Column(
                children: [
                  Icon(
                    plant['icon'] as IconData,
                    size: 85,
                    color: color,
                  ),
                  const SizedBox(height: 15),
                  Text(
                    plant['name'] as String,
                    style: const TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.bold,
                      color: forestGreen,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    plant['scientific'] as String,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Colors.black54,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Chip(
                    label: Text('Keluarga Solanaceae'),
                    backgroundColor: Colors.white,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 25),

            const Text(
              'Tentang Tanaman',
              style: TextStyle(
                color: forestGreen,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              plant['description'] as String,
              style: const TextStyle(
                fontSize: 13,
                height: 1.7,
                color: Colors.black87,
              ),
            ),

            const SizedBox(height: 25),

            const Text(
              'Karakteristik Budidaya',
              style: TextStyle(
                color: forestGreen,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(17),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(17),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.spa,
                    color: leafGreen,
                    size: 25,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      plant['character'] as String,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.7,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 25),

            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: forestGreen,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Fitur budidaya ${plant['name']} akan dikembangkan selanjutnya.',
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.agriculture),
                label: const Text(
                  'Mulai Budidaya',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================
// MENU BUDIDAYA
// =============================


class CultivationPage extends StatelessWidget {
  final VoidCallback? onOpenInsightTab;

  const CultivationPage({super.key, this.onOpenInsightTab});

  @override
  Widget build(BuildContext context) {
    return CultivationFlowPage(
      pageBuilder: buildSolaterraStagePage,
      onOpenInsightTab: onOpenInsightTab,
      onOpenSolaly: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const SolalyPage()),
        );
      },
    );
  }
}

// =============================
// SOLAGROW - MONITORING TANAMAN
// =============================


class GrowthEntry {
  final DateTime recordedAt;
  final double previousHeight;
  final double newHeight;
  final String note;

  GrowthEntry({
    required this.recordedAt,
    required this.previousHeight,
    required this.newHeight,
    required this.note,
  });

  Map<String, dynamic> toJson() {
    return {
      'recordedAt': recordedAt.toIso8601String(),
      'previousHeight': previousHeight,
      'newHeight': newHeight,
      'note': note,
    };
  }

  factory GrowthEntry.fromJson(Map<String, dynamic> json) {
    return GrowthEntry(
      recordedAt: DateTime.parse(json['recordedAt']),
      previousHeight: (json['previousHeight'] as num).toDouble(),
      newHeight: (json['newHeight'] as num).toDouble(),
      note: json['note'] ?? '',
    );
  }
}


class HarvestRecord {
  final String id;
  final String plantName;
  final String? cropId;
  final DateTime harvestDate;
  final double weight;
  final String note;
  final String? planId;

  HarvestRecord({
    this.id = '',
    required this.plantName,
    this.cropId,
    required this.harvestDate,
    required this.weight,
    required this.note,
    this.planId,
  });

  String get effectiveId => id.trim().isNotEmpty
      ? id.trim()
      : SolagrowHarvestRecord.legacyMigrationId(
          plantName: plantName,
          harvestDate: harvestDate,
          weight: weight,
        );

  HarvestRecord copyWith({
    String? id,
    String? plantName,
    String? cropId,
    DateTime? harvestDate,
    double? weight,
    String? note,
    String? planId,
  }) {
    return HarvestRecord(
      id: id ?? this.id,
      plantName: plantName ?? this.plantName,
      cropId: cropId ?? this.cropId,
      harvestDate: harvestDate ?? this.harvestDate,
      weight: weight ?? this.weight,
      note: note ?? this.note,
      planId: planId ?? this.planId,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id.trim().isNotEmpty) 'id': id.trim(),
      'plantName': plantName,
      if (cropId != null && cropId!.trim().isNotEmpty) 'cropId': cropId!.trim(),
      'harvestDate': harvestDate.toIso8601String(),
      'weight': weight,
      'note': note,
      if (planId != null && planId!.trim().isNotEmpty) 'planId': planId!.trim(),
    };
  }

  factory HarvestRecord.fromJson(Map<String, dynamic> json) {
    final rawCrop = json['cropId']?.toString().trim();
    final rawPlan = json['planId']?.toString().trim();
    return HarvestRecord(
      id: (json['id'] ?? '').toString().trim(),
      plantName: json['plantName'],
      cropId: (rawCrop != null && rawCrop.isNotEmpty) ? rawCrop : null,
      harvestDate: DateTime.parse(json['harvestDate']),
      weight: (json['weight'] as num).toDouble(),
      note: json['note'] ?? '',
      planId: (rawPlan != null && rawPlan.isNotEmpty) ? rawPlan : null,
    );
  }
}

class PlantRecord {
  final String id;
  final String name;
  final String? cropId;
  final DateTime plantingDate;
  final double height;
  final String note;
  final List<GrowthEntry> history;
  final String? planId;

  PlantRecord({
    this.id = '',
    required this.name,
    this.cropId,
    required this.plantingDate,
    required this.height,
    required this.note,
    this.history = const [],
    this.planId,
  });

  int get age => DateTime.now().difference(plantingDate).inDays;

  Map<String, dynamic> toJson() {
    return {
      if (id.trim().isNotEmpty) 'id': id.trim(),
      'name': name,
      if (cropId != null && cropId!.trim().isNotEmpty) 'cropId': cropId!.trim(),
      'plantingDate': plantingDate.toIso8601String(),
      'height': height,
      'note': note,
      'history': history.map((item) => item.toJson()).toList(),
      if (planId != null && planId!.trim().isNotEmpty) 'planId': planId!.trim(),
    };
  }

  factory PlantRecord.fromJson(Map<String, dynamic> json) {
    final rawCrop = json['cropId']?.toString().trim();
    final rawPlan = json['planId']?.toString().trim();
    return PlantRecord(
      id: (json['id'] ?? '').toString().trim(),
      name: json['name'],
      cropId: (rawCrop != null && rawCrop.isNotEmpty) ? rawCrop : null,
      plantingDate: DateTime.parse(json['plantingDate']),
      height: (json['height'] as num).toDouble(),
      note: json['note'] ?? '',
      history: (json['history'] as List? ?? [])
          .map((item) => GrowthEntry.fromJson(
                Map<String, dynamic>.from(item),
              ))
          .toList(),
      planId: (rawPlan != null && rawPlan.isNotEmpty) ? rawPlan : null,
    );
  }
}


class SolagrowPage extends StatefulWidget {
  const SolagrowPage({super.key});

  @override
  State<SolagrowPage> createState() => _SolagrowPageState();
}

class _SolagrowPageState extends State<SolagrowPage> {
  @override
  Widget build(BuildContext context) {
    return const SolagrowRedesignPage();
  }
}

class _LegacySolagrowPageUnused extends StatefulWidget {
  const _LegacySolagrowPageUnused();

  @override
  State<_LegacySolagrowPageUnused> createState() =>
      _LegacySolagrowPageUnusedState();
}

class _LegacySolagrowPageUnusedState extends State<_LegacySolagrowPageUnused> {
  List<PlantRecord> records = [];
List<HarvestRecord> harvestRecords = [];

final FlutterLocalNotificationsPlugin notifications =
    FlutterLocalNotificationsPlugin();

@override
void initState() {
  super.initState();
  loadRecords();
  loadHarvestRecords();
  initializeNotifications();
}

Future<void> initializeNotifications() async {
  tz.initializeTimeZones();

  const androidSettings =
      AndroidInitializationSettings('@mipmap/ic_launcher');

  const initializationSettings = InitializationSettings(
    android: androidSettings,
  );

  await notifications.initialize(
    settings: initializationSettings,
  );

  final androidPlugin = notifications
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  await androidPlugin?.requestNotificationsPermission();
}

 Future<void> scheduleWateringReminder({
  required int id,
  required String plantName,
  required int hour,
  required int minute,
}) async {
  final now = tz.TZDateTime.now(tz.local);

  var scheduledDate = tz.TZDateTime(
    tz.local,
    now.year,
    now.month,
    now.day,
    hour,
    minute,
  );

  if (!scheduledDate.isAfter(now)) {
    scheduledDate = scheduledDate.add(
      const Duration(days: 1),
    );
  }

  await notifications.zonedSchedule(
    id: id,
    title: 'Waktunya menyiram tanaman! 🌱',
    body: 'Jangan lupa menyiram tanaman $plantName hari ini.',
    scheduledDate: scheduledDate,
    notificationDetails: const NotificationDetails(
      android: AndroidNotificationDetails(
        'watering_channel',
        'Pengingat Penyiraman',
        channelDescription: 'Pengingat jadwal penyiraman tanaman',
        importance: Importance.max,
        priority: Priority.high,
      ),
    ),
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    payload: plantName,
    matchDateTimeComponents: DateTimeComponents.time,
  );
}

Future<void> loadRecords() async {
  final prefs = await SharedPreferences.getInstance();
  final savedData = prefs.getString('solagrow_records');

  if (savedData != null) {
    final List<dynamic> decoded = jsonDecode(savedData);

    if (!mounted) return;

    setState(() {
      records = decoded
          .map((item) => PlantRecord.fromJson(item))
          .toList();
    });
  }
}


Future<void> loadHarvestRecords() async {
  final prefs = await SharedPreferences.getInstance();
  final savedData = prefs.getString('solaharvest_records');

  if (savedData != null) {
    final List<dynamic> decoded = jsonDecode(savedData);

    if (!mounted) return;

    setState(() {
      harvestRecords = decoded
          .map((item) => HarvestRecord.fromJson(
                Map<String, dynamic>.from(item),
              ))
          .toList();
    });
  }
}

Future<void> saveRecords() async {
  final prefs = await SharedPreferences.getInstance();

  final encodedData = jsonEncode(
    records.map((record) => record.toJson()).toList(),
  );

  await prefs.setString('solagrow_records', encodedData);
}

Future<void> saveHarvestRecords() async {
  final prefs = await SharedPreferences.getInstance();

  final encodedData = jsonEncode(
    harvestRecords.map((item) => item.toJson()).toList(),
  );

  await prefs.setString('solaharvest_records', encodedData);
}

void lihatRiwayatPanen() {
  showDialog(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: const Text(
          'Riwayat Hasil Panen',
          style: TextStyle(
            color: forestGreen,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: forestGreen.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    const Text(
                      'Total Hasil Panen',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: forestGreen,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${harvestRecords.fold<double>(
                        0,
                        (total, item) => total + item.weight,
                      ).toStringAsFixed(2)} kg',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: forestGreen,
                      ),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: harvestRecords.isEmpty
                    ? const Text(
                        'Belum ada hasil panen yang dicatat.',
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        itemCount: harvestRecords.length,
                        separatorBuilder: (context, index) =>
                            const Divider(),
                        itemBuilder: (context, index) {
                          final item = harvestRecords[index];

                          return ListTile(
                            leading: const Icon(
                              Icons.agriculture,
                              color: forestGreen,
                            ),
                            title: Text(item.plantName),
                            subtitle: Text(
                              '${item.harvestDate.day}/'
                              '${item.harvestDate.month}/'
                              '${item.harvestDate.year}\n'
                              '${item.note}',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${item.weight} kg',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: forestGreen,
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.edit,
                                    color: Colors.blue,
                                  ),
                                  onPressed: () {
                                    Navigator.pop(dialogContext);

                                    Future.delayed(
                                      const Duration(milliseconds: 300),
                                      () {
                                        if (mounted) {
                                          editPanen(index);
                                        }
                                      },
                                    );
                                  },
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete,
                                    color: Colors.red,
                                  ),
                                  onPressed: () {
                                    hapusPanen(
                                      index,
                                      dialogContext,
                                    );
                                  },
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Tutup'),
          ),
        ],
      );
    },
  );
}

Future<void> editPanen(int index) async {
  final item = harvestRecords[index];

  final weightController = TextEditingController(
    text: item.weight.toString(),
  );
  final noteController = TextEditingController(
    text: item.note,
  );

  String selectedPlant = item.plantName;
  DateTime selectedDate = item.harvestDate;

  final result = await showDialog<HarvestRecord>(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: const Text('Edit Catatan Panen'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: selectedPlant,
                    decoration: const InputDecoration(
                      labelText: 'Pilih Tanaman',
                    ),
                    items: records.map((plant) {
                      return DropdownMenuItem(
                        value: plant.name,
                        child: Text(plant.name),
                      );
                    }).toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() {
                          selectedPlant = value;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  TextButton.icon(
                    onPressed: () async {
                      final plant = records.firstWhere(
                        (p) => p.name == selectedPlant,
                      );

                      final pickedDate = await showDatePicker(
                        context: dialogContext,
                        initialDate: selectedDate,
                        firstDate: plant.plantingDate,
                        lastDate: DateTime.now(),
                      );

                      if (pickedDate != null) {
                        setDialogState(() {
                          selectedDate = pickedDate;
                        });
                      }
                    },
                    icon: const Icon(Icons.calendar_month),
                    label: Text(
                      '${selectedDate.day}/'
                      '${selectedDate.month}/'
                      '${selectedDate.year}',
                    ),
                  ),
                  TextField(
                    controller: weightController,
                    keyboardType:
                        const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Berat Panen (kg)',
                    ),
                  ),
                  TextField(
                    controller: noteController,
                    decoration: const InputDecoration(
                      labelText: 'Catatan',
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                onPressed: () {
                  final weight = double.tryParse(
                    weightController.text.replaceAll(',', '.'),
                  );

                  if (weight == null || weight <= 0) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Berat panen harus lebih dari 0!',
                        ),
                      ),
                    );
                    return;
                  }

                  Navigator.pop(
                    dialogContext,
                    HarvestRecord(
                      plantName: selectedPlant,
                      harvestDate: selectedDate,
                      weight: weight,
                      note: noteController.text,
                    ),
                  );
                },
                child: const Text('Simpan'),
              ),
            ],
          );
        },
      );
    },
  );

  await Future.delayed(
    const Duration(milliseconds: 300),
  );

  weightController.dispose();
  noteController.dispose();

  if (result != null) {
    setState(() {
      harvestRecords[index] = result;
    });

    await saveHarvestRecords();

    if (!mounted || !context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Catatan panen berhasil diperbarui!'),
      ),
    );
  }
}

Future<void> hapusPanen(
  int index,
  BuildContext dialogContext,
) async {
  final konfirmasi = await showDialog<bool>(
    context: context,
    builder: (confirmContext) {
      return AlertDialog(
        title: const Text('Hapus Catatan Panen?'),
        content: const Text(
          'Apakah lu yakin ingin menghapus catatan panen ini?',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(confirmContext, false);
            },
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.pop(confirmContext, true);
            },
            child: const Text('Hapus'),
          ),
        ],
      );
    },
  );

  if (konfirmasi == true) {
    if (!dialogContext.mounted) return;
    Navigator.pop(dialogContext);

    setState(() {
      harvestRecords.removeAt(index);
    });

    await saveHarvestRecords();

    if (!mounted || !context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Catatan panen berhasil dihapus!'),
      ),
    );
  }
}

Future<void> catatPanen() async {
  if (records.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Tambahkan tanaman terlebih dahulu!'),
      ),
    );
    return;
  }

  final weightController = TextEditingController();
  final noteController = TextEditingController();

  String selectedPlant = records.first.name;
  DateTime selectedDate = DateTime.now();

  final result = await showDialog<HarvestRecord>(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: const Text('Catat Hasil Panen'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Pilih tanaman'),
                  const SizedBox(height: 8),

                  DropdownButtonFormField<String>(
                    initialValue: selectedPlant,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                    ),
                    items: records.map((record) {
                      return DropdownMenuItem<String>(
                        value: record.name,
                        child: Text(record.name),
                      );
                    }).toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() {
                          selectedPlant = value;
                        });
                      }
                    },
                  ),

                  const SizedBox(height: 15),
                  const Text('Tanggal panen'),

                  OutlinedButton.icon(
                    onPressed: () async {
                      final plant = records.firstWhere(
                        (item) => item.name == selectedPlant,
                      );

                      final date = await showDatePicker(
                        context: dialogContext,
                        initialDate: selectedDate.isBefore(
                          plant.plantingDate,
                        ) ? plant.plantingDate : selectedDate,
                        firstDate: plant.plantingDate,
                        lastDate: DateTime.now(),
                      );

                      if (date != null) {
                        setDialogState(() {
                          selectedDate = date;
                        });
                      }
                    },
                    icon: const Icon(Icons.calendar_month),
                    label: Text(
                      '${selectedDate.day}/${selectedDate.month}/${selectedDate.year}',
                    ),
                  ),

                  const SizedBox(height: 15),
                  const Text('Berat hasil panen (kg)'),

                  TextField(
                    controller: weightController,
                    keyboardType:
                        const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      hintText: 'Contoh: 2.5',
                      border: OutlineInputBorder(),
                    ),
                  ),

                  const SizedBox(height: 15),
                  const Text('Catatan panen'),

                  TextField(
                    controller: noteController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      hintText: 'Contoh: Panen pertama...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                },
                child: const Text('Batal'),
              ),

              ElevatedButton(
                onPressed: () {
                  final weight = double.tryParse(
                    weightController.text.replaceAll(',', '.'),
                  );

                  if (weight == null || weight <= 0) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Masukkan berat panen yang valid!',
                        ),
                      ),
                    );
                    return;
                  }

                  Navigator.pop(
                    dialogContext,
                    HarvestRecord(
                      plantName: selectedPlant,
                      harvestDate: selectedDate,
                      weight: weight,
                      note: noteController.text.trim(),
                    ),
                  );
                },
                child: const Text('Simpan'),
              ),
            ],
          );
        },
      );
    },
  );

await Future.delayed(const Duration(milliseconds: 300));

weightController.dispose();
noteController.dispose();

  if (result != null) {
    setState(() {
      harvestRecords.add(result);
    });

    await saveHarvestRecords();

    if (!mounted || !context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Hasil panen berhasil disimpan!'),
      ),
    );
  }
}


Future<void> catatPertumbuhan(PlantRecord record) async {
  final heightController = TextEditingController();
  final noteController = TextEditingController();

  DateTime selectedDate = DateTime.now();

  final result = await showDialog<GrowthEntry>(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: const Text(
              'Catat Pertumbuhan',
              style: TextStyle(
                color: forestGreen,
                fontWeight: FontWeight.bold,
              ),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Tanaman: ${record.name}'),
                  const SizedBox(height: 12),

                  Text('Tinggi sebelumnya: ${record.height} cm'),
                  const SizedBox(height: 15),

                  const Text('Tanggal pengukuran'),
                  const SizedBox(height: 7),

                  OutlinedButton.icon(
                    onPressed: () async {
                      final date = await showDatePicker(
                        context: dialogContext,
                        initialDate: selectedDate,
                        firstDate: record.plantingDate,
                        lastDate: DateTime.now(),
                      );

                      if (date != null) {
                        setDialogState(() {
                          selectedDate = date;
                        });
                      }
                    },
                    icon: const Icon(Icons.calendar_month),
                    label: Text(
                      '${selectedDate.day}/${selectedDate.month}/${selectedDate.year}',
                    ),
                  ),

                  const SizedBox(height: 15),

                  const Text('Tinggi terbaru (cm)'),
                  const SizedBox(height: 7),

                  TextField(
                    controller: heightController,
                    keyboardType:
                        const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      hintText: 'Contoh: 10',
                      border: OutlineInputBorder(),
                    ),
                  ),

                  const SizedBox(height: 15),

                  const Text('Catatan perkembangan'),
                  const SizedBox(height: 7),

                  TextField(
                    controller: noteController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      hintText: 'Contoh: Daun mulai bertambah...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                },
                child: const Text('Batal'),
              ),

              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: forestGreen,
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  final newHeight = double.tryParse(
                    heightController.text.replaceAll(',', '.'),
                  );

                  final lastDate = record.history.isEmpty
                      ? record.plantingDate
                      : record.history.last.recordedAt;

                  final selectedDay = DateUtils.dateOnly(selectedDate);
                  final lastDay = DateUtils.dateOnly(lastDate);

                  if (newHeight == null ||
                      newHeight <= 0 ||
                      newHeight == record.height ||
                      !selectedDay.isAfter(lastDay) ||
                      selectedDay.isAfter(DateUtils.dateOnly(DateTime.now()))) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Periksa tinggi dan tanggal pengukuran. '
                          'Tanggal harus setelah pengukuran sebelumnya.',
                        ),
                      ),
                    );
                    return;
                  }

                  Navigator.pop(
                    dialogContext,
                    GrowthEntry(
                      recordedAt: selectedDate,
                      previousHeight: record.height,
                      newHeight: newHeight,
                      note: noteController.text.trim(),
                    ),
                  );
                },
                child: const Text('Simpan'),
              ),
            ],
          );
        },
      );
    },
  );

await Future.delayed(const Duration(milliseconds: 300));

  heightController.dispose();
  noteController.dispose();

  if (result == null || !mounted) return;

  final index = records.indexOf(record);

  if (index == -1) return;

  final updatedRecord = PlantRecord(
    name: record.name,
    plantingDate: record.plantingDate,
    height: result.newHeight,
    note: result.note,
    history: [
      ...record.history,
      result,
    ],
  );

  setState(() {
    records[index] = updatedRecord;
  });

  await saveRecords();

  if (!mounted) return;

  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        'Pertumbuhan berhasil dicatat! '
        'Naik ${(result.newHeight - result.previousHeight).toStringAsFixed(1)} cm.',
      ),
    ),
  );
}
  Future<void> addPlant() async {
    final nameController = TextEditingController();
    final heightController = TextEditingController();
    final noteController = TextEditingController();

    String selectedPlant = 'Cabai';
    DateTime selectedDate = DateTime.now();

    final result = await showDialog<PlantRecord>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text(
                'Tambah Tanaman',
                style: TextStyle(
                  color: forestGreen,
                  fontWeight: FontWeight.bold,
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Jenis tanaman'),
                    const SizedBox(height: 7),
                    DropdownButtonFormField<String>(
                      initialValue: selectedPlant,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        'Cabai',
                        'Tomat',
                        'Terong',
                        'Kentang',
                        'Paprika',
                      ].map((name) {
                        return DropdownMenuItem(
                          value: name,
                          child: Text(name),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() {
                            selectedPlant = value;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 15),

                    const Text('Tanggal tanam'),
                    const SizedBox(height: 7),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final date = await showDatePicker(
                          context: dialogContext,
                          initialDate: selectedDate,
                          firstDate: DateTime(2000),
                          lastDate: DateTime.now(),
                        );

                        if (date != null) {
                          setDialogState(() {
                            selectedDate = date;
                          });
                        }
                      },
                      icon: const Icon(Icons.calendar_month),
                      label: Text(
                        '${selectedDate.day}/${selectedDate.month}/${selectedDate.year}',
                      ),
                    ),
                    const SizedBox(height: 15),

                    const Text('Tinggi tanaman (cm)'),
                    const SizedBox(height: 7),
                    TextField(
                      controller: heightController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'Contoh: 15.5',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 15),

                    const Text('Catatan perkembangan'),
                    const SizedBox(height: 7),
                    TextField(
                      controller: noteController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        hintText: 'Contoh: Daun mulai tumbuh...',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Batal'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: forestGreen,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    final height = double.tryParse(
                      heightController.text.replaceAll(',', '.'),
                    );

                    if (height == null ||
                        height <= 0 ||
                        selectedDate.isAfter(DateTime.now())) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Masukkan tinggi valid dan tanggal tanam yang benar.',
                          ),
                        ),
                      );
                      return;
                    }

                    Navigator.pop(
                      dialogContext,
                      PlantRecord(
                        name: selectedPlant,
                        plantingDate: selectedDate,
                        height: height,
                        note: noteController.text.trim(),
                      ),
                    );
                  },
                  child: const Text('Simpan'),
                ),
              ],
            );
          },
        );
      },
    );

    Future.delayed(const Duration(milliseconds: 300), () {
  nameController.dispose();
  heightController.dispose();
  noteController.dispose();
});

    
if (result != null && mounted) {
  setState(() {
    records.insert(0, result);
  });

  await saveRecords();

  if (!mounted) return;

  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text('Data pertumbuhan berhasil ditambahkan!'),
    ),
  );
}
}

Future<void> editPlant(PlantRecord record) async {
  final nameController = TextEditingController(text: record.name);
  final heightController = TextEditingController(
    text: record.height.toString(),
  );
  final noteController = TextEditingController(text: record.note);

  String selectedPlant = record.name;
  DateTime selectedDate = record.plantingDate;

  final result = await showDialog<PlantRecord>(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: const Text(
              'Edit Tanaman',
              style: TextStyle(
                color: forestGreen,
                fontWeight: FontWeight.bold,
              ),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Jenis tanaman'),
                  const SizedBox(height: 7),
                  DropdownButtonFormField<String>(
                    initialValue: selectedPlant,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      'Cabai',
                      'Tomat',
                      'Terong',
                      'Kentang',
                      'Paprika',
                    ].map((name) {
                      return DropdownMenuItem(
                        value: name,
                        child: Text(name),
                      );
                    }).toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() {
                          selectedPlant = value;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 15),
                  const Text('Tanggal tanam'),
                  const SizedBox(height: 7),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final date = await showDatePicker(
                        context: dialogContext,
                        initialDate: selectedDate,
                        firstDate: DateTime(2000),
                        lastDate: DateTime.now(),
                      );

                      if (date != null) {
                        setDialogState(() {
                          selectedDate = date;
                        });
                      }
                    },
                    icon: const Icon(Icons.calendar_month),
                    label: Text(
                      '${selectedDate.day}/${selectedDate.month}/${selectedDate.year}',
                    ),
                  ),
                  const SizedBox(height: 15),
                  const Text('Tinggi tanaman (cm)'),
                  const SizedBox(height: 7),
                  TextField(
                    controller: heightController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      hintText: 'Contoh: 15.5',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 15),
                  const Text('Catatan perkembangan'),
                  const SizedBox(height: 7),
                  TextField(
                    controller: noteController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: forestGreen,
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  final height = double.tryParse(
                    heightController.text.replaceAll(',', '.'),
                  );

                  if (height == null ||
                      height <= 0 ||
                      selectedDate.isAfter(DateTime.now())) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Masukkan tinggi dan tanggal yang valid.'),
                      ),
                    );
                    return;
                  }

                  Navigator.pop(
                    dialogContext,
                    PlantRecord(
                      name: selectedPlant,
                      plantingDate: selectedDate,
                      height: height,
                      note: noteController.text.trim(),
                    ),
                  );
                },
                child: const Text('Simpan Perubahan'),
              ),
            ],
          );
        },
      );
    },
  );

  Future.delayed(const Duration(milliseconds: 300), () {
    nameController.dispose();
    heightController.dispose();
    noteController.dispose();
  });


if (result != null && mounted) {
  final index = records.indexOf(record);

  if (index != -1) {
    final updatedHistory = [
      ...record.history,
      if (result.height != record.height)
        GrowthEntry(
          recordedAt: DateTime.now(),
          previousHeight: record.height,
          newHeight: result.height,
          note: result.note,
        ),
    ];

    final updatedRecord = PlantRecord(
      name: result.name,
      plantingDate: result.plantingDate,
      height: result.height,
      note: result.note,
      history: updatedHistory,
    );

    setState(() {
      records[index] = updatedRecord;
    });

    await saveRecords();

    if (!mounted || !context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Data tanaman berhasil diperbarui!'),
      ),
    );
}
}
}

Widget buildGrowthChart(PlantRecord record) {
  if (record.history.isEmpty) {
    return const Text('Belum ada data untuk grafik.');
  }

  final entries = [...record.history]
    ..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));

  final dates = <DateTime>[
    record.plantingDate,
    ...entries.map((entry) => entry.recordedAt),
  ];

  final spots = <FlSpot>[
    FlSpot(0, entries.first.previousHeight),
    for (int i = 0; i < entries.length; i++)
      FlSpot((i + 1).toDouble(), entries[i].newHeight),
  ];

  final highestHeight = spots
      .map((spot) => spot.y)
      .reduce((a, b) => a > b ? a : b);

  return SizedBox(
    height: 220,
    child: LineChart(
      LineChartData(
        minX: 0,
        maxX: (spots.length - 1).toDouble(),
        minY: 0,
        maxY: highestHeight + 5,
        gridData: const FlGridData(show: true),
        borderData: FlBorderData(show: true),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: 1,
              getTitlesWidget: (value, meta) {
                final index = value.toInt();

                if (index < 0 || index >= dates.length) {
                  return const SizedBox.shrink();
                }

                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    '${dates[index].day}/${dates[index].month}',
                    style: const TextStyle(fontSize: 10),
                  ),
                );
              },
            ),
          ),
          leftTitles: const AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 35,
            ),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            color: forestGreen,
            barWidth: 3,
            dotData: const FlDotData(show: true),
            belowBarData: BarAreaData(
              show: true,
              color: forestGreen.withValues(alpha: 0.15),
            ),
          ),
        ],
      ),
      duration: Duration.zero,
    ),
  );
}

Widget buildGrowthStats(PlantRecord record) {
  if (record.history.isEmpty) {
    return const SizedBox.shrink();
  }

  final initialHeight = record.history.first.previousHeight;
  final totalIncrease = record.height - initialHeight;

  final percentage = initialHeight > 0
      ? (totalIncrease / initialHeight) * 100
      : 0.0;

  return Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: leafGreen.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(15),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            children: [
              const Icon(Icons.trending_up, color: forestGreen),
              const SizedBox(height: 6),
              Text(
                '+${totalIncrease.toStringAsFixed(1)} cm',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: forestGreen,
                  fontSize: 15,
                ),
              ),
              const Text(
                'Total kenaikan',
                style: TextStyle(fontSize: 10),
              ),
            ],
          ),
        ),
        Expanded(
          child: Column(
            children: [
              const Icon(Icons.show_chart, color: forestGreen),
              const SizedBox(height: 6),
              Text(
                '${percentage.toStringAsFixed(1)}%',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: forestGreen,
                  fontSize: 15,
                ),
              ),
              const Text(
                'Pertumbuhan',
                style: TextStyle(fontSize: 10),
              ),
            ],
          ),
        ),
        Expanded(
          child: Column(
            children: [
              const Icon(Icons.calendar_month, color: forestGreen),
              const SizedBox(height: 6),
              Text(
                '${record.history.length}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: forestGreen,
                  fontSize: 15,
                ),
              ),
              const Text(
                'Pengukuran',
                style: TextStyle(fontSize: 10),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: botanicalCream,
      appBar: AppBar(
        backgroundColor: botanicalCream,
        foregroundColor: forestGreen,
        title: const Text(
          'SOLAGROW',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      

floatingActionButton: FloatingActionButton.extended(
  heroTag: 'tambahTanaman',
  backgroundColor: forestGreen,
  foregroundColor: Colors.white,
  onPressed: addPlant,
  icon: const Icon(Icons.add),
  label: const Text('Tambah Tanaman'),
),

      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [forestGreen, Color(0xFF39744D)],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.trending_up,
                  color: potatoGold,
                  size: 32,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Pantau Pertumbuhan Tanaman',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 20,
                  ),
                ),
                const SizedBox(height: 7),
                const Text(
                  'Catat perkembangan tanaman dan pantau umur serta tinggi tanamanmu.',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 17),
                Text(
                  '${records.length} catatan pertumbuhan',
                  style: const TextStyle(
                    color: potatoGold,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 25),

          const Text(
            'Riwayat Pertumbuhan',
            style: TextStyle(
              color: forestGreen,
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 12),

          if (records.isEmpty)
            Container(
              padding: const EdgeInsets.all(25),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Column(
                children: [
                  Icon(
                    Icons.grass,
                    size: 55,
                    color: leafGreen,
                  ),
                  SizedBox(height: 12),
                  Text(
                    'Belum Ada Data Tanaman',
                    style: TextStyle(
                      color: forestGreen,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Tekan tombol Tambah Tanaman untuk mulai mencatat perkembangan budidayamu.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.black54,
                      fontSize: 11,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            )
          else
            ...records.map((record) {
              return Container(
                margin: const EdgeInsets.only(bottom: 13),
                padding: const EdgeInsets.all(17),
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
                          height: 43,
                          width: 43,
                          decoration: BoxDecoration(
                            color: leafGreen.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: const Icon(
                            Icons.eco,
                            color: forestGreen,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                record.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: forestGreen,
                                  fontSize: 15,
                                ),
                              ),
                              Text(
                                'Umur tanaman: ${record.age} hari',
                                style: const TextStyle(
                                  color: Colors.black54,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        
IconButton(
  onPressed: () {
    editPlant(record);
  },
  icon: const Icon(
    Icons.edit_outlined,
    color: forestGreen,
  ),
),

IconButton(                     
onPressed: () async {
  final messenger = ScaffoldMessenger.of(context);
  setState(() {
    records.remove(record);
  });

  await saveRecords();

  if (!mounted) return;

  messenger.showSnackBar(
    const SnackBar(
      content: Text('Data tanaman berhasil dihapus!'),
    ),
  );
},

                          icon: const Icon(
                            Icons.delete_outline,
                            color: tomatoRed,
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    Row(
                      children: [
                        const Icon(
                          Icons.straighten,
                          color: leafGreen,
                          size: 19,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Tinggi: ${record.height} cm',
                          style: const TextStyle(
                            color: forestGreen,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Tanggal tanam: ${record.plantingDate.day}/${record.plantingDate.month}/${record.plantingDate.year}',
                      style: const TextStyle(
                        color: Colors.black54,
                        fontSize: 11,
                      ),
                    ),
                    if (record.note.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        'Catatan: ${record.note}',
                        style: const TextStyle(
                          color: Colors.black87,
                          fontSize: 12,
                        ),
                      ),
                    ],
const SizedBox(height: 12),

ElevatedButton.icon(
  onPressed: () {
    catatPertumbuhan(record);
  },
  icon: const Icon(Icons.trending_up),
  label: const Text('Catat Pertumbuhan'),
  style: ElevatedButton.styleFrom(
    backgroundColor: leafGreen,
    foregroundColor: Colors.white,
    minimumSize: const Size(double.infinity, 45),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    ),
  ),
),

const SizedBox(height: 10),

ElevatedButton.icon(
  onPressed: () async {
    final selectedTime = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 7, minute: 0),
    );

    if (selectedTime == null || !mounted) return;

    await scheduleWateringReminder(
      id: record.name.hashCode & 0x7fffffff,
      plantName: record.name,
      hour: selectedTime.hour,
      minute: selectedTime.minute,
    );

    if (!mounted || !context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Pengingat ${record.name} berhasil diatur!',
        ),
      ),
    );
  },
  icon: const Icon(Icons.water_drop),
  label: const Text('Atur Jadwal Penyiraman'),
  style: ElevatedButton.styleFrom(
    backgroundColor: forestGreen,
    foregroundColor: Colors.white,
    minimumSize: const Size(double.infinity, 45),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    ),
  ),
),

if (record.history.isNotEmpty) ...[
  const SizedBox(height: 12),
  const Divider(),
  const Text(
    'Riwayat Pertumbuhan',
    style: TextStyle(
      fontWeight: FontWeight.bold,
      fontSize: 13,
      color: forestGreen,
    ),
  ),
  const SizedBox(height: 6),

buildGrowthChart(record),

const SizedBox(height: 15),

buildGrowthStats(record),

const SizedBox(height: 15),

  ...record.history.reversed.map((entry) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${entry.recordedAt.day}/${entry.recordedAt.month}/${entry.recordedAt.year}',
            style: const TextStyle(
              fontSize: 11,
              color: Colors.grey,
            ),
          ),
          Text(
            '${entry.previousHeight} cm → ${entry.newHeight} cm',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (entry.note.isNotEmpty)
            Text(
              entry.note,
              style: const TextStyle(fontSize: 12),
        ),
      ],
    ),
  );
}),
],
                  ],
                ),
              );
            }),
          const SizedBox(height: 85),
                ],
      ),
    );
  }
}

// =============================
// SOLAINSIGHT
// =============================

class InsightPage extends StatelessWidget {
  final DashboardController? controller;
  final bool isActive;

  const InsightPage({
    super.key,
    this.controller,
    this.isActive = true,
  });

  @override
  Widget build(BuildContext context) {
    return SolainsightPage(
      controller: controller,
      isActive: isActive,
    );
  }
}

// =============================
// PROFIL
// =============================
// ProfilePage dipindahkan ke lib/features/profile/pages/profile_page.dart

// =============================
// SOLAHARVEST - PENCATATAN PANEN
// =============================


class SolaharvestPage extends StatefulWidget {
  const SolaharvestPage({super.key});

  @override
  State<SolaharvestPage> createState() => _SolaharvestPageState();
}

class _SolaharvestPageState extends State<SolaharvestPage> {
  List<HarvestRecord> harvestRecords = [];
  List<PlantRecord> plantRecords = [];

  bool isLoading = true;

PlantRecord? findPlant(String name) {
  for (final plant in plantRecords) {
    if (plant.name == name) {
      return plant;
    }
  }
  return null;
}

  @override
  void initState() {
    super.initState();
    loadData();
  }

  // =============================
  // LOAD DATA
  // =============================

  Future<void> loadData() async {
    final prefs = await SharedPreferences.getInstance();

    final savedPlants = prefs.getString('solagrow_records');
    final savedHarvest = prefs.getString('solaharvest_records');

    if (!mounted) return;

    setState(() {
      if (savedPlants != null) {
        final decoded = jsonDecode(savedPlants) as List;

        plantRecords = decoded.map((item) {
          return PlantRecord.fromJson(
            Map<String, dynamic>.from(item),
          );
        }).toList();
      }

      if (savedHarvest != null) {
        final decoded = jsonDecode(savedHarvest) as List;

        harvestRecords = decoded.map((item) {
          return HarvestRecord.fromJson(
            Map<String, dynamic>.from(item),
          );
        }).toList();
      }

      isLoading = false;
    });
  }

  // =============================
  // SAVE DATA
  // =============================

  Future<void> saveHarvestRecords({
    Iterable<String> deletedIds = const [],
  }) async {
    final prefs = await SharedPreferences.getInstance();

    final seen = <String>{};
    final legacyCounts = <String, int>{};
    final normalized = harvestRecords.map((record) {
      var id = record.id.trim();
      if (id.isEmpty) {
        final base = SolagrowHarvestRecord.legacyMigrationId(
          plantName: record.plantName,
          harvestDate: record.harvestDate,
          weight: record.weight,
        );
        final count = (legacyCounts[base] ?? 0) + 1;
        legacyCounts[base] = count;
        id = SolagrowHarvestRecord.legacyMigrationId(
          plantName: record.plantName,
          harvestDate: record.harvestDate,
          weight: record.weight,
          duplicateIndex: count,
        );
      }
      while (!seen.add(id)) {
        id = SolagrowHarvestRecord.generateId();
      }
      return id == record.id ? record : record.copyWith(id: id);
    }).toList();

    harvestRecords = normalized;
    final encodedData = jsonEncode(
      normalized.map((item) => item.toJson()).toList(),
    );

    await prefs.setString(
      'solaharvest_records',
      encodedData,
    );
    await CloudSyncService.instance.notifyLocalChange(
      localKey: 'solaharvest_records',
      deletedClientIds: deletedIds,
    );
  }

  // =============================
  // TOTAL HARVEST
  // =============================

  double get totalPanen {
    return harvestRecords.fold<double>(
      0,
      (total, item) => total + item.weight,
    );
  }

  // =============================
  // ADD / EDIT HARVEST
  // =============================

  Future<void> showHarvestForm({
    HarvestRecord? existing,
    int? index,
  }) async {
    if (plantRecords.isEmpty && existing == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Tambahkan tanaman terlebih dahulu melalui SOLAGROW!',
          ),
        ),
      );
      return;
    }

    final weightController = TextEditingController(
      text: existing?.weight.toString() ?? '',
    );

    final noteController = TextEditingController(
      text: existing?.note ?? '',
    );

    final plantNames = plantRecords
        .map((plant) => plant.name)
        .toSet()
        .toList();

    String selectedPlant =
        existing?.plantName ?? plantNames.first;

    if (!plantNames.contains(selectedPlant)) {
      plantNames.add(selectedPlant);
    }

    DateTime selectedDate =
        existing?.harvestDate ?? DateTime.now();

    final result = await showDialog<HarvestRecord>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(
                existing == null
                    ? 'Catat Hasil Panen'
                    : 'Edit Catatan Panen',
                style: const TextStyle(
                  color: forestGreen,
                  fontWeight: FontWeight.bold,
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Jenis tanaman'),
                    const SizedBox(height: 8),

                    DropdownButtonFormField<String>(
                      initialValue: selectedPlant,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                      ),
                      items: plantNames.map((name) {
                        return DropdownMenuItem<String>(
                          value: name,
                          child: Text(name),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() {
                            selectedPlant = value;

                            final plant = findPlant(value);

                            if (plant != null &&
                                selectedDate.isBefore(
                                  plant.plantingDate,
                                )) {
                              selectedDate = plant.plantingDate;
                            }
                          });
                        }
                      },
                    ),

                    const SizedBox(height: 18),

                    const Text('Tanggal panen'),
                    const SizedBox(height: 8),

                    OutlinedButton.icon(
                      onPressed: () async {
                        final plant = findPlant(selectedPlant);

                        final firstDate =
                            plant?.plantingDate ?? DateTime(2000);

                        final initialDate =
                            selectedDate.isBefore(firstDate)
                                ? firstDate
                                : selectedDate;

                        final date = await showDatePicker(
                          context: dialogContext,
                          initialDate: initialDate,
                          firstDate: firstDate,
                          lastDate: DateTime.now(),
                        );

                        if (date != null) {
                          setDialogState(() {
                            selectedDate = date;
                          });
                        }
                      },
                      icon: const Icon(Icons.calendar_month),
                      label: Text(
                        '${selectedDate.day}/'
                        '${selectedDate.month}/'
                        '${selectedDate.year}',
                      ),
                    ),

                    const SizedBox(height: 18),

                    const Text('Berat hasil panen (kg)'),
                    const SizedBox(height: 8),

                    TextField(
                      controller: weightController,
                      keyboardType:
                          const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'Contoh: 2.5',
                        suffixText: 'kg',
                        border: OutlineInputBorder(),
                      ),
                    ),

                    const SizedBox(height: 18),

                    const Text('Catatan panen'),
                    const SizedBox(height: 8),

                    TextField(
                      controller: noteController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        hintText: 'Contoh: Panen pertama...',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(dialogContext);
                  },
                  child: const Text('Batal'),
                ),

                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: forestGreen,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    final weight = double.tryParse(
                      weightController.text.replaceAll(',', '.'),
                    );

                    final plant = findPlant(selectedPlant);

                    if (weight == null ||
                        weight <= 0 ||
                        (plant != null &&
                            selectedDate.isBefore(
                              plant.plantingDate,
                            )) ||
                        selectedDate.isAfter(DateTime.now())) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Periksa kembali berat dan tanggal panen!',
                          ),
                        ),
                      );
                      return;
                    }

                    final existingId = existing?.id.trim() ?? '';
                    final resolvedCropId = existing?.cropId ??
                        plant?.cropId ??
                        SolaterraCropCatalog.resolveCropId(selectedPlant).name;
                    Navigator.pop(
                      dialogContext,
                      HarvestRecord(
                        id: existingId.isNotEmpty
                            ? existingId
                            : SolagrowHarvestRecord.generateId(),
                        plantName: selectedPlant,
                        cropId: resolvedCropId,
                        harvestDate: selectedDate,
                        weight: weight,
                        note: noteController.text.trim(),
                        planId: existing?.planId ?? plant?.planId,
                      ),
                    );
                  },
                  child: const Text('Simpan'),
                ),
              ],
            );
          },
        );
      },
    );

    if (result == null || !mounted) return;

    setState(() {
      if (index != null) {
        harvestRecords[index] = result;
      } else {
        harvestRecords.insert(0, result);
      }
    });

    await saveHarvestRecords();

    if (!mounted || !context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          existing == null
              ? 'Hasil panen berhasil disimpan!'
              : 'Catatan panen berhasil diperbarui!',
        ),
      ),
    );
  }

  // =============================
  // DELETE HARVEST
  // =============================

  Future<void> deleteHarvest(int index) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Hapus Catatan Panen?'),
          content: const Text(
            'Data hasil panen yang dihapus tidak dapat dikembalikan.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: tomatoRed,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    final removed = harvestRecords[index];
    setState(() {
      harvestRecords.removeAt(index);
    });

    await saveHarvestRecords(deletedIds: [removed.effectiveId]);

    if (!mounted || !context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Catatan panen berhasil dihapus!'),
      ),
    );
  }

  // =============================
  // FORMAT DATE
  // =============================

  String formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  // =============================
  // BUILD PAGE
  // =============================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: botanicalCream,

      appBar: AppBar(
        backgroundColor: botanicalCream,
        foregroundColor: forestGreen,
        title: const Text(
          'SOLAHARVEST',
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
      ),

      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: forestGreen,
        foregroundColor: Colors.white,
        onPressed: () => showHarvestForm(),
        icon: const Icon(Icons.add),
        label: const Text('Catat Panen'),
      ),

      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(
                color: forestGreen,
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
              children: [

                // HEADER
                Container(
                  padding: const EdgeInsets.all(21),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        forestGreen,
                        Color(0xFF39744D),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.agriculture,
                        color: potatoGold,
                        size: 34,
                      ),
                      const SizedBox(height: 12),

                      const Text(
                        'Catatan Hasil Panen',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 20,
                        ),
                      ),

                      const SizedBox(height: 6),

                      const Text(
                        'Dokumentasikan hasil panen dan pantau produktivitas budidayamu.',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          height: 1.5,
                        ),
                      ),

                      const SizedBox(height: 20),

                      const Text(
                        'TOTAL HASIL PANEN',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1,
                        ),
                      ),

                      const SizedBox(height: 5),

                      Text(
                        '${totalPanen.toStringAsFixed(2)} kg',
                        style: const TextStyle(
                          color: potatoGold,
                          fontSize: 29,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 5),

                      Text(
                        '${harvestRecords.length} catatan panen',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 25),

                const Text(
                  'Riwayat Hasil Panen',
                  style: TextStyle(
                    color: forestGreen,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),

                const SizedBox(height: 13),

                // EMPTY STATE
                if (harvestRecords.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(25),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Column(
                      children: [
                        Icon(
                          Icons.agriculture_outlined,
                          color: potatoGold,
                          size: 55,
                        ),
                        SizedBox(height: 12),
                        Text(
                          'Belum Ada Catatan Panen',
                          style: TextStyle(
                            color: forestGreen,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 7),
                        Text(
                          'Tekan tombol Catat Panen untuk mulai mendokumentasikan hasil budidayamu.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.black54,
                            fontSize: 11,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  )

                // HARVEST LIST
                else
                  ...List.generate(harvestRecords.length, (index) {
                    final item = harvestRecords[index];

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(17),
                      ),
                      child: Row(
                        children: [
                          Container(
                            height: 48,
                            width: 48,
                            decoration: BoxDecoration(
                              color: potatoGold.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.agriculture,
                              color: forestGreen,
                              size: 25,
                            ),
                          ),

                          const SizedBox(width: 13),

                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.plantName,
                                  style: const TextStyle(
                                    color: forestGreen,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),

                                const SizedBox(height: 4),

                                Text(
                                  'Tanggal: ${formatDate(item.harvestDate)}',
                                  style: const TextStyle(
                                    color: Colors.black54,
                                    fontSize: 10,
                                  ),
                                ),

                                if (item.note.isNotEmpty) ...[
                                  const SizedBox(height: 5),
                                  Text(
                                    item.note,
                                    style: const TextStyle(
                                      color: Colors.black87,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],

                                const SizedBox(height: 7),

                                Text(
                                  '${item.weight.toStringAsFixed(2)} kg',
                                  style: const TextStyle(
                                    color: forestGreen,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          Column(
                            children: [
                              IconButton(
                                onPressed: () {
                                  showHarvestForm(
                                    existing: item,
                                    index: index,
                                  );
                                },
                                icon: const Icon(
                                  Icons.edit_outlined,
                                  color: Colors.blue,
                                ),
                              ),

                              IconButton(
                                onPressed: () {
                                  deleteHarvest(index);
                                },
                                icon: const Icon(
                                  Icons.delete_outline,
                                  color: tomatoRed,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
    );
  }
}
