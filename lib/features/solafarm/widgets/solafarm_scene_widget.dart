import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/solafarm/data/solafarm_catalog.dart';
import 'package:solaterra/features/solafarm/models/solafarm_models.dart';

/// Panggung visual lahan pertanian virtual SOLA FARM dengan 4 tahap pertumbuhan
/// (Seed, Sprout, Mature Plant, Harvest) serta animasi interaktif untuk
/// 6 aktivitas utama (menanam, menyiram, memupuk, membersihkan gulma,
/// memeriksa tanaman, dan memanen).
class SolaFarmSceneWidget extends StatefulWidget {
  final FarmActivePlant? plant;
  final FarmVisualEffectType? activeEffect;
  final int effectRevision;

  const SolaFarmSceneWidget({
    super.key,
    required this.plant,
    this.activeEffect,
    this.effectRevision = 0,
  });

  @override
  State<SolaFarmSceneWidget> createState() => _SolaFarmSceneWidgetState();
}

class _SolaFarmSceneWidgetState extends State<SolaFarmSceneWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _effectController;
  FarmVisualEffectType? _playingEffect;

  @override
  void initState() {
    super.initState();
    _effectController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1350),
    );
    _effectController.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        setState(() => _playingEffect = null);
      }
    });
    if (widget.activeEffect != null && widget.effectRevision > 0) {
      _triggerEffect(widget.activeEffect!);
    }
  }

  @override
  void didUpdateWidget(covariant SolaFarmSceneWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.activeEffect != null &&
        widget.effectRevision != oldWidget.effectRevision &&
        widget.effectRevision > 0) {
      _triggerEffect(widget.activeEffect!);
    }
  }

  void _triggerEffect(FarmVisualEffectType effect) {
    _playingEffect = effect;
    _effectController
      ..reset()
      ..forward();
  }

  @override
  void dispose() {
    _effectController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activePlant = widget.plant;
    final spec = activePlant != null
        ? SolaFarmCatalog.seedById(activePlant.seedId)
        : null;

    return Container(
      key: const Key('solafarm_virtual_scene'),
      height: 235,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: const Color(0xFF24543A).withValues(alpha: 0.16),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF24543A).withValues(alpha: 0.10),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: AnimatedBuilder(
        animation: _effectController,
        builder: (context, _) {
          final effect = _playingEffect;
          final t = _effectController.value;
          final isWateringNow = effect == FarmVisualEffectType.water;
          final isWeedingNow = effect == FarmVisualEffectType.weed;

          return Stack(
            children: [
              // Latar kebun virtual (langit, matahari, perbukitan, pagar, bedengan tanah)
              Positioned.fill(
                child: CustomPaint(
                  painter: _FarmBackdropPainter(
                    hasWeeds: activePlant?.hasWeeds == true && !isWeedingNow,
                    isWatered:
                        (activePlant?.waterCount ?? 0) > 0 ||
                        (isWateringNow && t > 0.25),
                    moistureProgress: isWateringNow
                        ? ((t - 0.15) / 0.65).clamp(0.0, 1.0)
                        : ((activePlant?.waterCount ?? 0) > 0 ? 1.0 : 0.0),
                  ),
                ),
              ),

              // Ilustrasi tanaman sesuai 4 tahap pertumbuhan dengan transisi halus
              Align(
                alignment: const Alignment(0, 0.42),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 450),
                  transitionBuilder: (child, anim) {
                    return ScaleTransition(
                      scale: CurvedAnimation(
                        parent: anim,
                        curve: Curves.easeOutBack,
                      ),
                      child: FadeTransition(opacity: anim, child: child),
                    );
                  },
                  child: activePlant == null || activePlant.isHarvested
                      ? const _EmptyPlotPrompt(key: ValueKey('empty_plot'))
                      : Transform.scale(
                          scale: _plantReactionScale(effect, t),
                          child: SizedBox(
                            key: ValueKey(
                              '${activePlant.seedId.name}_${activePlant.stage.name}',
                            ),
                            width: 155,
                            height: 155,
                            child: CustomPaint(
                              painter: _VirtualPlantStagePainter(
                                seedId: activePlant.seedId,
                                stage: activePlant.stage,
                                accentColor: spec!.accentColor,
                              ),
                            ),
                          ),
                        ),
                ),
              ),

              // Overlay animasi interaktif untuk semua 6 aktivitas SOLA FARM
              if (effect != null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      key: Key('solafarm_effect_canvas_${effect.name}'),
                      painter: _FarmActivityOverlayPainter(
                        effect: effect,
                        progress: t,
                        accentColor: spec?.accentColor ?? const Color(0xFF24543A),
                      ),
                    ),
                  ),
                ),

              // Badge tahap & nama tanaman di pojok kiri atas
              if (activePlant != null && !activePlant.isHarvested)
                Positioned(
                  top: 12,
                  left: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.eco_rounded,
                          size: 14,
                          color: spec!.accentColor,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          '${spec.name} • ${activePlant.stage.label}',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: spec.accentColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // Notifikasi siap panen
              if (activePlant != null &&
                  activePlant.stage == FarmGrowthStage.harvest &&
                  !activePlant.isHarvested)
                Positioned(
                  top: 12,
                  right: 12,
                  child: Container(
                    key: const Key('solafarm_ready_harvest_badge'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFD97706),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.auto_awesome_rounded,
                          size: 13,
                          color: Colors.white,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Siap Panen!',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // Pill indikator efek aktivitas (muncul saat animasi berjalan lalu memudar bersih)
              if (effect != null)
                Positioned(
                  bottom: 12,
                  right: 12,
                  child: Opacity(
                    opacity: _pillOpacity(t),
                    child: Transform.translate(
                      offset: Offset(0, -10 * Curves.easeOut.transform(t)),
                      child: _EffectPill(effect: effect),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  double _plantReactionScale(FarmVisualEffectType? effect, double t) {
    if (effect == null) return 1.0;
    if (effect == FarmVisualEffectType.water ||
        effect == FarmVisualEffectType.fertilize ||
        effect == FarmVisualEffectType.plant) {
      return 1.0 + (math.sin(t * math.pi) * 0.08);
    }
    if (effect == FarmVisualEffectType.inspect) {
      return 1.0 + (math.sin(t * math.pi * 2) * 0.03);
    }
    return 1.0;
  }

  double _pillOpacity(double t) {
    if (t < 0.15) return (t / 0.15).clamp(0.0, 1.0);
    if (t > 0.78) return ((1.0 - t) / 0.22).clamp(0.0, 1.0);
    return 1.0;
  }
}

class _EmptyPlotPrompt extends StatelessWidget {
  const _EmptyPlotPrompt({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(18),
      ),
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.spa_outlined, size: 28, color: Color(0xFF24543A)),
          SizedBox(height: 4),
          Text(
            'Lahan Siap Ditanami',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: Color(0xFF24543A),
            ),
          ),
          Text(
            'Pilih benih di bawah untuk memulai!',
            style: TextStyle(fontSize: 11, color: Colors.black54),
          ),
        ],
      ),
    );
  }
}

class _EffectPill extends StatelessWidget {
  final FarmVisualEffectType effect;

  const _EffectPill({required this.effect});

  @override
  Widget build(BuildContext context) {
    final (label, icon, color) = switch (effect) {
      FarmVisualEffectType.plant => (
        'Benih Ditanam!',
        Icons.eco_rounded,
        const Color(0xFF24543A),
      ),
      FarmVisualEffectType.water => (
        'Disiram Segar!',
        Icons.water_drop_rounded,
        const Color(0xFF0284C7),
      ),
      FarmVisualEffectType.fertilize => (
        'Nutrisi Diberikan!',
        Icons.science_rounded,
        const Color(0xFFD97706),
      ),
      FarmVisualEffectType.weed => (
        'Gulma Bersih!',
        Icons.content_cut_rounded,
        const Color(0xFF2E7D32),
      ),
      FarmVisualEffectType.inspect => (
        'Terpantau Sehat!',
        Icons.search_rounded,
        const Color(0xFF6A1B9A),
      ),
      FarmVisualEffectType.harvest => (
        'Panen Berhasil!',
        Icons.agriculture_rounded,
        const Color(0xFFD97706),
      ),
    };

    return Container(
      key: Key('solafarm_effect_pill_${effect.name}'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.35),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: Colors.white),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _FarmBackdropPainter extends CustomPainter {
  final bool hasWeeds;
  final bool isWatered;
  final double moistureProgress;

  const _FarmBackdropPainter({
    required this.hasWeeds,
    required this.isWatered,
    this.moistureProgress = 0.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Langit pagi cerah
    final skyPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFDDF3E4), Color(0xFFF6F6EE)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Rect.fromLTWH(0, 0, w, h * 0.68));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), skyPaint);

    // 2. Matahari lembut
    canvas.drawCircle(
      Offset(w * 0.85, h * 0.18),
      22,
      Paint()..color = const Color(0xFFFFE082).withValues(alpha: 0.75),
    );

    // 3. Bukit hijau latar
    final hillPath = Path()
      ..moveTo(0, h * 0.62)
      ..quadraticBezierTo(w * 0.28, h * 0.44, w * 0.58, h * 0.58)
      ..quadraticBezierTo(w * 0.82, h * 0.48, w, h * 0.60)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(hillPath, Paint()..color = const Color(0xFF9CCC9C));

    // 4. Padang rumput depan
    canvas.drawRect(
      Rect.fromLTWH(0, h * 0.64, w, h * 0.36),
      Paint()..color = const Color(0xFF79B473),
    );

    // 5. Pagar kayu kebun mungil
    final fencePaint = Paint()..color = const Color(0xFFD7B189);
    for (var x = 18.0; x < w; x += 48.0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, h * 0.53, 8, 28),
          const Radius.circular(3),
        ),
        fencePaint,
      );
    }
    canvas.drawRect(Rect.fromLTWH(0, h * 0.58, w, 5), fencePaint);

    // 6. Bedengan tanah cokelat di tengah (menggelap bertahap saat disiram)
    final wetT = isWatered ? moistureProgress.clamp(0.4, 1.0) : 0.0;
    final soilColor =
        Color.lerp(const Color(0xFF8D6E63), const Color(0xFF5D4037), wetT) ??
        const Color(0xFF8D6E63);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.83),
        width: w * 0.68,
        height: h * 0.26,
      ),
      Paint()..color = soilColor,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.81),
        width: w * 0.58,
        height: h * 0.16,
      ),
      Paint()..color = soilColor.withValues(alpha: 0.72),
    );

    // 7. Gulma mungil di pinggir bedengan jika hasWeeds aktif
    if (hasWeeds) {
      final weedPaint = Paint()
        ..color = const Color(0xFF33691E)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      for (final ox in [w * 0.28, w * 0.72]) {
        canvas.drawLine(Offset(ox, h * 0.83), Offset(ox - 7, h * 0.74), weedPaint);
        canvas.drawLine(Offset(ox, h * 0.83), Offset(ox + 6, h * 0.75), weedPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _FarmBackdropPainter oldDelegate) {
    return oldDelegate.hasWeeds != hasWeeds ||
        oldDelegate.isWatered != isWatered ||
        oldDelegate.moistureProgress != moistureProgress;
  }
}

/// Overlay animasi interaktif untuk semua 6 aktivitas SOLA FARM.
class _FarmActivityOverlayPainter extends CustomPainter {
  final FarmVisualEffectType effect;
  final double progress;
  final Color accentColor;

  const _FarmActivityOverlayPainter({
    required this.effect,
    required this.progress,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.clamp(0.0, 1.0);
    switch (effect) {
      case FarmVisualEffectType.plant:
        _paintPlantEffect(canvas, size, t);
        break;
      case FarmVisualEffectType.water:
        _paintWaterEffect(canvas, size, t);
        break;
      case FarmVisualEffectType.fertilize:
        _paintFertilizeEffect(canvas, size, t);
        break;
      case FarmVisualEffectType.weed:
        _paintWeedEffect(canvas, size, t);
        break;
      case FarmVisualEffectType.inspect:
        _paintInspectEffect(canvas, size, t);
        break;
      case FarmVisualEffectType.harvest:
        _paintHarvestEffect(canvas, size, t);
        break;
    }
  }

  /// 1. Menanam: benih jatuh masuk ke tanah + cipratan tanah + kilau tunas.
  void _paintPlantEffect(Canvas canvas, Size size, double t) {
    final cx = size.width * 0.5;
    final soilY = size.height * 0.80;

    if (t < 0.55) {
      final dropT = Curves.easeInQuad.transform((t / 0.55).clamp(0.0, 1.0));
      final seedY = size.height * 0.25 + (soilY - size.height * 0.25) * dropT;
      final seedRect = Rect.fromCenter(
        center: Offset(cx, seedY),
        width: 12,
        height: 16,
      );
      canvas.drawOval(seedRect, Paint()..color = const Color(0xFF795548));
      canvas.drawOval(
        seedRect.deflate(3),
        Paint()..color = const Color(0xFFD7CCC8).withValues(alpha: 0.7),
      );
    }

    if (t >= 0.45) {
      final puffT = ((t - 0.45) / 0.55).clamp(0.0, 1.0);
      final alpha = (1.0 - puffT).clamp(0.0, 1.0);
      // Gelombang tanah & butiran kecil memercik saat benih masuk
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx, soilY),
          width: 24 + 62 * puffT,
          height: 8 + 16 * puffT,
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = const Color(0xFF5D4037).withValues(alpha: alpha * 0.7),
      );
      for (var i = 0; i < 6; i++) {
        final angle = -math.pi * (0.15 + i * 0.14);
        final dist = 12 + 34 * puffT;
        final px = cx + math.cos(angle) * dist;
        final py = soilY + math.sin(angle) * dist * 0.85;
        canvas.drawCircle(
          Offset(px, py),
          3.2 * (1.0 - puffT * 0.5),
          Paint()..color = const Color(0xFF6D4C41).withValues(alpha: alpha),
        );
      }
      // Kilau hijau penanaman berhasil
      final sparkPaint = Paint()
        ..color = const Color(0xFF2E7D32).withValues(alpha: alpha);
      for (var i = -1; i <= 1; i++) {
        canvas.drawCircle(
          Offset(cx + i * 24 * puffT, soilY - 18 - 28 * puffT),
          3.0,
          sparkPaint,
        );
      }
    }
  }

  /// 2. Menyiram: gembor miring di kanan atas + aliran air + percikan di tanah.
  void _paintWaterEffect(Canvas canvas, Size size, double t) {
    final cx = size.width * 0.5;
    final soilY = size.height * 0.80;
    final canAlpha = t > 0.82 ? ((1.0 - t) / 0.18).clamp(0.0, 1.0) : 1.0;

    // Gembor penyiram miring di kanan atas tanaman
    canvas.save();
    final canCenter = Offset(cx + 58, size.height * 0.24);
    canvas.translate(canCenter.dx, canCenter.dy);
    final tilt = -0.45 * math.sin(math.min(t * 1.4, 1.0) * math.pi);
    canvas.rotate(tilt - 0.15);
    final canPaint = Paint()
      ..color = const Color(0xFF0284C7).withValues(alpha: canAlpha);
    // Badan gembor
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-14, -12, 30, 22),
        const Radius.circular(6),
      ),
      canPaint,
    );
    // Corong penyiram
    final spout = Path()
      ..moveTo(-14, 0)
      ..lineTo(-32, -8)
      ..lineTo(-32, 2)
      ..lineTo(-14, 8)
      ..close();
    canvas.drawPath(spout, canPaint);
    // Gagang gembor
    canvas.drawArc(
      const Rect.fromLTWH(8, -10, 14, 18),
      -math.pi / 2,
      math.pi,
      false,
      Paint()
        ..color = const Color(0xFF0369A1).withValues(alpha: canAlpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    canvas.restore();

    // Aliran tetesan air dari corong ke tanaman & tanah
    final streamStart = Offset(cx + 26, size.height * 0.27);
    final dropPaint = Paint()
      ..color = const Color(0xFF38BDF8).withValues(alpha: canAlpha * 0.92)
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < 12; i++) {
      final phase = (t * 2.2 + i * 0.11) % 1.0;
      final spread = (i % 4 - 1.5) * 11.0;
      final x = streamStart.dx + (cx + spread - streamStart.dx) * phase;
      final y = streamStart.dy + (soilY - streamStart.dy) * phase;
      canvas.drawLine(Offset(x, y - 7), Offset(x - 2, y + 2), dropPaint);
    }

    // Percikan air & riak lembap pada tanah
    if (t > 0.2) {
      final splashT = ((t - 0.2) / 0.8).clamp(0.0, 1.0);
      final splashAlpha = (1.0 - splashT).clamp(0.0, 1.0);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx, soilY),
          width: 30 + 75 * splashT,
          height: 8 + 18 * splashT,
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..color = const Color(0xFF0EA5E9).withValues(alpha: splashAlpha * 0.7),
      );
      for (var i = 0; i < 5; i++) {
        final sx = cx + (i - 2) * 18.0;
        final bounce = math.sin(splashT * math.pi) * 14.0;
        canvas.drawCircle(
          Offset(sx, soilY - bounce - 3),
          2.6,
          Paint()
            ..color = const Color(0xFF7DD3FC).withValues(alpha: splashAlpha),
        );
      }
    }
  }

  /// 3. Memupuk: taburan butiran pupuk ke sekitar tanaman + aura nutrisi emas.
  void _paintFertilizeEffect(Canvas canvas, Size size, double t) {
    final cx = size.width * 0.5;
    final soilY = size.height * 0.80;
    final fadeOut = t > 0.78 ? ((1.0 - t) / 0.22).clamp(0.0, 1.0) : 1.0;

    // Aura nutrisi hangat di sekitar pangkal tanaman
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, soilY - 6),
        width: 78 + 26 * math.sin(t * math.pi),
        height: 22 + 8 * math.sin(t * math.pi),
      ),
      Paint()
        ..color = const Color(0xFFF59E0B).withValues(alpha: 0.24 * fadeOut),
    );

    // Butiran pupuk jatuh dan menyebar di tanah
    for (var i = 0; i < 14; i++) {
      final phase = ((t * 1.6) - (i * 0.03)).clamp(0.0, 1.0);
      final targetX = cx + ((i % 7) - 3) * 14.0;
      final startY = size.height * 0.28 + (i % 3) * 10.0;
      final curY = startY + (soilY - startY) * Curves.easeIn.transform(phase);
      final color = i.isEven
          ? const Color(0xFFD97706)
          : const Color(0xFFFBBF24);
      canvas.drawCircle(
        Offset(targetX, curY),
        3.5,
        Paint()..color = color.withValues(alpha: fadeOut),
      );
    }

    // Bintang nutrisi naik ke atas daun
    for (var i = -1; i <= 1; i++) {
      final riseY = soilY - 22 - 48 * t;
      final sx = cx + i * 26.0;
      canvas.drawCircle(
        Offset(sx, riseY),
        3.2,
        Paint()
          ..color = const Color(0xFFF59E0B).withValues(alpha: fadeOut * 0.9),
      );
    }
  }

  /// 4. Membersihkan gulma: gulma bergetar, mengecil, dan menghilang ke atas.
  void _paintWeedEffect(Canvas canvas, Size size, double t) {
    final w = size.width;
    final h = size.height;
    final alpha = (1.0 - t).clamp(0.0, 1.0);
    final shrink = (1.0 - t * 0.85).clamp(0.1, 1.0);
    final shake = math.sin(t * math.pi * 10) * 4.5 * alpha;
    final lift = t * 24.0;

    final weedPaint = Paint()
      ..color = const Color(0xFF33691E).withValues(alpha: alpha)
      ..strokeWidth = 3.2 * shrink
      ..strokeCap = StrokeCap.round;

    for (final ox in [w * 0.28, w * 0.72]) {
      final base = Offset(ox + shake, h * 0.83 - lift);
      canvas.drawLine(
        base,
        Offset(base.dx - 8 * shrink, base.dy - 18 * shrink),
        weedPaint,
      );
      canvas.drawLine(
        base,
        Offset(base.dx + 7 * shrink, base.dy - 16 * shrink),
        weedPaint,
      );
      // Partikel potongan bersih
      canvas.drawCircle(
        Offset(base.dx, base.dy - 12 - 14 * t),
        3.0,
        Paint()..color = const Color(0xFF4CAF50).withValues(alpha: alpha),
      );
    }
  }

  /// 5. Memeriksa tanaman: kaca pembesar menyapu tanaman + cincin pemindaian sehat.
  void _paintInspectEffect(Canvas canvas, Size size, double t) {
    final cx = size.width * 0.5;
    final cy = size.height * 0.54;
    final fade = t > 0.82 ? ((1.0 - t) / 0.18).clamp(0.0, 1.0) : 1.0;

    // Cincin pemindaian diagnostik halus
    canvas.drawCircle(
      Offset(cx, cy),
      26 + 34 * Curves.easeOut.transform(t),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..color = const Color(0xFF7E22CE).withValues(alpha: (1.0 - t) * 0.65),
    );

    // Kaca pembesar bergerak menyapu area daun
    final sweepX = cx + math.sin(t * math.pi * 2) * 32.0;
    final sweepY = cy - 6 + math.cos(t * math.pi * 2) * 10.0;
    final lensCenter = Offset(sweepX, sweepY);

    canvas.drawCircle(
      lensCenter,
      16,
      Paint()..color = const Color(0xFFE0F2FE).withValues(alpha: 0.45 * fade),
    );
    canvas.drawCircle(
      lensCenter,
      16,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..color = const Color(0xFF6A1B9A).withValues(alpha: fade),
    );
    canvas.drawLine(
      Offset(lensCenter.dx + 11, lensCenter.dy + 11),
      Offset(lensCenter.dx + 22, lensCenter.dy + 22),
      Paint()
        ..strokeWidth = 4.2
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF4A148C).withValues(alpha: fade),
    );
  }

  /// 6. Memanen: buah/hasil panen terangkat + ledakan kilau & koin reward.
  void _paintHarvestEffect(Canvas canvas, Size size, double t) {
    final cx = size.width * 0.5;
    final cy = size.height * 0.58;
    final alpha = (1.0 - Curves.easeIn.transform(t)).clamp(0.0, 1.0);

    // Cincin panen keemasan
    canvas.drawCircle(
      Offset(cx, cy),
      20 + 68 * Curves.easeOut.transform(t),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0
        ..color = const Color(0xFFD97706).withValues(alpha: alpha * 0.8),
    );

    // Hasil panen & koin melambung ke atas
    for (var i = 0; i < 8; i++) {
      final angle = -math.pi * (0.12 + i * 0.11);
      final dist = 20 + 78 * Curves.easeOut.transform(t);
      final px = cx + math.cos(angle) * dist;
      final py = cy + math.sin(angle) * dist - 14 * t;
      final isCoin = i.isEven;
      canvas.drawCircle(
        Offset(px, py),
        isCoin ? 6.0 : 5.2,
        Paint()
          ..color = (isCoin ? const Color(0xFFF59E0B) : accentColor).withValues(
            alpha: alpha,
          ),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FarmActivityOverlayPainter oldDelegate) {
    return oldDelegate.effect != effect ||
        oldDelegate.progress != progress ||
        oldDelegate.accentColor != accentColor;
  }
}

class _VirtualPlantStagePainter extends CustomPainter {
  final FarmSeedId seedId;
  final FarmGrowthStage stage;
  final Color accentColor;

  const _VirtualPlantStagePainter({
    required this.seedId,
    required this.stage,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.5;
    final groundY = h * 0.86;

    // Gundukan tanah tempat tumbuh
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, groundY),
        width: w * 0.44,
        height: h * 0.12,
      ),
      Paint()..color = const Color(0xFF5D4037),
    );

    final stemPaint = Paint()
      ..color = const Color(0xFF2E7D32)
      ..strokeCap = StrokeCap.round;

    void drawLeaf(Offset center, double rx, double ry, double angle, Color c) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(angle);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2),
        Paint()..color = c,
      );
      canvas.restore();
    }

    switch (stage) {
      case FarmGrowthStage.seed:
        // Tahap 1: Benih baru ditanam
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(cx, groundY - 6),
            width: 22,
            height: 15,
          ),
          Paint()..color = const Color(0xFFE6C77A),
        );
        canvas.drawCircle(
          Offset(cx - 4, groundY - 8),
          3,
          Paint()..color = Colors.white.withValues(alpha: 0.45),
        );
        break;

      case FarmGrowthStage.sprout:
        // Tahap 2: Mulai berkecambah (2 daun kotiledon lucu)
        stemPaint.strokeWidth = 6;
        canvas.drawLine(
          Offset(cx, groundY - 2),
          Offset(cx, groundY - 38),
          stemPaint,
        );
        drawLeaf(
          Offset(cx - 16, groundY - 40),
          16,
          9,
          -0.45,
          const Color(0xFF66BB6A),
        );
        drawLeaf(
          Offset(cx + 16, groundY - 40),
          16,
          9,
          0.45,
          const Color(0xFF81C784),
        );
        break;

      case FarmGrowthStage.mature:
        // Tahap 3: Tanaman berkembang dengan batang & daun lebat
        stemPaint.strokeWidth = 8;
        canvas.drawLine(
          Offset(cx, groundY - 2),
          Offset(cx, groundY - 76),
          stemPaint,
        );
        drawLeaf(
          Offset(cx - 24, groundY - 34),
          22,
          12,
          -0.4,
          const Color(0xFF388E3C),
        );
        drawLeaf(
          Offset(cx + 24, groundY - 36),
          22,
          12,
          0.4,
          const Color(0xFF43A047),
        );
        drawLeaf(
          Offset(cx - 22, groundY - 60),
          20,
          11,
          -0.25,
          const Color(0xFF66BB6A),
        );
        drawLeaf(
          Offset(cx + 22, groundY - 62),
          20,
          11,
          0.25,
          const Color(0xFF4CAF50),
        );
        drawLeaf(
          Offset(cx, groundY - 82),
          16,
          11,
          0,
          const Color(0xFF81C784),
        );
        // Kuncup bunga kecil
        canvas.drawCircle(
          Offset(cx + 12, groundY - 72),
          5,
          Paint()..color = const Color(0xFFFFF176),
        );
        break;

      case FarmGrowthStage.harvest:
        // Tahap 4: Siap panen dengan tajuk penuh + buah/daun khas komoditas
        stemPaint.strokeWidth = 9;
        canvas.drawLine(
          Offset(cx, groundY - 2),
          Offset(cx, groundY - 88),
          stemPaint,
        );
        drawLeaf(
          Offset(cx - 30, groundY - 36),
          26,
          14,
          -0.4,
          const Color(0xFF2E7D32),
        );
        drawLeaf(
          Offset(cx + 30, groundY - 38),
          26,
          14,
          0.4,
          const Color(0xFF388E3C),
        );
        drawLeaf(
          Offset(cx - 26, groundY - 66),
          24,
          13,
          -0.25,
          const Color(0xFF4CAF50),
        );
        drawLeaf(
          Offset(cx + 26, groundY - 68),
          24,
          13,
          0.25,
          const Color(0xFF66BB6A),
        );
        drawLeaf(
          Offset(cx, groundY - 94),
          20,
          13,
          0,
          const Color(0xFF81C784),
        );

        // Buah/hasil panen sesuai komoditas virtual
        final fruitPaint = Paint()..color = accentColor;
        if (seedId == FarmSeedId.selada || seedId == FarmSeedId.bayam) {
          // Roset daun panen rimbun
          drawLeaf(
            Offset(cx - 18, groundY - 52),
            24,
            18,
            -0.2,
            const Color(0xFF81C784),
          );
          drawLeaf(
            Offset(cx + 18, groundY - 52),
            24,
            18,
            0.2,
            const Color(0xFFA5D6A7),
          );
          drawLeaf(
            Offset(cx, groundY - 62),
            22,
            18,
            0,
            const Color(0xFF66BB6A),
          );
        } else if (seedId == FarmSeedId.cabai || seedId == FarmSeedId.terong) {
          // Buah memanjang (cabai merah / terong ungu)
          final rx = seedId == FarmSeedId.terong ? 11.0 : 7.0;
          final ry = seedId == FarmSeedId.terong ? 18.0 : 16.0;
          canvas.drawOval(
            Rect.fromCenter(center: Offset(cx - 20, groundY - 46), width: rx * 2, height: ry * 2),
            fruitPaint,
          );
          canvas.drawOval(
            Rect.fromCenter(center: Offset(cx + 20, groundY - 52), width: rx * 2, height: ry * 2),
            fruitPaint,
          );
          canvas.drawOval(
            Rect.fromCenter(center: Offset(cx, groundY - 72), width: rx * 1.8, height: ry * 1.8),
            fruitPaint,
          );
        } else {
          // Tomat bulat mengilap
          for (final pos in [
            Offset(cx - 20, groundY - 48),
            Offset(cx + 20, groundY - 52),
            Offset(cx - 6, groundY - 74),
          ]) {
            canvas.drawCircle(pos, 11, fruitPaint);
            canvas.drawCircle(
              pos + const Offset(-3, -3),
              3,
              Paint()..color = Colors.white.withValues(alpha: 0.45),
            );
          }
        }
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _VirtualPlantStagePainter oldDelegate) {
    return oldDelegate.seedId != seedId ||
        oldDelegate.stage != stage ||
        oldDelegate.accentColor != accentColor;
  }
}
