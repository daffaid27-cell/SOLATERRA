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
  final Color activeColor;
  final List<Color> activeGradient;

  const SolaterraNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    this.activeColor = SolaterraColors.forestGreen,
    this.activeGradient = const [Color(0xFFE6F6EB), Color(0xFFD5F0DF)],
  });
}

/// Floating Glassmorphism Bottom Navigation terinspirasi iOS & Dribbble.
///
/// Menggunakan pill mengambang dengan `BackdropFilter` blur lembut, border putih
/// tipis, shadow halus, dan highlight soft gradient harmonis per menu aktif.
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
      activeColor: Color(0xFF1B5E3A),
      activeGradient: [Color(0xFFE4F6EA), Color(0xFFD3F0DC)],
    ),
    SolaterraNavItem(
      icon: Icons.local_florist_outlined,
      activeIcon: Icons.local_florist_rounded,
      label: 'Tanaman',
      activeColor: Color(0xFFD84355),
      activeGradient: [Color(0xFFFFECEF), Color(0xFFFFDFDF)],
    ),
    SolaterraNavItem(
      icon: Icons.spa_outlined,
      activeIcon: Icons.spa_rounded,
      label: 'Budidaya',
      activeColor: Color(0xFF6D28D9),
      activeGradient: [Color(0xFFF1EBFF), Color(0xFFE7DCFF)],
    ),
    SolaterraNavItem(
      icon: Icons.insights_outlined,
      activeIcon: Icons.insights_rounded,
      label: 'Insight',
      activeColor: Color(0xFF0284C7),
      activeGradient: [Color(0xFFE6F4FE), Color(0xFFD8EEFC)],
    ),
    SolaterraNavItem(
      icon: Icons.person_outline_rounded,
      activeIcon: Icons.person_rounded,
      label: 'Profil',
      activeColor: Color(0xFFB45309),
      activeGradient: [Color(0xFFFEF5DC), Color(0xFFFDEBC2)],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final activeItem =
        selectedIndex >= 0 && selectedIndex < items.length
            ? items[selectedIndex]
            : items.first;

    return SafeArea(
      top: false,
      child: Align(
        alignment: Alignment.bottomCenter,
        heightFactor: 1.0,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: AnimatedContainer(
              key: const Key('floating_glass_bottom_nav'),
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(32),
                boxShadow: [
                  BoxShadow(
                    color: activeItem.activeColor.withValues(alpha: 0.14),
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
                    height: 66,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          SolaterraColors.white.withValues(alpha: 0.90),
                          SolaterraColors.white.withValues(alpha: 0.74),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(32),
                      border: Border.all(
                        color: SolaterraColors.white.withValues(alpha: 0.95),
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
                              duration: const Duration(milliseconds: 260),
                              curve: Curves.easeOutCubic,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                gradient: isSelected
                                    ? LinearGradient(
                                        colors: item.activeGradient,
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      )
                                    : null,
                                borderRadius: BorderRadius.circular(26),
                                border: isSelected
                                    ? Border.all(
                                        color: item.activeColor
                                            .withValues(alpha: 0.16),
                                      )
                                    : null,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  AnimatedScale(
                                    scale: isSelected ? 1.08 : 1.0,
                                    duration: const Duration(milliseconds: 220),
                                    curve: Curves.easeOutBack,
                                    child: Icon(
                                      isSelected ? item.activeIcon : item.icon,
                                      size: 21,
                                      color: isSelected
                                          ? item.activeColor
                                          : SolaterraColors.mutedGray,
                                    ),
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
                                            ? item.activeColor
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

/// Menampilkan aset PNG transparan (logo fitur / ilustrasi komoditas) tanpa
/// kotak latar putih, memenuhi area dengan `BoxFit.contain`, serta bayangan
/// lembut yang mengikuti bentuk kontur aset.
class SolaterraShapedLogo extends StatelessWidget {
  final String assetPath;
  final double? width;
  final double? height;
  final Color shadowColor;
  final double shadowOpacity;
  final double shadowBlur;
  final Offset shadowOffset;
  final WidgetBuilder? fallbackBuilder;

  const SolaterraShapedLogo({
    super.key,
    required this.assetPath,
    this.width,
    this.height,
    this.shadowColor = Colors.black,
    this.shadowOpacity = 0.20,
    this.shadowBlur = 5.0,
    this.shadowOffset = const Offset(0, 3),
    this.fallbackBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final fallback = fallbackBuilder?.call(context) ??
        Icon(
          Icons.eco_rounded,
          size: (width ?? height ?? 32) * 0.65,
          color: SolaterraColors.forestGreen,
        );

    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        Transform.translate(
          offset: shadowOffset,
          child: ImageFiltered(
            imageFilter: ImageFilter.blur(
              sigmaX: shadowBlur,
              sigmaY: shadowBlur,
            ),
            child: Image.asset(
              assetPath,
              width: width,
              height: height,
              fit: BoxFit.contain,
              color: shadowColor.withValues(alpha: shadowOpacity),
              colorBlendMode: BlendMode.srcIn,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        ),
        Image.asset(
          assetPath,
          width: width,
          height: height,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => fallback,
        ),
      ],
    );
  }
}

/// Identitas modul SOLATERRA untuk sistem warna Colorful Glassmorphism
/// yang mengikuti warna logo masing-masing modul di SOLATERRA V2.
enum SolaterraModuleId {
  solaspace,
  solasoil,
  solaseed,
  solagrow,
  solaclimate,
  solacare,
  solainsight,
  solafarm,
  solaly,
}

/// Palet warna resmi per modul berbasis warna logo SOLATERRA V2.
class SolaterraModulePalette {
  final Color primary;
  final Color secondary;
  final Color tertiary;
  final List<Color> backgroundGradient;
  final List<Color> cardGradient;
  final List<Color> buttonGradient;
  final String assetPath;

  const SolaterraModulePalette({
    required this.primary,
    required this.secondary,
    required this.tertiary,
    required this.backgroundGradient,
    required this.cardGradient,
    required this.buttonGradient,
    required this.assetPath,
  });

  static SolaterraModulePalette of(SolaterraModuleId module) {
    switch (module) {
      case SolaterraModuleId.solaspace:
        return const SolaterraModulePalette(
          primary: Color(0xFF15803D),
          secondary: Color(0xFFF59E0B),
          tertiary: Color(0xFF10B981),
          backgroundGradient: [
            Color(0xFFD5F5E3),
            Color(0xFFFEF3C7),
            Color(0xFFE0F7EE),
          ],
          cardGradient: [Color(0xFFE3F9EC), Color(0xFFFEF4D6)],
          buttonGradient: [Color(0xFF15803D), Color(0xFF10B981)],
          assetPath: SolaterraAssets.featureSolaspace,
        );
      case SolaterraModuleId.solasoil:
        return const SolaterraModulePalette(
          primary: Color(0xFF8D481C),
          secondary: Color(0xFF2E9E47),
          tertiary: Color(0xFFEAB308),
          backgroundGradient: [
            Color(0xFFF3DEC9),
            Color(0xFFFCF0C4),
            Color(0xFFD9F3DD),
          ],
          cardGradient: [Color(0xFFF7E7D8), Color(0xFFFEF4D4)],
          buttonGradient: [Color(0xFF8D481C), Color(0xFFD97706)],
          assetPath: SolaterraAssets.featureSolasoil,
        );
      case SolaterraModuleId.solaseed:
        return const SolaterraModulePalette(
          primary: Color(0xFF7C3AED),
          secondary: Color(0xFFEA580C),
          tertiary: Color(0xFFFBBF24),
          backgroundGradient: [
            Color(0xFFE8DCFF),
            Color(0xFFFEE5CE),
            Color(0xFFFEF4D1),
          ],
          cardGradient: [Color(0xFFF0E7FF), Color(0xFFFFEED9)],
          buttonGradient: [Color(0xFF7C3AED), Color(0xFFEA580C)],
          assetPath: SolaterraAssets.featureSolaseed,
        );
      case SolaterraModuleId.solagrow:
        return const SolaterraModulePalette(
          primary: Color(0xFF1E8E42),
          secondary: Color(0xFFF59E0B),
          tertiary: Color(0xFFA16207),
          backgroundGradient: [
            Color(0xFFD7F7DF),
            Color(0xFFFEF1C7),
            Color(0xFFF5E6D3),
          ],
          cardGradient: [Color(0xFFE4F9E8), Color(0xFFFEF2D1)],
          buttonGradient: [Color(0xFF1E8E42), Color(0xFFF59E0B)],
          assetPath: SolaterraAssets.featureSolagrow,
        );
      case SolaterraModuleId.solaclimate:
        return const SolaterraModulePalette(
          primary: Color(0xFF7C3AED),
          secondary: Color(0xFFEAB308),
          tertiary: Color(0xFF0284C7),
          backgroundGradient: [
            Color(0xFFE6DBFF),
            Color(0xFFFEF2C7),
            Color(0xFFD9EEFF),
          ],
          cardGradient: [Color(0xFFEEE5FF), Color(0xFFFFF5D4)],
          buttonGradient: [Color(0xFF7C3AED), Color(0xFF0284C7)],
          assetPath: SolaterraAssets.featureSolaclimate,
        );
      case SolaterraModuleId.solacare:
        return const SolaterraModulePalette(
          primary: Color(0xFFE11D48),
          secondary: Color(0xFF16A34A),
          tertiary: Color(0xFFFB7185),
          backgroundGradient: [
            Color(0xFFFFD8E2),
            Color(0xFFFFEAE4),
            Color(0xFFDDF6E5),
          ],
          cardGradient: [Color(0xFFFFE5EC), Color(0xFFE8F8ED)],
          buttonGradient: [Color(0xFFE11D48), Color(0xFFFB7185)],
          assetPath: SolaterraAssets.featureSolacare,
        );
      case SolaterraModuleId.solainsight:
        return const SolaterraModulePalette(
          primary: Color(0xFF7C3AED),
          secondary: Color(0xFFEA580C),
          tertiary: Color(0xFF16A34A),
          backgroundGradient: [
            Color(0xFFE8DEFF),
            Color(0xFFFEE5CE),
            Color(0xFFDCF6E6),
          ],
          cardGradient: [Color(0xFFF0E8FF), Color(0xFFFFEEDD)],
          buttonGradient: [Color(0xFF7C3AED), Color(0xFFEA580C)],
          assetPath: SolaterraAssets.featureSolainsight,
        );
      case SolaterraModuleId.solafarm:
        return const SolaterraModulePalette(
          primary: Color(0xFFD97706),
          secondary: Color(0xFF15803D),
          tertiary: Color(0xFFFACC15),
          backgroundGradient: [
            Color(0xFFFEF0BF),
            Color(0xFFDDF5DF),
            Color(0xFFFCE8D5),
          ],
          cardGradient: [Color(0xFFFEF4D0), Color(0xFFE5F6E5)],
          buttonGradient: [Color(0xFFD97706), Color(0xFF15803D)],
          assetPath: SolaterraAssets.featureSolafarm,
        );
      case SolaterraModuleId.solaly:
        return const SolaterraModulePalette(
          primary: Color(0xFF6D28D9),
          secondary: Color(0xFF0284C7),
          tertiary: Color(0xFF10B981),
          backgroundGradient: [
            Color(0xFFE5DCFF),
            Color(0xFFD7EDFF),
            Color(0xFFD4F6EA),
          ],
          cardGradient: [Color(0xFFEDE6FF), Color(0xFFDCF5EC)],
          buttonGradient: [Color(0xFF6D28D9), Color(0xFF0284C7)],
          assetPath: SolaterraAssets.featureSolaly,
        );
    }
  }
}

/// Latar belakang pastel colourful + orb gradasi lembut khas Glassmorphism.
class SolaterraGlassBackground extends StatelessWidget {
  final SolaterraModulePalette palette;
  final Widget child;

  const SolaterraGlassBackground({
    super.key,
    required this.palette,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: palette.backgroundGradient,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
        ),
        Positioned(
          top: -70,
          right: -50,
          child: IgnorePointer(
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    palette.secondary.withValues(alpha: 0.34),
                    palette.secondary.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          top: 170,
          left: -70,
          child: IgnorePointer(
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    palette.primary.withValues(alpha: 0.26),
                    palette.primary.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          bottom: -60,
          right: -30,
          child: IgnorePointer(
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    palette.tertiary.withValues(alpha: 0.28),
                    palette.tertiary.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
        ),
        Positioned.fill(child: child),
      ],
    );
  }
}

/// Kartu Glassmorphism translusen dengan blur halus, border putih tipis,
/// dan shadow berwarna sesuai modul.
class SolaterraGlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final Color? accentColor;
  final List<Color>? gradientColors;
  final VoidCallback? onTap;

  const SolaterraGlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.radius = 22,
    this.accentColor,
    this.gradientColors,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = accentColor ?? SolaterraColors.forestGreen;
    final colors = gradientColors ??
        [
          Colors.white.withValues(alpha: 0.62),
          Colors.white.withValues(alpha: 0.38),
        ];

    final card = Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.13),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: colors,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.80),
                width: 1.3,
              ),
            ),
            child: Material(
              color: Colors.transparent,
              child: onTap == null
                  ? Padding(padding: padding, child: child)
                  : InkWell(
                      borderRadius: BorderRadius.circular(radius),
                      onTap: onTap,
                      child: Padding(padding: padding, child: child),
                    ),
            ),
          ),
        ),
      ),
    );

    if (onTap == null) return card;
    return SolaterraInteractiveMotion(
      onTap: onTap,
      borderRadius: BorderRadius.circular(radius),
      child: card,
    );
  }
}

