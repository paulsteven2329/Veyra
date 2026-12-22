import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:material_ui/material_ui.dart' show Tooltip;

import 'brand.dart';

typedef MapContact = ({String id, String name, bool unread});
const _mint = Color(0xff34d399);

/// Only display names, unread flags and routing identifiers enter this view.
class ConnectionMap extends StatelessWidget {
  const ConnectionMap({
    super.key,
    required this.contacts,
    required this.openChat,
    required this.openAll,
  });
  final List<MapContact> contacts;
  final ValueChanged<String> openChat;
  final VoidCallback openAll;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final duration = reduced
        ? Duration.zero
        : const Duration(milliseconds: 550);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: LayoutBuilder(
          builder: (context, b) {
            final visible = contacts.take(b.maxWidth < 200 ? 2 : 4).toList();
            final height = visible.length > 2 ? 112.0 : 84.0;
            final center = Offset(b.maxWidth / 2, height / 2);
            final dx = math.max(0.0, (b.maxWidth / 2 - 30).clamp(0.0, 135.0));
            final points = <Offset>[
              for (int i = 0; i < visible.length; i++)
                center +
                    Offset(
                      i.isEven ? -dx : dx,
                      i + 2 < visible.length
                          ? -28
                          : i >= 2
                          ? 28
                          : 0,
                    ),
            ];
            final signature = visible.map((p) => (p.id, p.unread)).join('|');
            return SizedBox(
              height: height,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ExcludeSemantics(
                      child: RepaintBoundary(
                        child: TweenAnimationBuilder<double>(
                          key: ValueKey(signature),
                          tween: Tween(begin: reduced ? 1.0 : 0.0, end: 1.0),
                          duration: duration,
                          builder: (_, t, _) =>
                              CustomPaint(painter: _Links(points, visible, t)),
                        ),
                      ),
                    ),
                  ),
                  for (final (i, p) in visible.indexed)
                    Positioned(
                      key: ValueKey(p.id),
                      left: points[i].dx - 24,
                      top: points[i].dy - 24,
                      child: _MapButton(
                        label:
                            'Open chat with ${p.name}${p.unread ? ", unread" : ""}',
                        press: () => openChat(p.id),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            AnimatedContainer(
                              duration: duration,
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: p.unread
                                    ? _mint
                                    : const Color(0xff12382b),
                                border: Border.all(
                                  color: p.unread
                                      ? _mint
                                      : const Color(0xffa3b5ad),
                                  width: 1.5,
                                ),
                                boxShadow: ifGlow(p.unread),
                              ),
                              padding: const EdgeInsets.all(6),
                              child: Center(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    initials(p.name),
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: p.unread
                                          ? const Color(0xff10251d)
                                          : const Color(0xfff2f7f5),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            if (p.unread)
                              Positioned(
                                right: 0,
                                top: 0,
                                child: Container(
                                  width: 12,
                                  height: 12,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: const Color(0xffffffff),
                                    border: Border.all(
                                      color: const Color(0xff10251d),
                                      width: 2,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  Positioned(
                    left: center.dx - 24,
                    top: center.dy - 24,
                    child: _MapButton(
                      label: visible.isEmpty
                          ? 'Find connections'
                          : 'Open all connections',
                      press: openAll,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xff10251d),
                          border: Border.all(color: _mint, width: 1.5),
                        ),
                        child: Center(
                          child: visible.isEmpty
                              ? const Icon(
                                  LucideIcons.userPlus,
                                  color: _mint,
                                  size: 21,
                                )
                              : const VeyraWave(
                                  width: 30,
                                  color: _mint,
                                  intro: true,
                                ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  static List<BoxShadow> ifGlow(bool active) => active
      ? const [BoxShadow(color: Color(0x4434d399), blurRadius: 12)]
      : const [];
  static String initials(String name) {
    final words = name.trim().split(RegExp(r'\s+'));
    if (words.first.isEmpty) return '?';
    return (words.first.characters.first +
            (words.length > 1 ? words.last.characters.first : ''))
        .toUpperCase();
  }
}

class _MapButton extends StatelessWidget {
  const _MapButton({
    required this.label,
    required this.press,
    required this.child,
  });
  final String label;
  final VoidCallback press;
  final Widget child;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    onTap: press,
    child: FocusableActionDetector(
      mouseCursor: SystemMouseCursors.click,
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            press();
            return null;
          },
        ),
      },
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: press,
          child: SizedBox.square(dimension: 48, child: Center(child: child)),
        ),
      ),
    ),
  );
}

class _Links extends CustomPainter {
  const _Links(this.points, this.contacts, this.progress);
  final List<Offset> points;
  final List<MapContact> contacts;
  final double progress;
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final r in [32.0, 40.0]) {
      canvas.drawCircle(center, r, pen..color = const Color(0x3334d399));
    }
    if (points.isEmpty) {
      for (int side in [-1, 1]) {
        for (double x = 52; x < size.width / 2 - 4; x += 10) {
          canvas.drawCircle(
            center + Offset(x * side, 0),
            1.5,
            Paint()..color = const Color(0xff84978f),
          );
        }
      }
    }
    for (final (i, p) in points.indexed) {
      final d = p - center;
      final path = Path()
        ..moveTo(center.dx, center.dy)
        ..cubicTo(
          center.dx + d.dx * .5,
          center.dy,
          p.dx - d.dx * .5,
          p.dy,
          p.dx,
          p.dy,
        );
      canvas.drawPath(
        path,
        pen
          ..strokeWidth = 1.6
          ..color = (contacts[i].unread ? _mint : const Color(0xffa3b5ad))
              .withValues(alpha: .72),
      );
      if (progress < 1) {
        final metric = path.computeMetrics().first;
        final dot = metric.getTangentForOffset(metric.length * progress);
        if (dot != null) {
          canvas.drawCircle(dot.position, 3, Paint()..color = _mint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_Links old) =>
      progress != old.progress || points != old.points;
}
