// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/core/constants/solaterra_assets.dart';
import 'package:solaterra/core/theme/solaterra_design_system.dart';
import 'package:solaterra/features/cultivation_flow/models/solaterra_crop_catalog.dart';
import 'package:solaterra/features/cultivation_flow/widgets/crop_photo_widget.dart';

// =============================
// HERO BANNER CAROUSEL (SOLANACEAE)
// =============================

class _HeroSlideData {
  final String badge;
  final String title;
  final String subtitle;
  final String ctaLabel;
  final String imageAsset;
  final List<Color> gradientColors;
  final Color accentColor;
  final VoidCallback onTap;

  const _HeroSlideData({
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.ctaLabel,
    required this.imageAsset,
    required this.gradientColors,
    required this.accentColor,
    required this.onTap,
  });
}

class HomeHeroBannerCarousel extends StatelessWidget {
  final PageController controller;
  final int currentIndex;
  final ValueChanged<int> onPageChanged;
  final VoidCallback onStartCultivation;
  final VoidCallback onOpenCare;
  final VoidCallback onOpenPlants;

  const HomeHeroBannerCarousel({
    super.key,
    required this.controller,
    required this.currentIndex,
    required this.onPageChanged,
    required this.onStartCultivation,
    required this.onOpenCare,
    required this.onOpenPlants,
  });

