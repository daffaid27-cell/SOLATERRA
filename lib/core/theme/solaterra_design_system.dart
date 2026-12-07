import 'dart:ui';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:solaterra/core/constants/solaterra_assets.dart';

/// Palet warna resmi SOLATERRA 2.0 — Minimalist Colourful Organic-Tech.
///
/// Filosofi: White is the canvas, botanical colours are the accents.
class SolaterraColors {
  SolaterraColors._();

  static const Color forestGreen = Color(0xFF1B4D2E);
  static const Color botanicalGreen = Color(0xFF7EA84A);
  static const Color lightGreen = Color(0xFFA8C66C);
  static const Color tomatoRed = Color(0xFFC34449);
  static const Color eggplantPurple = Color(0xFF6A3D7A);
  static const Color waterBlue = Color(0xFF3B8EDC);
  static const Color soilBrown = Color(0xFF8B5E3C);
  static const Color goldenYellow = Color(0xFFF4B740);
  static const Color warmCream = Color(0xFFF7F4E8);
  static const Color white = Color(0xFFFFFFFF);
  static const Color offWhite = Color(0xFFFFFCF6);
  static const Color charcoal = Color(0xFF27352D);
  static const Color mutedGray = Color(0xFF858B84);

  static const Color borderSoft = Color(0xFFE7EAE5);
}

/// Sistem tipografi & tema global SOLATERRA 2.0 berbasis Montserrat.
class SolaterraTheme {
  SolaterraTheme._();

  static const String fontFamily = 'Montserrat';

  static TextStyle heading({
    double size = 22,
    Color color = SolaterraColors.charcoal,
  }) =>
      TextStyle(
        fontFamily: fontFamily,
        fontSize: size,
        fontWeight: FontWeight.w700,
        color: color,
        letterSpacing: -0.3,
      );

  static TextStyle sectionTitle({
    double size = 16,
    Color color = SolaterraColors.charcoal,
  }) =>
      TextStyle(
        fontFamily: fontFamily,
        fontSize: size,
        fontWeight: FontWeight.w600,
        color: color,
      );

  static TextStyle cardTitle({
    double size = 14.5,
    Color color = SolaterraColors.charcoal,
  }) =>
      TextStyle(
        fontFamily: fontFamily,
        fontSize: size,
        fontWeight: FontWeight.w600,
        color: color,
      );

  static TextStyle body({
    double size = 13.5,
    Color color = SolaterraColors.charcoal,
  }) =>
      TextStyle(
        fontFamily: fontFamily,
        fontSize: size,
        fontWeight: FontWeight.w400,
        color: color,
        height: 1.45,
      );

  static TextStyle caption({
    double size = 11.5,
    Color color = SolaterraColors.mutedGray,
  }) =>
      TextStyle(
        fontFamily: fontFamily,
        fontSize: size,
        fontWeight: FontWeight.w400,
        color: color,
      );

  static ThemeData buildLightTheme() {
    final baseScheme = ColorScheme.fromSeed(
      seedColor: SolaterraColors.forestGreen,
      primary: SolaterraColors.forestGreen,
      secondary: SolaterraColors.botanicalGreen,
      surface: SolaterraColors.white,
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: SolaterraColors.white,
      colorScheme: baseScheme.copyWith(
        primary: SolaterraColors.forestGreen,
        secondary: SolaterraColors.botanicalGreen,
        surface: SolaterraColors.white,
        onSurface: SolaterraColors.charcoal,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: SolaterraColors.white,
        foregroundColor: SolaterraColors.charcoal,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: SolaterraColors.charcoal,
        ),
      ),
      cardTheme: CardThemeData(
        color: SolaterraColors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: SolaterraColors.borderSoft),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: SolaterraColors.forestGreen,
          foregroundColor: SolaterraColors.white,
          minimumSize: const Size(0, 48),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: SolaterraColors.forestGreen,
          minimumSize: const Size(0, 48),
          side: BorderSide(
            color: SolaterraColors.forestGreen.withValues(alpha: 0.25),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: SolaterraColors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: SolaterraColors.borderSoft),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: SolaterraColors.borderSoft),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(
            color: SolaterraColors.forestGreen,
            width: 1.5,
          ),
        ),
      ),
    );
  }
}