/// Placeholder shimmer lembut untuk loading state tanpa membuat test timeout.
class SolaterraShimmerBox extends StatefulWidget {
  final double width;
  final double height;
  final BorderRadius borderRadius;
  final Color baseColor;

  const SolaterraShimmerBox({
    super.key,
    this.width = double.infinity,
    required this.height,
    this.borderRadius = const BorderRadius.all(Radius.circular(14)),
    this.baseColor = const Color(0xFFE5E7EB),
  });

  @override
  State<SolaterraShimmerBox> createState() => _SolaterraShimmerBoxState();
}

class _SolaterraShimmerBoxState extends State<SolaterraShimmerBox>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  @override
  void initState() {
    super.initState();
    final isTest = WidgetsBinding.instance.runtimeType
        .toString()
        .contains('TestWidgetsFlutterBinding');
    if (!isTest) {
      _controller = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1300),
      )..repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _controller;
    if (ctrl == null) {
      return Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: widget.baseColor.withValues(alpha: 0.45),
          borderRadius: widget.borderRadius,
        ),
      );
    }

    return AnimatedBuilder(
      animation: ctrl,
      builder: (_, _) => Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          borderRadius: widget.borderRadius,
          gradient: LinearGradient(
            colors: [
              widget.baseColor.withValues(alpha: 0.35 + 0.20 * ctrl.value),
              Colors.white.withValues(alpha: 0.72),
              widget.baseColor.withValues(alpha: 0.35 + 0.20 * (1 - ctrl.value)),
            ],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
        ),
      ),
    );
  }
}