  @override
  Widget build(BuildContext context) {
    final slides = <_HeroSlideData>[
      _HeroSlideData(
        badge: 'SMART AGRICULTURE',
        title: 'Kelola Budidaya Lebih Cerdas Bersama SOLATERRA',
        subtitle:
            'Rancang lahan, pantau cuaca, dan rawat Solanaceae dalam satu platform.',
        ctaLabel: 'Mulai Budidaya',
        imageAsset: 'assets/images/crops/cabai_merah_besar.jpg',
        gradientColors: const [Color(0xFFF6FBEF), Color(0xFFFFF8E8)],
        accentColor: SolaterraColors.forestGreen,
        onTap: onStartCultivation,
      ),
      _HeroSlideData(
        badge: 'DETEKSI VISUAL AI',
        title: 'Pantau Kesehatan Daun & Media Tanam Lebih Cepat',
        subtitle:
            'Identifikasi gejala penyakit, kualitas benih, dan kondisi tanah dari foto.',
        ctaLabel: 'Cek Tanaman',
        imageAsset: 'assets/images/crops/tomat_determinate.jpg',
        gradientColors: const [Color(0xFFFFF2F0), Color(0xFFFFF9EE)],
        accentColor: SolaterraColors.tomatoRed,
        onTap: onOpenCare,
      ),
      _HeroSlideData(
        badge: 'KATALOG SOLANACEAE',
        title: 'Panduan Lengkap Cabai, Tomat, Terong & Kentang',
        subtitle:
            'Pelajari kebutuhan cahaya, media tanam, hingga estimasi masa panen.',
        ctaLabel: 'Lihat Katalog',
        imageAsset: 'assets/images/crops/terong_ungu.jpg',
        gradientColors: const [Color(0xFFF6F1FC), Color(0xFFEEF7FF)],
        accentColor: SolaterraColors.eggplantPurple,
        onTap: onOpenPlants,
      ),
    ];

    void goTo(int next) {
      final target = (next + slides.length) % slides.length;
      controller.animateToPage(
        target,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 560;
        final bannerHeight = isWide ? 218.0 : 204.0;

        return Column(
          children: [
            SizedBox(
              height: bannerHeight,
              child: PageView.builder(
                controller: controller,
                itemCount: slides.length,
                onPageChanged: onPageChanged,
                itemBuilder: (context, index) {
                  final slide = slides[index];
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 1),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: slide.gradientColors,
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(
                        color: slide.accentColor.withValues(alpha: 0.16),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: SolaterraColors.forestGreen
                              .withValues(alpha: 0.05),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    padding: EdgeInsets.all(isWide ? 20 : 14),
                    child: Row(
                      children: [
                        Expanded(
                          flex: isWide ? 6 : 11,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: slide.accentColor
                                      .withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  slide.badge,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: SolaterraTheme.fontFamily,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.4,
                                    color: slide.accentColor,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                slide.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: SolaterraTheme.heading(
                                  size: isWide ? 18.5 : 14,
                                  color: SolaterraColors.charcoal,
                                ).copyWith(
                                  height: 1.2,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                slide.subtitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: SolaterraTheme.caption(
                                  size: isWide ? 11.5 : 10,
                                  color: SolaterraColors.charcoal
                                      .withValues(alpha: 0.72),
                                ),
                              ),
                              const SizedBox(height: 8),
                              ElevatedButton(
                                onPressed: slide.onTap,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: slide.accentColor,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 7,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                                child: Text(
                                  slide.ctaLabel,
                                  style: const TextStyle(
                                    fontFamily: SolaterraTheme.fontFamily,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: isWide ? 4 : 8,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: SizedBox.expand(
                              child: Image.asset(
                                slide.imageAsset,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => Container(
                                  color: slide.accentColor
                                      .withValues(alpha: 0.14),
                                  child: Icon(
                                    Icons.eco_rounded,
                                    color: slide.accentColor,
                                    size: 40,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _CarouselArrowButton(
                  icon: Icons.chevron_left_rounded,
                  tooltip: 'Slide sebelumnya',
                  onTap: () => goTo(currentIndex - 1),
                ),
                const SizedBox(width: 10),
                for (var i = 0; i < slides.length; i++) ...[
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    height: 7,
                    width: currentIndex == i ? 22 : 7,
                    decoration: BoxDecoration(
                      color: currentIndex == i
                          ? SolaterraColors.forestGreen
                          : SolaterraColors.forestGreen.withValues(alpha: 0.20),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ],
                const SizedBox(width: 10),
                _CarouselArrowButton(
                  icon: Icons.chevron_right_rounded,
                  tooltip: 'Slide berikutnya',
                  onTap: () => goTo(currentIndex + 1),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _CarouselArrowButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _CarouselArrowButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: SolaterraColors.warmCream,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 28,
            height: 28,
            child: Icon(icon, size: 18, color: SolaterraColors.forestGreen),
          ),
        ),
      ),
    );
  }
}

// =============================
// FEATURED HERO CARD BESAR (SOLAFARM)
// =============================

class HomeSolafarmHeroCard extends StatelessWidget {
  final VoidCallback onOpenSolafarm;

  const HomeSolafarmHeroCard({
    super.key,
    required this.onOpenSolafarm,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 480;
        final illustrationSize = isWide ? 142.0 : 92.0;

        return SolaterraInteractiveMotion(
          onTap: onOpenSolafarm,
          borderRadius: BorderRadius.circular(28),
          child: Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [
                  Color(0xFFFFF6D6), // Soft Yellow
                  Color(0xFFFDFBF1), // Warm Cream
                  Color(0xFFE5F6DF), // Fresh Green
                ],
                stops: [0.0, 0.48, 1.0],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: const Color(0xFFD6BA59).withValues(alpha: 0.42),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF4F8E47).withValues(alpha: 0.12),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
                BoxShadow(
                  color: const Color(0xFFD9B24C).withValues(alpha: 0.10),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  key: const Key('home_open_solafarm'),
                  borderRadius: BorderRadius.circular(28),
                  onTap: onOpenSolafarm,
                  child: Stack(
                    children: [
                      // Dekorasi botanical lembut di latar kanan
                      Positioned(
                        right: -24,
                        top: -24,
                        child: Container(
                          width: 136,
                          height: 136,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFF81C784)
                                .withValues(alpha: 0.16),
                          ),
                        ),
                      ),
                      Positioned(
                        right: 44,
                        bottom: -30,
                        child: Container(
                          width: 96,
                          height: 96,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFFFFE082)
                                .withValues(alpha: 0.22),
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: isWide ? 24 : 18,
                          vertical: isWide ? 22 : 18,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 6,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SolaterraShapedLogo(
                                        assetPath:
                                            SolaterraAssets.featureSolafarm,
                                        width: 34,
                                        height: 34,
                                        shadowColor: const Color(0xFF4F8E47),
                                        shadowOpacity: 0.28,
                                        shadowBlur: 4,
                                        fallbackBuilder: (_) => const Icon(
                                          Icons.sports_esports_rounded,
                                          color: SolaterraColors.forestGreen,
                                          size: 22,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: SolaterraColors.forestGreen
                                                .withValues(alpha: 0.10),
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                          child: const Text(
                                            'FEATURED EXPERIENCE',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontFamily:
                                                  SolaterraTheme.fontFamily,
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 0.5,
                                              color:
                                                  SolaterraColors.forestGreen,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'SOLAFARM',
                                    style: SolaterraTheme.heading(
                                      size: isWide ? 24 : 21,
                                      color: SolaterraColors.forestGreen,
                                    ).copyWith(
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.3,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Virtual Farming & Edukasi Interaktif',
                                    style: SolaterraTheme.body(
                                      size: isWide ? 14 : 13,
                                      color: SolaterraColors.charcoal
                                          .withValues(alpha: 0.82),
                                    ).copyWith(
                                      fontWeight: FontWeight.w600,
                                      height: 1.3,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 9,
                                    ),
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [
                                          Color(0xFF1B5E3A),
                                          Color(0xFF2E8B57),
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(999),
                                      boxShadow: [
                                        BoxShadow(
                                          color: SolaterraColors.forestGreen
                                              .withValues(alpha: 0.28),
                                          blurRadius: 12,
                                          offset: const Offset(0, 5),
                                        ),
                                      ],
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Flexible(
                                          child: Text(
                                            'Jelajahi SOLAFARM',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontFamily:
                                                  SolaterraTheme.fontFamily,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w800,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                        SizedBox(width: 6),
                                        Icon(
                                          Icons.arrow_forward_rounded,
                                          size: 15,
                                          color: Colors.white,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            // Ilustrasi virtual farming berukuran besar tanpa kotak putih, dengan bayangan mengikuti bentuk logo
                            SizedBox(
                              width: illustrationSize,
                              height: illustrationSize,
                              child: SolaterraShapedLogo(
                                assetPath: SolaterraAssets.featureSolafarm,
                                width: illustrationSize,
                                height: illustrationSize,
                                shadowColor: const Color(0xFF3E7A38),
                                shadowOpacity: 0.30,
                                shadowBlur: 7,
                                shadowOffset: const Offset(0, 5),
                                fallbackBuilder: (_) => const Icon(
                                  Icons.agriculture_rounded,
                                  size: 56,
                                  color: SolaterraColors.forestGreen,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// =============================
// FLOATING AI ASSISTANT (SOLALY)
// =============================

class SolalyFloatingAssistant extends StatefulWidget {
  final VoidCallback onTap;

  const SolalyFloatingAssistant({
    super.key,
    required this.onTap,
  });

  @override
  State<SolalyFloatingAssistant> createState() =>
      _SolalyFloatingAssistantState();
}

class _SolalyFloatingAssistantState extends State<SolalyFloatingAssistant>
    with SingleTickerProviderStateMixin {
  AnimationController? _floatController;
  Animation<double>? _floatOffset;

  @override
  void initState() {
    super.initState();
    final bindingName = WidgetsBinding.instance.runtimeType.toString();
    final isAutomatedTest = bindingName.contains('TestWidgetsFlutterBinding');
    if (!isAutomatedTest) {
      final controller = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 2400),
      )..repeat(reverse: true);
      _floatController = controller;
      _floatOffset = Tween<double>(begin: 0, end: -5).animate(
        CurvedAnimation(parent: controller, curve: Curves.easeInOutSine),
      );
    }
  }

  @override
  void dispose() {
    _floatController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final content = Tooltip(
      message: 'Tanya SOLALY',
      child: SolaterraInteractiveMotion(
        onTap: widget.onTap,
        hoverScale: 1.05,
        pressScale: 0.94,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [
                Color(0xFFEDE7FF), // Lavender
                Color(0xFFD9C7FF), // Purple
                Color(0xFFD6FAEA), // Mint
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.95),
              width: 1.6,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF7C3AED).withValues(alpha: 0.24),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
              BoxShadow(
                color: const Color(0xFF10B981).withValues(alpha: 0.14),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(999),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: const Key('home_solaly_fab'),
              borderRadius: BorderRadius.circular(999),
              onTap: widget.onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(7, 7, 13, 7),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SolaterraShapedLogo(
                      assetPath: SolaterraAssets.featureSolaly,
                      width: 38,
                      height: 38,
                      shadowColor: const Color(0xFF4C1D95),
                      shadowOpacity: 0.28,
                      shadowBlur: 4.5,
                      fallbackBuilder: (_) => const Icon(
                        Icons.auto_awesome_rounded,
                        size: 20,
                        color: Color(0xFF6D28D9),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'SOLALY',
                          style: TextStyle(
                            fontFamily: SolaterraTheme.fontFamily,
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF4C1D95),
                            height: 1.05,
                          ),
                        ),
                        Text(
                          'AI Asisten',
                          style: TextStyle(
                            fontFamily: SolaterraTheme.fontFamily,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F766E),
                            height: 1.1,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final anim = _floatOffset;
    if (anim == null) return content;

    return AnimatedBuilder(
      animation: anim,
      builder: (_, child) => Transform.translate(
        offset: Offset(0, anim.value),
        child: child,
      ),
      child: content,
    );
  }
}

// =============================
// KOMODITAS UNGGULAN (HORIZONTAL PASTEL CARDS)
// =============================

class HomeFeaturedCommoditiesStrip extends StatelessWidget {
  final List<SolaterraCropProfile> crops;
  final void Function(SolaterraCropProfile profile) onOpenCrop;
  final VoidCallback? onOpenPlantsTab;

  const HomeFeaturedCommoditiesStrip({
    super.key,
    required this.crops,
    required this.onOpenCrop,
    this.onOpenPlantsTab,
  });

  Color _pastelCardBg(String displayName) {
    final lower = displayName.toLowerCase();
    if (lower.contains('cabai')) return const Color(0xFFFFF0EE);
    if (lower.contains('tomat')) return const Color(0xFFFFF4E8);
    if (lower.contains('terong')) return const Color(0xFFF5EEFA);
    if (lower.contains('kentang')) return const Color(0xFFF8F2E6);
    return const Color(0xFFF3F9E8);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Komoditas Unggulan',
                    style: TextStyle(
                      color: SolaterraColors.forestGreen,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Cabai, Tomat, Terong, Kentang & Paprika',
                    style: TextStyle(color: Colors.black54, fontSize: 11),
                  ),
                ],
              ),
            ),
            if (onOpenPlantsTab != null)
              TextButton(
                key: const Key('home_open_plants_tab'),
                onPressed: onOpenPlantsTab,
                style: TextButton.styleFrom(
                  foregroundColor: SolaterraColors.forestGreen,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'Lihat Katalog',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 196,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: crops.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final crop = crops[index];
              final illustrationPath =
                  SolaterraAssets.illustrationForCrop(crop.cropId);
              final pastelBg = _pastelCardBg(crop.displayName);

              return SizedBox(
                width: 148,
                child: Container(
                  decoration: BoxDecoration(
                    color: SolaterraColors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: crop.accentColor.withValues(alpha: 0.16),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: SolaterraColors.charcoal.withValues(alpha: 0.04),
                        blurRadius: 12,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(22),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      key: Key('home_commodity_${crop.displayName}'),
                      onTap: () => onOpenCrop(crop),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Container(
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  color: pastelBg,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                padding: const EdgeInsets.all(4),
                                child: SolaterraShapedLogo(
                                  assetPath: illustrationPath,
                                  shadowColor: crop.accentColor,
                                  shadowOpacity: 0.24,
                                  shadowBlur: 4.5,
                                  shadowOffset: const Offset(0, 3),
                                  fallbackBuilder: (_) => CropPhotoWidget(
                                    profile: crop,
                                    fit: BoxFit.cover,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2.5,
                              ),
                              decoration: BoxDecoration(
                                color: crop.accentColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                crop.harvestWindowLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: SolaterraTheme.fontFamily,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  color: crop.accentColor,
                                ),
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              crop.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: SolaterraTheme.cardTitle(size: 13),
                            ),
                            Text(
                              crop.scientificName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: SolaterraTheme.caption(size: 10).copyWith(
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
