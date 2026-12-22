import 'palette.dart';

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'brand.dart';

/// A single, finite entrance. Keep decorative paint off the semantics tree.
class SignalArt extends StatelessWidget {
  const SignalArt({super.key, this.variant = 0, this.mark = true});
  final int variant;
  final bool mark;
  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: TweenAnimationBuilder<double>(
        duration: Duration(
          milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 1250,
        ),
        curve: Curves.easeOutCubic,
        tween: Tween(begin: 0, end: 1),
        builder: (_, t, _) => CustomPaint(
          painter: _Signal(t, variant, mark),
          child: const SizedBox.expand(),
        ),
      ),
    ),
  );
}

class _Signal extends CustomPainter {
  const _Signal(this.t, this.variant, this.mark);
  final double t;
  final int variant;
  final bool mark;
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height, center = s.center(Offset.zero);
    final bounds = Offset.zero & s;
    final accent = const [
      Color(0xff047857),
      Color(0xff065f46),
      Color(0xff047857),
    ][variant];
    c.drawRect(
      bounds,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(.12, .3),
          radius: .85,
          colors: [accent, const Color(0xff12382b), const Color(0xff060908)],
          stops: const [0, .64, 1],
        ).createShader(bounds),
    );
    final dots = Paint()..color = const Color(0x26a7f3d0);
    for (double x = 12; x < w; x += 18) {
      for (double y = 12; y < h; y += 18) {
        c.drawCircle(Offset(x, y), .8, dots);
      }
    }
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = const LinearGradient(
        colors: [Color(0xff34d399), Color(0xffa7f3d0), Color(0xffd1fae5)],
      ).createShader(bounds);
    for (int i = 0; i <= 18; i++) {
      final f = i / 18;
      final y = (.28 + .44 * f) * h;
      final path = Path()
        ..moveTo(0, y)
        ..cubicTo(
          .22 * w,
          h * (1.2 - f * .85),
          .32 * w,
          h * (.05 + .38 * f),
          center.dx,
          center.dy,
        )
        ..cubicTo(
          .68 * w,
          h * (.95 - .38 * f),
          .78 * w,
          h * (-.2 + .85 * f),
          w,
          h - y,
        );
      pen.color = Color.fromRGBO(
        255,
        255,
        255,
        (i % 6 == 0 ? 0.82 : .30) * (.55 + .45 * t),
      );
      c.drawPath(path, pen);
      if (i % 6 == 0) {
        final m = path.computeMetrics().first;
        final u = (i == 0
            ? 0.12
            : i == 6
            ? 0.30
            : i == 12
            ? 0.71
            : .88);
        final p = m
            .getTangentForOffset(m.length * (.5 + (u - .5) * t))!
            .position;
        c.drawCircle(p, 7, Paint()..color = const Color(0x3534d399));
        c.drawCircle(p, 2.8, Paint()..color = const Color(0xfff2f7f5));
      }
    }
    if (!mark) return;
    final r = math.min(h * .205, w * .126) * (.8 + .2 * t);
    for (final k in [1.22, 1.56, 1.95]) {
      c.drawCircle(
        center,
        r * k,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = const Color(0x4434d399),
      );
    }
    c.drawCircle(
      center,
      r,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xffffffff), Color(0xffa7f3d0)],
        ).createShader(Rect.fromCircle(center: center, radius: r)),
    );
    c.save();
    c.translate(center.dx - r * .72, center.dy - r * .72);
    WavePainter(
      AlwaysStoppedAnimation(t + variant / 3),
      accent,
    ).paint(c, Size.square(r * 1.44));
    c.restore();
  }

  @override
  bool shouldRepaint(_Signal old) =>
      t != old.t || variant != old.variant || mark != old.mark;
}

BoxDecoration messageSurface(
  Color base,
  Color accent,
  BorderRadius radius,
  bool mine,
) => BoxDecoration(
  borderRadius: radius,
  color: base.computeLuminance() < .4
      ? (mine ? Palette.outgoing : Palette.incoming)
      : (mine ? Palette.softMint : Palette.paper),
  border: Border.all(
    color: accent.withValues(alpha: mine ? 0.16 : .09),
    width: .7,
  ),
);

/// Static edge contours keep the reading column clear when scrolling.
class ChatContours extends CustomPainter {
  const ChatContours(this.tint);
  final Color tint;
  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    canvas.save();
    canvas.clipRect(bounds);
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            tint.withValues(alpha: .065),
            tint.withValues(alpha: .012),
            const Color(0x0c36c9bc),
          ],
        ).createShader(bounds),
    );
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..color = tint.withValues(alpha: .065)
      ..strokeWidth = .8;
    final r = math.min(size.width * .57, 240.0);
    for (final anchor in [
      Offset(0, size.height * .18),
      Offset(size.width, size.height * .85),
    ]) {
      for (var i = 1; i < 13; i++) {
        canvas.drawOval(
          Rect.fromCenter(center: anchor, width: r * i / 7, height: r * i / 12),
          line,
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(ChatContours old) => old.tint != tint;
}
