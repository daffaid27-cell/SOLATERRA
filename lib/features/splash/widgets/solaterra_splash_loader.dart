import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/splash/widgets/solaterra_brand_palette.dart';

/// Custom loading indicator minimalis & colorful sesuai identitas SOLATERRA.
/// Menggunakan 5 titik warna botani-Solanaceae yang berdenyut bergelombang
/// dan bilah progres halus di bawahnya.
class SolaterraSplashLoader extends StatelessWidget {
  final Animation<double> waveAnimation;
  final Animation<double> progressAnimation;

  const SolaterraSplashLoader({
    super.key,
    required this.waveAnimation,
    required this.progressAnimation,
  });

  static const List<Color> _dotColors = <Color>[
    SolaterraBrandPalette.botanicalGreen,
    SolaterraBrandPalette.goldenYellow,
    SolaterraBrandPalette.tomatoRed,
    SolaterraBrandPalette.waterBlue,
    SolaterraBrandPalette.eggplantPurple,
  ];

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Memuat SOLATERRA',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedBuilder(
            animation: waveAnimation,
            builder: (context, _) {
              final phase = waveAnimation.value * 2 * math.pi;
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: List<Widget>.generate(_dotColors.length, (index) {
                  final wave = math.sin(phase - index * 0.65);
                  final normalized = (wave + 1) * 0.5;
                  final scale = 0.78 + normalized * 0.42;
                  final offsetY = -normalized * 5.0;

                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: Transform.translate(
                      offset: Offset(0, offsetY),
                      child: Transform.scale(
                        scale: scale,
                        child: Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: _dotColors[index],
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: _dotColors[index].withValues(
                                  alpha: 0.28,
                                ),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              );
            },
          ),
          const SizedBox(height: 14),
          AnimatedBuilder(
            animation: progressAnimation,
            builder: (context, _) {
              final fraction = progressAnimation.value.clamp(0.08, 1.0);
              return Container(
                width: 128,
                height: 4.5,
                decoration: BoxDecoration(
                  color: SolaterraBrandPalette.softSand,
                  borderRadius: BorderRadius.circular(99),
                ),
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: fraction,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(99),
                      gradient: const LinearGradient(
                        colors: <Color>[
                          SolaterraBrandPalette.forestGreen,
                          SolaterraBrandPalette.botanicalGreen,
                          SolaterraBrandPalette.goldenYellow,
                          SolaterraBrandPalette.tomatoRed,
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
