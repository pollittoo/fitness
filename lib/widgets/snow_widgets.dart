import 'dart:math';
import 'package:flutter/material.dart';

class _Flake {
  final double x, phase, size, opacity, sway, swayPhase;
  final int speed, swayFreq;
  const _Flake({
    required this.x,
    required this.phase,
    required this.size,
    required this.opacity,
    required this.sway,
    required this.swayPhase,
    required this.speed,
    required this.swayFreq,
  });
}

/// Copos de nieve cayendo (animación en bucle, sin saltos).
class SnowfallOverlay extends StatefulWidget {
  final int count;
  const SnowfallOverlay({super.key, this.count = 70});

  @override
  State<SnowfallOverlay> createState() => _SnowfallOverlayState();
}

class _SnowfallOverlayState extends State<SnowfallOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final List<_Flake> _flakes;

  @override
  void initState() {
    super.initState();
    final rnd = Random();
    _flakes = List.generate(
      widget.count,
          (_) => _Flake(
        x: rnd.nextDouble(),
        phase: rnd.nextDouble(),
        size: 1.5 + rnd.nextDouble() * 3.0,
        opacity: 0.5 + rnd.nextDouble() * 0.45,
        sway: 6 + rnd.nextDouble() * 16,
        swayPhase: rnd.nextDouble() * 2 * pi,
        speed: 1 + rnd.nextInt(3),
        swayFreq: 1 + rnd.nextInt(3),
      ),
    );
    _controller =
    AnimationController(vsync: this, duration: const Duration(seconds: 14))
      ..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _SnowPainter(_flakes, _controller),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _SnowPainter extends CustomPainter {
  final List<_Flake> flakes;
  final Animation<double> anim;
  _SnowPainter(this.flakes, this.anim) : super(repaint: anim);

  @override
  void paint(Canvas canvas, Size size) {
    final t = anim.value;
    final paint = Paint();
    for (final f in flakes) {
      final p = (t * f.speed + f.phase) % 1.0;
      final y = p * (size.height + 20) - 10;
      final x = f.x * size.width +
          sin(2 * pi * t * f.swayFreq + f.swayPhase) * f.sway;
      paint.color = Color.fromRGBO(255, 255, 255, f.opacity);
      canvas.drawCircle(Offset(x, y), f.size, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SnowPainter oldDelegate) => false;
}

/// Montones de nieve en la parte inferior de la pantalla.
class SnowDrift extends StatelessWidget {
  final double height;
  const SnowDrift({super.key, this.height = 90});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(painter: _DriftPainter()),
      ),
    );
  }
}

class _DriftPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;

    final back = Path()
      ..moveTo(0, h)
      ..lineTo(0, h * 0.45)
      ..cubicTo(w * 0.15, h * 0.1, w * 0.3, h * 0.7, w * 0.5, h * 0.4)
      ..cubicTo(w * 0.7, h * 0.1, w * 0.85, h * 0.6, w, h * 0.3)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(back, Paint()..color = const Color(0xFFBFD8F2));

    final front = Path()
      ..moveTo(0, h)
      ..lineTo(0, h * 0.7)
      ..cubicTo(w * 0.2, h * 0.4, w * 0.35, h * 0.95, w * 0.55, h * 0.65)
      ..cubicTo(w * 0.75, h * 0.35, w * 0.9, h * 0.8, w, h * 0.6)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(front, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Pone una capa de nieve sobre el borde superior de cualquier widget.
class SnowCapped extends StatelessWidget {
  final Widget child;
  final double inset;
  const SnowCapped({super.key, required this.child, this.inset = 14});

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.passthrough,
      children: [
        child,
        Positioned(
          top: -9,
          left: inset,
          right: inset,
          height: 24,
          child: IgnorePointer(child: CustomPaint(painter: _CapPainter())),
        ),
      ],
    );
  }
}

class _CapPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    const xs = [0.06, 0.2, 0.34, 0.5, 0.66, 0.8, 0.94];
    const rs = [0.20, 0.34, 0.24, 0.40, 0.26, 0.36, 0.20];
    const dx = [0.14, 0.42, 0.72, 0.9];
    const dl = [0.30, 0.45, 0.28, 0.38];

    void draw(Paint p, double dy) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(0, h * 0.45 + dy, w, h * 0.28), Radius.circular(h * 0.14)),
        p,
      );
      for (var i = 0; i < xs.length; i++) {
        canvas.drawCircle(Offset(w * xs[i], h * 0.5 + dy), h * rs[i], p);
      }
      for (var i = 0; i < dx.length; i++) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(w * dx[i] - 4, h * 0.6 + dy, 8, h * dl[i] + h * 0.2),
              const Radius.circular(4)),
          p,
        );
      }
    }

    draw(Paint()..color = const Color(0xFFBFD8F2), 2); // sombra
    draw(Paint()..color = Colors.white, 0); // nieve
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}