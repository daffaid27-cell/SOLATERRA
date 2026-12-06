// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/splash/widgets/solaterra_brand_palette.dart';
import 'package:solaterra/features/splash/widgets/solaterra_logo_mark.dart';
import 'package:solaterra/features/welcome/widgets/solaterra_welcome_illustration.dart';

/// Halaman Welcome Screen SOLATERRA setelah Splash Screen:
/// - Mengusung palet warm cream / off-white & aksen warna SOLATERRA seimbang
/// - Menampilkan Logo resmi, ilustrasi pertanian modern floating, judul,
///   deskripsi singkat Solanaceae, serta tombol Masuk & Daftar Akun
/// - Responsif untuk smartphone, tablet, dan desktop
class SolaterraWelcomePage extends StatefulWidget {
  final VoidCallback onLoginPressed;
  final VoidCallback onRegisterPressed;

  const SolaterraWelcomePage({
    super.key,
    required this.onLoginPressed,
    required this.onRegisterPressed,
  });

  @override
  State<SolaterraWelcomePage> createState() => _SolaterraWelcomePageState();
}

class _SolaterraWelcomePageState extends State<SolaterraWelcomePage>
    with TickerProviderStateMixin {
  late final AnimationController _entranceController;
  late final AnimationController _floatController;

  late final Animation<double> _headerFade;
  late final Animation<Offset> _headerSlide;
  late final Animation<double> _illustrationFade;
  late final Animation<Offset> _illustrationSlide;
  late final Animation<double> _textFade;
  late final Animation<Offset> _textSlide;
  late final Animation<double> _actionsFade;
  late final Animation<Offset> _actionsSlide;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    )..forward();
    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4200),
    )..repeat();

    _headerFade = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.0, 0.45, curve: Curves.easeOut),
    );
    _headerSlide = _slideTween(0.0, 0.48, beginY: 0.14);

    _illustrationFade = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.14, 0.65, curve: Curves.easeOut),
    );
    _illustrationSlide = _slideTween(0.14, 0.68, beginY: 0.12);

    _textFade = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.32, 0.82, curve: Curves.easeOut),
    );
    _textSlide = _slideTween(0.32, 0.84, beginY: 0.16);

    _actionsFade = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.48, 1.0, curve: Curves.easeOut),
    );
    _actionsSlide = _slideTween(0.48, 1.0, beginY: 0.18);
  }

  Animation<Offset> _slideTween(
    double beginInterval,
    double endInterval, {
    double beginY = 0.16,
  }) {
    return Tween<Offset>(
      begin: Offset(0, beginY),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: Interval(beginInterval, endInterval, curve: Curves.easeOutCubic),
      ),
    );
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _floatController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('solaterra_welcome_scaffold'),
      backgroundColor: SolaterraBrandPalette.warmCream,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              SolaterraBrandPalette.offWhite,
              SolaterraBrandPalette.warmCream,
              Color(0xFFF5EDE0),
            ],
            stops: <double>[0.0, 0.55, 1.0],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 820;
              return SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: isWide ? 48 : 24,
                  vertical: isWide ? 36 : 20,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: (constraints.maxHeight - (isWide ? 72 : 40))
                        .clamp(0.0, double.infinity),
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: isWide ? 960 : 460,
                      ),
                      child: isWide
                          ? _buildWideLayout(constraints)
                          : _buildCompactLayout(constraints),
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

  Widget _buildCompactLayout(BoxConstraints constraints) {
    final illustrationHeight =
        (constraints.maxHeight * 0.30).clamp(176.0, 240.0);

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(child: _buildBrandHeader()),
        const SizedBox(height: 22),
        FadeTransition(
          opacity: _illustrationFade,
          child: SlideTransition(
            position: _illustrationSlide,
            child: Center(
              child: SolaterraWelcomeIllustration(
                key: const Key('welcome_illustration'),
                floatAnimation: _floatController,
                maxHeight: illustrationHeight,
              ),
            ),
          ),
        ),
        const SizedBox(height: 26),
        _buildCopySection(centered: true),
        const SizedBox(height: 28),
        _buildActionButtons(),
      ],
    );
  }

  Widget _buildWideLayout(BoxConstraints constraints) {
    final illustrationHeight =
        (constraints.maxHeight * 0.50).clamp(240.0, 320.0);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          flex: 6,
          child: FadeTransition(
            opacity: _illustrationFade,
            child: SlideTransition(
              position: _illustrationSlide,
              child: Center(
                child: SolaterraWelcomeIllustration(
                  key: const Key('welcome_illustration'),
                  floatAnimation: _floatController,
                  maxHeight: illustrationHeight,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 44),
        Expanded(
          flex: 5,
          child: Container(
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: SolaterraBrandPalette.offWhite,
              borderRadius: BorderRadius.circular(32),
              border: Border.all(
                color: SolaterraBrandPalette.softSand,
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: SolaterraBrandPalette.soilBrown.withValues(alpha: 0.07),
                  blurRadius: 28,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: _buildBrandHeader(),
                ),
                const SizedBox(height: 24),
                _buildCopySection(centered: false),
                const SizedBox(height: 28),
                _buildActionButtons(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBrandHeader() {
    return FadeTransition(
      opacity: _headerFade,
      child: SlideTransition(
        position: _headerSlide,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            key: const Key('welcome_brand_header'),
            mainAxisSize: MainAxisSize.min,
            children: [
              const SolaterraLogoMark(
                key: Key('welcome_logo_mark'),
                size: 46,
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'SOLATERRA',
                    style: SolaterraBrandPalette.textStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2.0,
                      color: SolaterraBrandPalette.forestGreen,
                    ),
                  ),
                  Text(
                    'Smart Agriculture Platform',
                    style: SolaterraBrandPalette.textStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: SolaterraBrandPalette.soilBrown.withValues(
                        alpha: 0.80,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCopySection({required bool centered}) {
    final align = centered ? TextAlign.center : TextAlign.start;
    final crossAxis =
        centered ? CrossAxisAlignment.center : CrossAxisAlignment.start;

    return FadeTransition(
      opacity: _textFade,
      child: SlideTransition(
        position: _textSlide,
        child: Column(
          crossAxisAlignment: crossAxis,
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildFeatureChips(centered: centered),
            const SizedBox(height: 16),
            Text(
              'Selamat Datang di SOLATERRA',
              key: const Key('welcome_title'),
              textAlign: align,
              style: SolaterraBrandPalette.textStyle(
                fontSize: 25,
                fontWeight: FontWeight.w800,
                height: 1.24,
                color: SolaterraBrandPalette.forestGreen,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Platform pertanian pintar untuk merawat, menganalisis, dan memanen komoditas Solanaceae dengan dukungan AI serta pantauan cuaca terpadu.',
              key: const Key('welcome_description'),
              textAlign: align,
              style: SolaterraBrandPalette.textStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                height: 1.55,
                color: SolaterraBrandPalette.soilBrown.withValues(alpha: 0.88),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeatureChips({required bool centered}) {
    return Wrap(
      alignment: centered ? WrapAlignment.center : WrapAlignment.start,
      spacing: 8,
      runSpacing: 8,
      children: const [
        _WelcomeHighlightChip(
          label: 'AI Tanaman & Tanah',
          dotColor: SolaterraBrandPalette.tomatoRed,
        ),
        _WelcomeHighlightChip(
          label: 'Pantau Cuaca',
          dotColor: SolaterraBrandPalette.waterBlue,
        ),
        _WelcomeHighlightChip(
          label: '7 Komoditas Solanaceae',
          dotColor: SolaterraBrandPalette.goldenYellow,
        ),
      ],
    );
  }

  Widget _buildActionButtons() {
    return FadeTransition(
      opacity: _actionsFade,
      child: SlideTransition(
        position: _actionsSlide,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            _SolaterraWelcomeButton(
              key: const Key('welcome_login_button'),
              label: 'Masuk',
              icon: Icons.login_rounded,
              isPrimary: true,
              onPressed: widget.onLoginPressed,
            ),
            const SizedBox(height: 12),
            _SolaterraWelcomeButton(
              key: const Key('welcome_register_button'),
              label: 'Daftar Akun',
              icon: Icons.person_add_alt_1_rounded,
              isPrimary: false,
              onPressed: widget.onRegisterPressed,
            ),
          ],
        ),
      ),
    );
  }
}

class _WelcomeHighlightChip extends StatelessWidget {
  final String label;
  final Color dotColor;

  const _WelcomeHighlightChip({
    required this.label,
    required this.dotColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: SolaterraBrandPalette.offWhite,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: SolaterraBrandPalette.softSand,
          width: 1.2,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: SolaterraBrandPalette.textStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: SolaterraBrandPalette.forestGreen,
            ),
          ),
        ],
      ),
    );
  }
}

/// Tombol interaktif dengan efek tekan (scale press feedback) & shadow lembut.
class _SolaterraWelcomeButton extends StatefulWidget {
  final String label;
  final IconData icon;
  final bool isPrimary;
  final VoidCallback onPressed;

  const _SolaterraWelcomeButton({
    super.key,
    required this.label,
    required this.icon,
    required this.isPrimary,
    required this.onPressed,
  });

  @override
  State<_SolaterraWelcomeButton> createState() =>
      _SolaterraWelcomeButtonState();
}

class _SolaterraWelcomeButtonState extends State<_SolaterraWelcomeButton> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = widget.isPrimary
        ? SolaterraBrandPalette.forestGreen
        : SolaterraBrandPalette.offWhite;
    final fgColor = widget.isPrimary
        ? SolaterraBrandPalette.offWhite
        : SolaterraBrandPalette.forestGreen;

    return AnimatedScale(
      scale: _pressed ? 0.97 : 1.0,
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOutCubic,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(18),
          border: widget.isPrimary
              ? null
              : Border.all(
                  color: SolaterraBrandPalette.forestGreen.withValues(
                    alpha: 0.28,
                  ),
                  width: 1.5,
                ),
          boxShadow: [
            BoxShadow(
              color: widget.isPrimary
                  ? SolaterraBrandPalette.forestGreen.withValues(
                      alpha: _pressed ? 0.14 : 0.24,
                    )
                  : SolaterraBrandPalette.soilBrown.withValues(
                      alpha: _pressed ? 0.04 : 0.08,
                    ),
              blurRadius: _pressed ? 8 : 16,
              offset: Offset(0, _pressed ? 2 : 6),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTapDown: (_) => _setPressed(true),
            onTapCancel: () => _setPressed(false),
            onTap: () {
              _setPressed(false);
              widget.onPressed();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(widget.icon, size: 19, color: fgColor),
                  const SizedBox(width: 9),
                  Text(
                    widget.label,
                    style: SolaterraBrandPalette.textStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: fgColor,
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
