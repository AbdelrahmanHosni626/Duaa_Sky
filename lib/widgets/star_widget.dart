// lib/widgets/star_widget.dart
//
// GPU-safe implementation: everything (glow + star shape) is drawn in a single
// CustomPainter pass. No BoxShadow, no Container decoration, no offscreen
// compositing layers — eliminates the Vulkan OOM crash on Impeller.

import 'dart:math';
import 'package:flutter/material.dart';
import '../models/person.dart';

// Fixed tap-target size so every star is equally tappable.
const double kStarTapSize = 56.0;

class StarWidget extends StatefulWidget {
  final Person person;
  final VoidCallback onTap;

  const StarWidget({
    super.key,
    required this.person,
    required this.onTap,
  });

  @override
  State<StarWidget> createState() => _StarWidgetState();
}

class _StarWidgetState extends State<StarWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _glowRadius;

  @override
  void initState() {
    super.initState();
    // Stable, unique phase per star — no Random() call, so no
    // different seed on each rebuild.
    final seed = widget.person.id.hashCode.abs();
    final durationMs = 1200 + (seed % 1000); // 1200–2200 ms range

    _ctrl = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: durationMs),
    )..repeat(reverse: true);

    // Animate only the glow blur radius — single scalar, no Widget-tree
    // Opacity or Transform wrappers = fewer layers for the GPU.
    _glowRadius = Tween<double>(begin: 3.0, end: 9.0).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDone = widget.person.isSelected;
    final starSize = 14.0 + (widget.person.starScale * 10.0); // 14–24 px

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      child: SizedBox(
        width: kStarTapSize,
        height: kStarTapSize,
        child: AnimatedBuilder(
          animation: _glowRadius,
          builder: (_, __) => CustomPaint(
            painter: _StarWithGlowPainter(
              starSize: starSize,
              isDone: isDone,
              glowRadius: isDone ? 5.0 : _glowRadius.value,
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Single-pass painter: radial MaskFilter.blur glow, then 5-point star.
// MaskFilter.blur is rasterised once per frame on the CPU-side path;
// it does NOT allocate a separate Vulkan MSAA texture per widget.
// ---------------------------------------------------------------------------
class _StarWithGlowPainter extends CustomPainter {
  final double starSize;
  final bool isDone;
  final double glowRadius;

  static const Color _pendingColor = Color(0xFFDDEEFF);
  static const Color _doneColor   = Color(0xFFFFCC00);

  const _StarWithGlowPainter({
    required this.starSize,
    required this.isDone,
    required this.glowRadius,
  });

  Color get _color => isDone ? _doneColor : _pendingColor;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width  / 2;
    final cy = size.height / 2;

    // 1. Soft glow (blurred circle drawn UNDER the star).
    final glowPaint = Paint()
      ..color = _color.withOpacity(isDone ? 0.22 : 0.50)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, glowRadius)
      ..style = PaintingStyle.fill;

    canvas.drawCircle(Offset(cx, cy), starSize * 0.7, glowPaint);

    // 2. Crisp star on top — no filter, no extra layer.
    final starPaint = Paint()
      ..color = _color.withOpacity(isDone ? 0.40 : 1.0)
      ..style = PaintingStyle.fill;

    canvas.drawPath(_starPath(cx, cy, starSize / 2), starPaint);
  }

  Path _starPath(double cx, double cy, double outerR) {
    final innerR = outerR * 0.42;
    const int pts = 5;
    final path = Path();
    for (int i = 0; i < pts * 2; i++) {
      final angle = (pi / pts) * i - pi / 2;
      final r = i.isEven ? outerR : innerR;
      final x = cx + r * cos(angle);
      final y = cy + r * sin(angle);
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    path.close();
    return path;
  }

  @override
  bool shouldRepaint(_StarWithGlowPainter old) =>
      old.glowRadius != glowRadius ||
          old.isDone    != isDone      ||
          old.starSize  != starSize;
}