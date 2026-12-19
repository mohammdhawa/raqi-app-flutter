import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

/// The isometric line drawing of towers and a crane that sits in the forest
/// hero blocks, the login header and the launch screen.
///
/// Drawn in a 200×163 design box and fitted (contain, centred) into the
/// available size. [fadeEnd] fades the drawing out toward its trailing
/// edge, as the hero blocks do so the text stays legible.
class SunaaBuildingArt extends StatelessWidget {
  const SunaaBuildingArt({this.fadeEnd = true, this.opacity = 1, super.key});

  final bool fadeEnd;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    Widget art = const CustomPaint(
      painter: _BuildingPainter(),
      size: Size.infinite,
    );
    if (fadeEnd) {
      art = ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (rect) => const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Colors.black, Colors.black, Colors.transparent],
          stops: [0, 0.76, 1],
        ).createShader(rect),
        child: art,
      );
    }
    if (opacity < 1) art = Opacity(opacity: opacity, child: art);
    return ExcludeSemantics(child: RepaintBoundary(child: art));
  }
}

class _BuildingPainter extends CustomPainter {
  const _BuildingPainter();

  static const _w = 200.0;
  static const _h = 163.0;

  static Offset _p(double x, double y, double z) =>
      Offset(107 + x * .78 - y * .76, 126 + x * .27 + y * .33 - z);

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width / _w, size.height / _h);
    final dx = (size.width - _w * scale) / 2;
    final dy = (size.height - _h * scale) / 2;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(dx, dy);
    canvas.scale(scale);

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.butt;

    void seg(Offset a, Offset b,
        [Color c = const Color(0xFFA0B49C), double w = .65]) {
      line
        ..color = c
        ..strokeWidth = w;
      canvas.drawLine(a, b, line);
    }

    final fill = Paint()..style = PaintingStyle.fill;
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .7
      ..color = const Color(0xFF9BB29A);

    void poly(List<Offset> pts, Color c) {
      final path = Path()..addPolygon(pts, true);
      canvas.drawPath(path, fill..color = c);
      canvas.drawPath(path, edge);
    }

    // Ground grid.
    for (var k = -160.0; k < 180; k += 15) {
      seg(_p(-150, k, 0), _p(160, k, 0), const Color(0xFF578369), .35);
      seg(_p(k, -110, 0), _p(k, 110, 0), const Color(0xFF578369), .35);
    }

    void block(double x, double y, double z, double a, double b, double h,
        double f) {
      Offset q(double u, double v, double w) => _p(x + u, y + v, z + w);
      poly([q(0, b, 0), q(a, b, 0), q(a, b, h), q(0, b, h)],
          const Color(0xFF2E6048));
      poly([q(a, 0, 0), q(a, b, 0), q(a, b, h), q(a, 0, h)],
          const Color(0xFF24533F));
      poly([q(0, 0, h), q(a, 0, h), q(a, b, h), q(0, b, h)],
          const Color(0xFF53765A));
      for (var k = f; k < h; k += f) {
        seg(q(0, b, k), q(a, b, k));
        seg(q(a, b, k), q(a, 0, k));
      }
      for (var j = 6.0; j < a; j += 7) {
        seg(q(j, b, 0), q(j, b, h), const Color(0xFF82A089), .5);
      }
      for (var j = 5.0; j < b; j += 7) {
        seg(q(a, j, 0), q(a, j, h), const Color(0xFF82A089), .5);
      }
    }

    block(-27, -42, 0, 48, 30, 105, 9);
    block(-23, -39, 105, 39, 24, 6, 9);
    block(22, -34, 0, 42, 35, 68, 8);
    block(-68, -12, 0, 42, 23, 55, 8);
    block(-42, 4, 0, 75, 35, 30, 7);

    // The crane.
    const gold = Color(0xFFCBBB88);
    for (var z = 0; z < 9; z++) {
      seg(Offset(34, 116.0 - z * 9), Offset(40, 107.0 - z * 9), gold);
      seg(Offset(40, 116.0 - z * 9), Offset(34, 107.0 - z * 9), gold);
    }
    seg(const Offset(34, 35), const Offset(34, 116), gold);
    seg(const Offset(40, 35), const Offset(40, 116), gold);
    seg(const Offset(14, 32), const Offset(102, 32), gold);
    seg(const Offset(14, 36), const Offset(102, 36), gold);
    for (var k = 14.0; k < 100; k += 8) {
      seg(Offset(k, 36), Offset(k + 4, 32), gold);
      seg(Offset(k + 4, 32), Offset(k + 8, 36), gold);
    }
    seg(const Offset(18, 32), const Offset(37, 20), gold);
    seg(const Offset(37, 20), const Offset(90, 32), gold);
    seg(const Offset(83, 36), const Offset(83, 52), gold);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// A forest hero block with the building drawing on its trailing (left)
/// half, the way the Today and About heroes show it.
class SunaaArtHero extends StatelessWidget {
  const SunaaArtHero({
    required this.child,
    this.minHeight = 137,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    super.key,
  });

  final Widget child;
  final double minHeight;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(minHeight: minHeight),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.hero,
        borderRadius: BorderRadius.circular(20),
      ),
      child: LayoutBuilder(
        builder: (context, c) => Stack(
          children: [
            Positioned(
              left: -13,
              top: 0,
              bottom: 0,
              width: c.maxWidth * 0.53,
              child: const SunaaBuildingArt(),
            ),
            Padding(padding: padding, child: child),
          ],
        ),
      ),
    );
  }
}
