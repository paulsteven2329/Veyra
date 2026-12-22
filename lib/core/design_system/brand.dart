import 'palette.dart';

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Shared vector artwork for the application and platform icon exports.
class WavePainter extends CustomPainter {
  WavePainter(
    this.phase,
    this.color, {
    this.tile = false,
    this.corner = .24,
    this.inset = .13,
    this.foreground = false,
  }) : super(repaint: phase);
  final Animation<double> phase;
  final Color color;
  final bool tile, foreground;
  final double corner, inset;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    var width = size.width;
    if (tile) {
      if (!foreground) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Offset.zero & size,
            Radius.circular(size.width * corner),
          ),
          Paint()..color = Palette.nav,
        );
      }
      final extent = width * (1 - inset * 2);
      canvas.translate(width * inset, width * inset);
      canvas.scale(extent / 100);
      final mono = foreground && inset < .1;
      canvas.drawPath(
        Path()
          ..moveTo(0, 14)
          ..lineTo(29, 14)
          ..lineTo(63, 84)
          ..lineTo(49, 96)
          ..lineTo(37, 89)
          ..close(),
        Paint()..color = mono ? color : Palette.deep,
      );
      canvas.drawPath(
        Path()
          ..moveTo(100, 5)
          ..lineTo(58, 90)
          ..lineTo(37, 89)
          ..lineTo(68, 21)
          ..close(),
        mono
            ? (Paint()..color = color)
            : (Paint()
                ..shader = const LinearGradient(
                  begin: Alignment.bottomLeft,
                  end: Alignment.topRight,
                  colors: [Palette.emerald, Palette.mint],
                ).createShader(const Rect.fromLTWH(37, 5, 63, 85))),
      );
      canvas.restore();
      return;
    }
    canvas.translate(0, size.height / 2);
    for (var layer = 2; layer >= 0; layer--) {
      final path = Path()..moveTo(0, 0);
      const steps = 256;
      for (var i = 1; i <= steps; i++) {
        final x = i / steps;
        final y =
            math.sin(math.pi * x) *
            math.sin((x * 2 + phase.value) * math.pi * 2 + layer * 1.3);
        path.lineTo(x * width, y * (10 - layer * 1.6) * width / 44);
      }
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(width < 24 ? 1.2 : 1.6, width * .039)
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = color.withValues(alpha: 1 - layer * (tile ? .255 : .29)),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(WavePainter old) =>
      old.phase != phase ||
      old.color != color ||
      old.tile != tile ||
      old.corner != corner ||
      old.inset != inset ||
      old.foreground != foreground;
}

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 40, this.intro = false});
  final double size;
  final bool intro;
  @override
  Widget build(BuildContext context) => VeyraWave(
    width: size,
    tile: true,
    intro: intro,
    color: const Color(0xffffffff),
  );
}

class VeyraWave extends StatefulWidget {
  const VeyraWave({
    super.key,
    this.width = 44,
    this.tile = false,
    this.intro = false,
    this.active = false,
    this.color,
  });
  final double width;
  final bool tile, intro, active;
  final Color? color;
  @override
  State<VeyraWave> createState() => _VeyraWaveState();
}

class _VeyraWaveState extends State<VeyraWave>
    with SingleTickerProviderStateMixin {
  late final phase = AnimationController(vsync: this);
  bool? reduced;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = MediaQuery.disableAnimationsOf(context);
    if (next != reduced) {
      reduced = next;
      sync();
    }
  }

  @override
  void didUpdateWidget(VeyraWave old) {
    super.didUpdateWidget(old);
    if (widget.active != old.active || widget.intro != old.intro) sync();
  }

  void sync() {
    if (reduced == true) {
      phase.reset();
    } else if (widget.active) {
      phase.repeat(period: const Duration(milliseconds: 1650));
    } else if (widget.intro || phase.isAnimating) {
      phase.animateTo(
        1,
        duration: Duration(milliseconds: widget.tile ? 620 : 900),
        curve: Curves.easeInOutCubic,
      );
    }
  }

  @override
  void dispose() {
    phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => RepaintBoundary(
    child: CustomPaint(
      size: Size(
        widget.width,
        widget.tile ? widget.width : widget.width * 24 / 44,
      ),
      painter: WavePainter(
        phase,
        widget.color ?? IconTheme.of(c).color ?? Palette.deep,
        tile: widget.tile,
      ),
    ),
  );
}
