// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/splash/widgets/solaterra_brand_palette.dart';
import 'package:solaterra/features/splash/widgets/solaterra_logo_mark.dart';
import 'package:solaterra/features/splash/widgets/solaterra_splash_decorations.dart';
import 'package:solaterra/features/splash/widgets/solaterra_splash_loader.dart';

/// Halaman Splash Screen resmi SOLATERRA:
/// - Latar warm cream & off-white yang lega (tidak didominasi hijau)
/// - Elemen botani & Solanaceae rounded yang melayang halus
/// - Animasi logo fade & scale, tipografi Montserrat, dan loader colorful
/// - Memanggil [onCompleted] saat durasi tampil selesai untuk transisi halus
class SolaterraSplashPage extends StatefulWidget {
  final Duration displayDuration;
  final VoidCallback? onCompleted;

  const SolaterraSplashPage({
    super.key,
    this.displayDuration = const Duration(milliseconds: 2200),
    this.onCompleted,
  });

  @override
  State<SolaterraSplashPage> createState() => _SolaterraSplashPageState();
}

class _SolaterraSplashPageState extends State<SolaterraSplashPage>
    with TickerProviderStateMixin {
  late final AnimationController _entranceController;
  late final AnimationController _floatController;
  late final AnimationController _waveController;
  late final AnimationController _progressController;

  late final Animation<double> _logoOpacity;
  late final Animation<double> _logoScale;
  late final Animation<double> _titleOpacity;
  late final Animation<Offset> _titleSlide;
  late final Animation<double> _subtitleOpacity;
  late final Animation<double> _loaderOpacity;
  late final Animation<double> _progressCurve;

  bool _didNotifyComplete = false;

  @override
  void initState() {
    super.initState();

    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4400),
    )..repeat();
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
    _progressController = AnimationController(
      vsync: this,
      duration: widget.displayDuration,
    );

    _logoOpacity = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.0, 0.52, curve: Curves.easeOut),
    );
    _logoScale = Tween<double>(begin: 0.78, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.0, 0.65, curve: Curves.easeOutBack),
      ),
    );

    _titleOpacity = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.28, 0.74, curve: Curves.easeOut),
    );
    _titleSlide = Tween<Offset>(
      begin: const Offset(0, 0.20),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.28, 0.78, curve: Curves.easeOutCubic),
      ),
    );

    _subtitleOpacity = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.45, 0.88, curve: Curves.easeOut),
    );
    _loaderOpacity = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.56, 1.0, curve: Curves.easeOut),
    );
    _progressCurve = CurvedAnimation(
      parent: _progressController,
      curve: Curves.easeInOutCubic,
    );

    _progressController.addStatusListener(_handleProgressStatus);

    _entranceController.forward();
    if (widget.displayDuration == Duration.zero) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _notifyCompleted());
    } else {
      _progressController.forward();
    }
  }

  void _handleProgressStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _notifyCompleted();
    }
  }

  void _notifyCompleted() {
    if (_didNotifyComplete || !mounted) return;
    _didNotifyComplete = true;
    widget.onCompleted?.call();
  }

  @override
  void dispose() {
    _progressController.removeStatusListener(_handleProgressStatus);
    _entranceController.dispose();
    _floatController.dispose();
    _waveController.dispose();
    _progressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shortestSide = MediaQuery.sizeOf(context).shortestSide;
    final logoSize = (shortestSide * 0.27).clamp(96.0, 128.0);

    return Scaffold(
      key: const Key('solaterra_splash_scaffold'),
      backgroundColor: SolaterraBrandPalette.warmCream,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              SolaterraBrandPalette.offWhite,
              SolaterraBrandPalette.warmCream,
              Color(0xFFF6EFE1),
            ],
            stops: <double>[0.0, 0.58, 1.0],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            SolaterraFloatingDecorations(floatAnimation: _floatController),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 28,
                      vertical: 24,
                    ),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: (constraints.maxHeight - 48).clamp(
                          0.0,
                          double.infinity,
                        ),
                      ),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FadeTransition(
                              opacity: _logoOpacity,
                              child: ScaleTransition(
                                scale: _logoScale,
                                child: _buildHaloedLogo(logoSize),
                              ),
                            ),
                            const SizedBox(height: 24),
                            FadeTransition(
                              opacity: _titleOpacity,
                              child: SlideTransition(
                                position: _titleSlide,
                                child: Text(
                                  'SOLATERRA',
                                  key: const Key('splash_brand_title'),
                                  textAlign: TextAlign.center,
                                  style: SolaterraBrandPalette.textStyle(
                                    fontSize: 29,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 3.0,
                                    color: SolaterraBrandPalette.forestGreen,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            FadeTransition(
                              opacity: _subtitleOpacity,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Smart Agriculture Platform',
                                    key: const Key('splash_brand_subtitle'),
                                    textAlign: TextAlign.center,
                                    style: SolaterraBrandPalette.textStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.3,
                                      color: SolaterraBrandPalette.soilBrown
                                          .withValues(alpha: 0.88),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  _buildBrandAccentPill(),
                                ],
                              ),
                            ),
                            const SizedBox(height: 44),
                            FadeTransition(
                              opacity: _loaderOpacity,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SolaterraSplashLoader(
                                    key: const Key('solaterra_splash_loader'),
                                    waveAnimation: _waveController,
                                    progressAnimation: _progressCurve,
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    'Menyiapkan kebun pintar Anda...',
                                    textAlign: TextAlign.center,
                                    style: SolaterraBrandPalette.textStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                      letterSpacing: 0.2,
                                      color: SolaterraBrandPalette.soilBrown
                                          .withValues(alpha: 0.72),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHaloedLogo(double logoSize) {
    return Stack(
      alignment: Alignment.center,
      children: [
        AnimatedBuilder(
          animation: _floatController,
          builder: (context, _) {
            final pulse = 1.0 + 0.035 * ((_floatController.value - 0.5).abs() * 2);
            return Transform.scale(
              scale: pulse,
              child: Container(
                width: logoSize + 28,
                height: logoSize + 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: SolaterraBrandPalette.goldenYellow.withValues(
                    alpha: 0.11,
                  ),
                  border: Border.all(
                    color: SolaterraBrandPalette.softSand.withValues(alpha: 0.8),
                    width: 1.2,
                  ),
                ),
              ),
            );
          },
        ),
        SolaterraLogoMark(
          key: const Key('solaterra_splash_logo'),
          size: logoSize,
        ),
      ],
    );
  }

  Widget _buildBrandAccentPill() {
    const dots = <Color>[
      SolaterraBrandPalette.tomatoRed,
      SolaterraBrandPalette.goldenYellow,
      SolaterraBrandPalette.botanicalGreen,
      SolaterraBrandPalette.waterBlue,
      SolaterraBrandPalette.eggplantPurple,
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: SolaterraBrandPalette.offWhite,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: SolaterraBrandPalette.softSand,
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: SolaterraBrandPalette.soilBrown.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < dots.length; i++) ...[
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: dots[i],
                  shape: BoxShape.circle,
                ),
              ),
              if (i < dots.length - 1) const SizedBox(width: 4),
            ],
            const SizedBox(width: 8),
            Text(
              'Solanaceae Smart Farming',
              style: SolaterraBrandPalette.textStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: SolaterraBrandPalette.forestGreen,
                letterSpacing: 0.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Gerbang pembuka aplikasi yang menampilkan [SolaterraSplashPage] terlebih dahulu
/// lalu bertransisi halus menuju [childBuilder] (mis. `AuthGate`).
class SolaterraSplashGate extends StatefulWidget {
  final bool enabled;
  final Duration displayDuration;
  final WidgetBuilder childBuilder;

  const SolaterraSplashGate({
    super.key,
    this.enabled = true,
    this.displayDuration = const Duration(milliseconds: 2200),
    required this.childBuilder,
  });

  @override
  State<SolaterraSplashGate> createState() => _SolaterraSplashGateState();
}

class _SolaterraSplashGateState extends State<SolaterraSplashGate> {
  late bool _showingSplash = widget.enabled;

  void _completeSplash() {
    if (!mounted || !_showingSplash) return;
    setState(() => _showingSplash = false);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 480),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) {
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.985, end: 1.0).animate(animation),
            child: child,
          ),
        );
      },
      child: _showingSplash
          ? SolaterraSplashPage(
              key: const ValueKey('solaterra_splash_view'),
              displayDuration: widget.displayDuration,
              onCompleted: _completeSplash,
            )
          : KeyedSubtree(
              key: const ValueKey('solaterra_main_gate_view'),
              child: widget.childBuilder(context),
            ),
    );
  }
}
