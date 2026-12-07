import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme.dart';

/// The "Next up" card from the design system: four blurred colour blobs that
/// drift slowly behind a frosted veil. Still when the system asks for less motion.
class MicaCard extends StatefulWidget {
  final Widget child;
  final EdgeInsets padding;
  const MicaCard({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(20, 18, 20, 16)});

  @override
  State<MicaCard> createState() => _MicaCardState();
}

class _MicaCardState extends State<MicaCard> with SingleTickerProviderStateMixin {
  late final AnimationController _ctl = AnimationController(vsync: this, duration: const Duration(seconds: 24));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (still) {
      _ctl.stop();
    } else if (!_ctl.isAnimating) {
      _ctl.repeat();
    }
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    final radius = BorderRadius.circular(16);
    return ClipRRect(
      borderRadius: radius,
      child: Stack(
        children: [
          Positioned.fill(child: ColoredBox(color: c.paper)),
          Positioned.fill(
            child: RepaintBoundary(
              child: ImageFiltered(
                imageFilter: ui.ImageFilter.blur(sigmaX: 30, sigmaY: 30, tileMode: TileMode.decal),
                child: AnimatedBuilder(
                  animation: _ctl,
                  builder: (_, __) => CustomPaint(
                    painter: _BlobPainter(
                      t: _ctl.value,
                      colors: [c.accent, c.mica2, c.mica3, c.mica4],
                      opacity: c.dark ? 0.62 : 0.7,
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Frosted veil: solid on the text side, clear towards the blobs.
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [c.paper.withValues(alpha: c.dark ? 0.80 : 0.78), c.paper.withValues(alpha: 0.12)],
                  stops: const [0.42, 1.0],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(color: c.dark ? Colors.white.withValues(alpha: 0.08) : c.line),
              ),
            ),
          ),
          Padding(padding: widget.padding, child: widget.child),
        ],
      ),
    );
  }
}

class _BlobPainter extends CustomPainter {
  final double t;
  final List<Color> colors;
  final double opacity;
  _BlobPainter({required this.t, required this.colors, required this.opacity});

  // Home position (fraction of width/height), drift radius, speed, phase.
  static const _blobs = [
    (0.95, -0.15, 0.10, 1.0, 0.0),
    (0.70, 1.10, 0.12, 1.0, 1.7),
    (1.05, 0.95, 0.09, 2.0, 3.1),
    (0.55, -0.35, 0.11, 1.0, 4.4),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width * 0.26;
    final a = t * 2 * math.pi;
    for (var i = 0; i < _blobs.length; i++) {
      final (hx, hy, drift, speed, phase) = _blobs[i];
      final dx = (hx + drift * math.cos(a * speed + phase)) * size.width;
      final dy = (hy + drift * 1.6 * math.sin(a * speed + phase * 0.7)) * size.height;
      final paint = Paint()..color = colors[i].withValues(alpha: opacity);
      canvas.drawCircle(Offset(dx, dy), r, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _BlobPainter old) => old.t != t || old.colors != colors;
}