/// Card komponen standar SOLATERRA 2.0: radius 20px, background putih,
/// shadow lembut, dan padding 16px.
class SolaterraSurfaceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final Color backgroundColor;
  final Color? borderColor;
  final VoidCallback? onTap;

  const SolaterraSurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.radius = 20,
    this.backgroundColor = SolaterraColors.white,
    this.borderColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final content = Container(
      margin: margin,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: borderColor ?? SolaterraColors.borderSoft,
        ),
        boxShadow: [
          BoxShadow(
            color: SolaterraColors.charcoal.withValues(alpha: 0.045),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(radius),
        child: onTap == null
            ? Padding(padding: padding, child: child)
            : InkWell(
                borderRadius: BorderRadius.circular(radius),
                onTap: onTap,
                child: Padding(padding: padding, child: child),
              ),
      ),
    );
    return content;
  }
}

/// Menampilkan logo resmi SOLATERRA tanpa mengubah bentuk, proporsi, atau warna.
class SolaterraOfficialLogo extends StatelessWidget {
  final double height;
  final double? width;
  final BorderRadius borderRadius;

  const SolaterraOfficialLogo({
    super.key,
    this.height = 40,
    this.width,
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: borderRadius,
      child: Image.asset(
        SolaterraAssets.brandSymbol,
        height: height,
        width: width ?? height,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => Container(
          height: height,
          width: width ?? height,
          decoration: BoxDecoration(
            color: SolaterraColors.warmCream,
            borderRadius: borderRadius,
          ),
          child: const Icon(
            Icons.spa_rounded,
            color: SolaterraColors.forestGreen,
          ),
        ),
      ),
    );
  }
}

/// Item destinasi navigasi utama SOLATERRA.
class SolaterraNavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;

  const SolaterraNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });
}

/// Floating Glassmorphism Bottom Navigation terinspirasi iOS.
///
/// Menggunakan pill mengambang dengan `BackdropFilter` blur lembut, border putih
/// tipis, shadow halus, dan highlight hijau lembut pada item aktif.
class SolaterraFloatingGlassNav extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<SolaterraNavItem> items;

  const SolaterraFloatingGlassNav({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    this.items = defaultItems,
  });

  static const List<SolaterraNavItem> defaultItems = [
    SolaterraNavItem(
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
      label: 'Beranda',
    ),
    SolaterraNavItem(
      icon: Icons.local_florist_outlined,
      activeIcon: Icons.local_florist_rounded,
      label: 'Tanaman',
    ),
    SolaterraNavItem(
      icon: Icons.spa_outlined,
      activeIcon: Icons.spa_rounded,
      label: 'Budidaya',
    ),
    SolaterraNavItem(
      icon: Icons.insights_outlined,
      activeIcon: Icons.insights_rounded,
      label: 'Insight',
    ),
    SolaterraNavItem(
      icon: Icons.person_outline_rounded,
      activeIcon: Icons.person_rounded,
      label: 'Profil',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Align(
        alignment: Alignment.bottomCenter,
        heightFactor: 1.0,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Container(
              key: const Key('floating_glass_bottom_nav'),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(32),
                boxShadow: [
                  BoxShadow(
                    color: SolaterraColors.forestGreen.withValues(alpha: 0.12),
                    blurRadius: 28,
                    spreadRadius: -4,
                    offset: const Offset(0, 12),
                  ),
                  BoxShadow(
                    color: SolaterraColors.charcoal.withValues(alpha: 0.06),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(32),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                  child: Container(
                    height: 64,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          SolaterraColors.white.withValues(alpha: 0.86),
                          SolaterraColors.white.withValues(alpha: 0.68),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(32),
                      border: Border.all(
                        color: SolaterraColors.white.withValues(alpha: 0.94),
                        width: 1.5,
                      ),
                    ),
                    child: Row(
                      children: List.generate(items.length, (index) {
                        final item = items[index];
                        final isSelected = index == selectedIndex;
                        return Expanded(
                          child: InkWell(
                            key: Key('glass_nav_item_$index'),
                            borderRadius: BorderRadius.circular(26),
                            onTap: () => onDestinationSelected(index),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 240),
                              curve: Curves.easeOutCubic,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? SolaterraColors.botanicalGreen.withValues(
                                        alpha: 0.18,
                                      )
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(26),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    isSelected ? item.activeIcon : item.icon,
                                    size: 21,
                                    color: isSelected
                                        ? SolaterraColors.forestGreen
                                        : SolaterraColors.mutedGray,
                                  ),
                                  const SizedBox(height: 2),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      item.label,
                                      maxLines: 1,
                                      style: TextStyle(
                                        fontFamily: SolaterraTheme.fontFamily,
                                        fontSize: 10,
                                        fontWeight: isSelected
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: isSelected
                                            ? SolaterraColors.forestGreen
                                            : SolaterraColors.mutedGray,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
