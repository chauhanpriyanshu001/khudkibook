import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Bespoke artwork for the home hero.
///
/// The old app leaned on generic Material icons for personality. Instead of
/// borrowing a "book" glyph we draw the thing the product actually is: a
/// fanned stack of exam papers and textbooks. It is painted (not an asset),
/// so it stays crisp at every density and recolours with the theme.
class PaperStackArt extends StatelessWidget {
  final double size;
  final List<Color> colors;
  final double intensity;

  const PaperStackArt({
    super.key,
    this.size = 168,
    this.colors = const <Color>[
      Color(0xFFE08A54),
      Color(0xFFC7643B),
      Color(0xFFA84E2A),
    ],
    this.intensity = 1,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _PaperStackPainter(colors: colors, intensity: intensity),
      ),
    );
  }
}

class _PaperStackPainter extends CustomPainter {
  final List<Color> colors;
  final double intensity;

  _PaperStackPainter({required this.colors, required this.intensity});

  @override
  void paint(Canvas canvas, Size size) {
    final Paint shadow = Paint()
      ..color = const Color(0x33000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);

    final Paint sheet = Paint()..style = PaintingStyle.fill;
    final Paint edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    // Back to front: four fanned sheets, each a touch larger and warmer.
    const List<double> rotations = <double>[-0.30, -0.13, 0.05, 0.22];
    const List<double> lifts = <double>[10, 4, -3, -10];

    final double w = size.width * 0.62;
    final double h = size.height * 0.74;

    for (int i = 0; i < rotations.length; i++) {
      final double t = i / (rotations.length - 1);
      final Rect rect = Rect.fromCenter(
        center: Offset(
          size.width * 0.5 + math.sin(rotations[i]) * size.width * 0.16,
          size.height * 0.5 + lifts[i],
        ),
        width: w,
        height: h,
      );

      final RRect rrect = RRect.fromRectAndRadius(
        rect,
        Radius.circular(size.width * 0.07),
      );

      canvas.save();
      canvas.translate(rect.center.dx, rect.center.dy);
      canvas.rotate(rotations[i]);
      canvas.translate(-rect.center.dx, -rect.center.dy);

      canvas.drawRRect(rrect.shift(const Offset(0, 6)), shadow);
      sheet.shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          Color.lerp(colors.first, Colors.white, 0.30 - (t * 0.16))!,
          Color.lerp(colors.last, Colors.black, 0.06 + (t * 0.10))!,
        ],
      ).createShader(rect);
      canvas.drawRRect(rrect, sheet);

      // Fold line — a single diagonal of "paper" that makes the sheets read as
      // physical objects instead of rectangles.
      final Path fold = Path()
        ..moveTo(rect.left + rect.width * 0.72, rect.top + 6)
        ..lineTo(rect.right - 6, rect.top + rect.height * 0.34)
        ..lineTo(rect.right - 6, rect.top + rect.height * 0.26)
        ..lineTo(rect.left + rect.width * 0.72, rect.top - 2)
        ..close();
      canvas.drawPath(
        fold,
        Paint()..color = Colors.white.withValues(alpha: 0.16 * intensity),
      );

      // Text lines, suggesting a printed page.
      final Paint lines = Paint()
        ..color = Colors.white.withValues(alpha: 0.30 * intensity)
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round;
      for (int l = 0; l < 4; l++) {
        final double y = rect.top + rect.height * (0.52 + l * 0.09);
        final double right = rect.right - rect.width * 0.22;
        canvas.drawLine(
          Offset(rect.left + rect.width * 0.16, y),
          Offset(right, y),
          lines,
        );
      }

      edge.color = Colors.white.withValues(alpha: 0.22 * intensity);
      canvas.drawRRect(rrect, edge);

      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _PaperStackPainter oldDelegate) {
    return oldDelegate.intensity != intensity ||
        oldDelegate.colors != colors;
  }
}

/// Wraps artwork in a single, slow breathing motion.
///
/// The app runs exactly one perpetual animation — this one — so the home
/// screen feels alive without the constant repaint storm that a controller
/// per icon used to cause.
class FloatingArt extends StatefulWidget {
  final Widget child;
  final double intensity;

  const FloatingArt({
    super.key,
    required this.child,
    this.intensity = 1,
  });

  @override
  State<FloatingArt> createState() => _FloatingArtState();
}

class _FloatingArtState extends State<FloatingArt>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _running = false;

  static const Duration _period = Duration(milliseconds: 5200);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _period);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // "Reduce motion" is read here, not in `initState`: an inherited widget
    // may not be depended on before `initState` returns.
    final bool reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) == true;
    if (reduceMotion) {
      if (_running) {
        _controller.stop();
        _running = false;
      }
    } else if (!_running) {
      _controller.repeat(reverse: true, period: _period);
      _running = true;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) == true) {
      return widget.child;
    }
    final double m = widget.intensity.clamp(0, 1);
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (BuildContext context, Widget? child) {
        final double wave = math.sin(_controller.value * 2 * math.pi);
        return Transform.translate(
          offset: Offset(0, -4 * m * wave),
          child: Transform.rotate(
            angle: 0.012 * m * wave,
            child: child,
          ),
        );
      },
    );
  }
}
