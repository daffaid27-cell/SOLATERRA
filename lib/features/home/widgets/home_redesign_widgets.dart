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
// KARTU FITUR UNGGULAN (SOLAFARM & SOLALY)
// =============================

class HomeFeaturedDuoCards extends StatelessWidget {
  final VoidCallback onOpenSolafarm;
  final VoidCallback onOpenSolaly;

  const HomeFeaturedDuoCards({
    super.key,
    required this.onOpenSolafarm,
    required this.onOpenSolaly,
  });

  @override
  Widget build(BuildContext context) {
    final solafarmCard = _FeaturedHighlightCard(
      cardKey: const Key('home_open_solafarm'),
      title: 'SOLAFARM',
      subtitle: 'Virtual Farming & Edukasi Interaktif',
      ctaLabel: 'Jelajahi',
      imageAsset: SolaterraAssets.featureSolafarm,
      gradientColors: const [Color(0xFFFFF8DF), Color(0xFFEEF7E5)],
      borderColor: const Color(0xFFD9B24C).withValues(alpha: 0.35),
      accentColor: SolaterraColors.forestGreen,
      onTap: onOpenSolafarm,
    );

    final solalyCard = _FeaturedHighlightCard(
      cardKey: const Key('home_solaly_fab'),
      title: 'SOLALY',
      subtitle: 'Asisten Pintar Budidaya',
      ctaLabel: 'Mulai Chat',
      imageAsset: SolaterraAssets.featureSolaly,
      gradientColors: const [Color(0xFFF3EEFF), Color(0xFFEEF8FF)],
      borderColor: const Color(0xFF6A3D7A).withValues(alpha: 0.24),
      accentColor: SolaterraColors.eggplantPurple,
      onTap: onOpenSolaly,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 320) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: solafarmCard),
                const SizedBox(width: 12),
                Expanded(child: solalyCard),
              ],
            ),
          );
        }
        return Column(
          children: [
            solafarmCard,
            const SizedBox(height: 12),
            solalyCard,
          ],
        );
      },
    );
  }
}

class _FeaturedHighlightCard extends StatelessWidget {
  final Key cardKey;
  final String title;
  final String subtitle;
  final String ctaLabel;
  final String imageAsset;
  final List<Color> gradientColors;
  final Color borderColor;
  final Color accentColor;
  final VoidCallback onTap;

  const _FeaturedHighlightCard({
    required this.cardKey,
    required this.title,
    required this.subtitle,
    required this.ctaLabel,
    required this.imageAsset,
    required this.gradientColors,
    required this.borderColor,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: SolaterraColors.charcoal.withValues(alpha: 0.045),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: cardKey,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.06),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Image.asset(
                        imageAsset,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Icon(
                          Icons.spa_rounded,
                          color: accentColor,
                          size: 24,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.85),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.arrow_forward_rounded,
                        size: 16,
                        color: accentColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: SolaterraTheme.cardTitle(
                    size: 15,
                    color: accentColor,
                  ).copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: SolaterraTheme.caption(
                    size: 11.5,
                    color: SolaterraColors.charcoal.withValues(alpha: 0.78),
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: accentColor,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    ctaLabel,
                    style: const TextStyle(
                      fontFamily: SolaterraTheme.fontFamily,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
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
                                padding: const EdgeInsets.all(6),
                                child: Image.asset(
                                  illustrationPath,
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, _, _) => CropPhotoWidget(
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
