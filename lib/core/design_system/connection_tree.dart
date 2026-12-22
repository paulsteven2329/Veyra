import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart' show Tooltip;

import '../models/connection_match.dart';
import 'brand.dart';

class TreeNode {
  const TreeNode(this.name, this.open, {ConnectionMatch? match})
    : match = match ?? const ConnectionMatch();
  final String name;
  final VoidCallback open;
  final ConnectionMatch match;

  static int ranked(TreeNode a, TreeNode b) {
    final similarity = b.match.score.compareTo(a.match.score);
    if (similarity != 0) return similarity;
    final recent = (b.match.accepted?.millisecondsSinceEpoch ?? 0).compareTo(
      a.match.accepted?.millisecondsSinceEpoch ?? 0,
    );
    return recent != 0
        ? recent
        : a.name.toLowerCase().compareTo(b.name.toLowerCase());
  }
}

const _green = Color(0xff34d399),
    _blue = Color(0xffa7f3d0),
    _white = Color(0xfff2f7f5);

class ConnectionTree extends StatefulWidget {
  const ConnectionTree({super.key, required this.name, required this.nodes});
  final String name;
  final List<TreeNode> nodes;
  @override
  State<ConnectionTree> createState() => _ConnectionTreeState();
}

class _ConnectionTreeState extends State<ConnectionTree> {
  bool listing = false;
  @override
  Widget build(BuildContext context) {
    final similar = widget.nodes.where((n) => n.match.topic != null).toList()
      ..sort(TreeNode.ranked);
    final recent = widget.nodes.where((n) => n.match.topic == null).toList()
      ..sort(TreeNode.ranked);
    final all = [...similar, ...recent];
    final byDate = similar.isEmpty;
    final alphabetical =
        byDate && recent.every((node) => node.match.accepted == null);
    if (byDate) {
      final split = (recent.length + 1) ~/ 2;
      similar.addAll(recent.skip(split));
      recent.removeRange(split, recent.length);
    }
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xff12382b), Color(0xff060908)],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
      child: DefaultTextStyle(
        style: TextStyle(fontFamily: 'Inter', fontSize: 13, color: _white),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Connections · ${all.length}',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
                if (all.isNotEmpty)
                  _Action(
                    label: listing ? 'Show tree' : 'View all',
                    onTap: () => setState(() => listing = !listing),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          listing ? LucideIcons.network : LucideIcons.list,
                          color: _green,
                          size: 16,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          listing ? 'Tree' : 'All',
                          style: TextStyle(
                            color: _green,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            if (all.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Text('Open Chats to add your first connection.'),
              )
            else if (listing)
              SizedBox(
                height: 216,
                child: ListView.builder(
                  primary: false,
                  itemCount: all.length,
                  itemBuilder: (_, i) {
                    final node = all[i];
                    final color = !byDate && i < similar.length
                        ? _green
                        : _blue;
                    return _Action(
                      label: _label(node),
                      onTap: node.open,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            _Avatar(node.name, color),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    node.name,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    _detail(node),
                                    style: TextStyle(color: color),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              LucideIcons.chevronRight,
                              size: 16,
                              color: _white,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              )
            else ...[
              if (!alphabetical)
                Row(
                  textDirection: TextDirection.ltr,
                  children: [
                    Expanded(
                      child: Text(
                        byDate
                            ? 'Earlier · ${similar.length}'
                            : 'Shared · ${similar.length}',
                        style: TextStyle(
                          color: _green,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        'Newest · ${recent.length}',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          color: _blue,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 6),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 550),
                  child: LayoutBuilder(
                    builder: (context, b) {
                      final width = b.maxWidth;
                      final leafWidth = (width * .355).clamp(0.0, 185.0);
                      final counts = [
                        similar.length.clamp(0, 3),
                        recent.length.clamp(0, 3),
                      ];
                      final rows = counts.reduce((a, b) => a > b ? a : b);
                      final height = rows == 3 ? 156.0 : 108.0;
                      return SizedBox(
                        height: height,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: CustomPaint(
                                painter: _Edges(
                                  leafWidth,
                                  counts.first,
                                  counts.last,
                                ),
                              ),
                            ),
                            Center(
                              child: Tooltip(
                                message: widget.name,
                                child: Semantics(
                                  label: '${widget.name} · You',
                                  excludeSemantics: true,
                                  child: Container(
                                    width: 52,
                                    height: 52,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: const Color(0xff151f1c),
                                      border: Border.all(
                                        color: _green,
                                        width: 1.4,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: _green.withValues(alpha: .18),
                                          blurRadius: 14,
                                        ),
                                      ],
                                    ),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        VeyraWave(
                                          width: 29,
                                          color: _green,
                                          intro: true,
                                        ),
                                        Text(
                                          'You',
                                          textScaler: TextScaler.noScaling,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            for (final (side, group) in [
                              similar,
                              recent,
                            ].indexed)
                              for (final (i, n) in group.take(3).indexed)
                                Positioned(
                                  left: side == 0 ? 0 : width - leafWidth,
                                  width: leafWidth,
                                  top: _position(height, counts[side], i) - 24,
                                  child: _Pill(n, side == 0 ? _green : _blue),
                                ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

double _position(double height, int count, int index) =>
    height / 2 + (index - (count - 1) / 2) * 52;

String _detail(TreeNode node) {
  if (node.match.topic != null) return 'Shared · ${node.match.topic}';
  final date = node.match.accepted;
  if (date == null) return 'Connected';
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}

String _label(TreeNode n) => '${n.name}, ${_detail(n)}';

class _Avatar extends StatelessWidget {
  const _Avatar(this.name, this.color);
  final String name;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    width: 24,
    height: 24,
    alignment: Alignment.center,
    decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    child: Text(
      name.trim().characters.firstOrNull?.toUpperCase() ?? '?',
      textScaler: TextScaler.noScaling,
      style: TextStyle(color: Color(0xff10251d), fontWeight: FontWeight.bold),
    ),
  );
}

class _Pill extends StatelessWidget {
  const _Pill(this.node, this.color);
  final TreeNode node;
  final Color color;
  @override
  Widget build(BuildContext context) => _Action(
    label: _label(node),
    onTap: node.open,
    child: LayoutBuilder(
      builder: (context, b) {
        final compact = b.maxWidth < 102;
        return Container(
          height: 38,
          padding: EdgeInsets.symmetric(horizontal: compact ? 5 : 4),
          decoration: BoxDecoration(
            color: const Color(0xff1a2722),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withValues(alpha: .5)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (!compact) ...[
                _Avatar(node.name, color),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  node.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

class _Action extends StatefulWidget {
  const _Action({
    required this.label,
    required this.onTap,
    required this.child,
  });
  final String label;
  final VoidCallback onTap;
  final Widget child;
  @override
  State<_Action> createState() => _ActionState();
}

class _ActionState extends State<_Action> {
  bool focus = false, hover = false;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: widget.label,
    onTap: widget.onTap,
    excludeSemantics: true,
    child: FocusableActionDetector(
      mouseCursor: SystemMouseCursors.click,
      onShowFocusHighlight: (v) => setState(() => focus = v),
      onShowHoverHighlight: (v) => setState(() => hover = v),
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onTap();
            return null;
          },
        ),
      },
      child: Tooltip(
        message: widget.label,
        excludeFromSemantics: true,
        child: GestureDetector(
          onTap: widget.onTap,
          behavior: HitTestBehavior.opaque,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: focus || hover ? const Color(0x26ffffff) : null,
            ),
            child: widget.child,
          ),
        ),
      ),
    ),
  );
}

class _Edges extends CustomPainter {
  const _Edges(this.width, this.left, this.right);
  final double width;
  final int left, right;
  @override
  void paint(Canvas c, Size s) {
    final center = s.center(Offset.zero);
    final p = Paint()
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    for (final (count, sign, color) in [
      (left, -1, _green),
      (right, 1, _blue),
    ]) {
      final end = center.dx + sign * (center.dx - width);
      final bend = center.dx + sign * 32;
      p.color = color.withValues(alpha: .72);
      for (var i = 0; i < count; i++) {
        final y = _position(s.height, count, i);
        c.drawPath(
          Path()
            ..moveTo(center.dx, center.dy)
            ..cubicTo(bend, center.dy, bend, y, end, y),
          p,
        );
        c.drawCircle(Offset(end, y), 3, Paint()..color = color);
      }
    }
    c.drawCircle(center, 32, p..color = const Color(0x3334d399));
  }

  @override
  bool shouldRepaint(_Edges old) =>
      width != old.width || left != old.left || right != old.right;
}