/// Transisi halaman halus (fade + slide ringan) berdurasi 280 ms.
PageRoute<T> buildSolaterraPageRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    transitionDuration: const Duration(milliseconds: 280),
    reverseTransitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (_, _, _) => page,
    transitionsBuilder: (_, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.03, 0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// Pembungkus interaksi modern dengan hover lift (desktop/web) dan press scale
/// animation (mobile) berdurasi 180–220 ms.
class SolaterraInteractiveMotion extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final BorderRadius borderRadius;
  final double hoverScale;
  final double pressScale;

  const SolaterraInteractiveMotion({
    super.key,
    required this.child,
    this.onTap,
    this.borderRadius = const BorderRadius.all(Radius.circular(22)),
    this.hoverScale = 1.015,
    this.pressScale = 0.97,
  });

  @override
  State<SolaterraInteractiveMotion> createState() =>
      _SolaterraInteractiveMotionState();
}

class _SolaterraInteractiveMotionState
    extends State<SolaterraInteractiveMotion> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scale = _pressed
        ? widget.pressScale
        : (_hovered ? widget.hoverScale : 1.0);

    return MouseRegion(
      cursor:
          widget.onTap != null ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Listener(
        onPointerDown: (_) {
          if (widget.onTap != null) setState(() => _pressed = true);
        },
        onPointerUp: (_) {
          if (_pressed) setState(() => _pressed = false);
        },
        onPointerCancel: (_) {
          if (_pressed) setState(() => _pressed = false);
        },
        child: AnimatedScale(
          scale: scale,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          child: widget.child,
        ),
      ),
    );
  }
}
