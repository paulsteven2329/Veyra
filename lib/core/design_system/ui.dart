import 'dart:math' as math;
import 'dart:io' show Platform;

import 'palette.dart';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

export 'brand.dart';

export 'package:cupertino_ui/cupertino_ui.dart';
export 'package:flutter_riverpod/flutter_riverpod.dart';
export 'package:lucide_icons_flutter/lucide_icons.dart';

const ink = CupertinoDynamicColor.withBrightness(
  color: Palette.text,
  darkColor: Palette.snow,
);
const sub = CupertinoDynamicColor.withBrightness(
  color: Palette.secondaryText,
  darkColor: Palette.quiet,
);
const bg = CupertinoDynamicColor.withBrightness(
  color: Palette.background,
  darkColor: Palette.darkBackground,
);
const surface = CupertinoDynamicColor.withBrightness(
  color: Color(0xffffffff),
  darkColor: Palette.charcoal,
);
const line = CupertinoDynamicColor.withBrightness(
  color: Palette.divider,
  darkColor: Palette.rule,
);
const blue = CupertinoDynamicColor.withBrightness(
  color: Palette.deep,
  darkColor: Palette.emerald,
);
Color resolve(BuildContext c, Color color) => color == blue
    ? (isApplePlatform
          ? CupertinoTheme.of(c).primaryColor
          : Theme.of(c).colorScheme.primary)
    : CupertinoDynamicColor.resolve(color, c);
TextStyle type(
  BuildContext c,
  double size, {
  FontWeight weight = FontWeight.w400,
  Color color = ink,
}) => TextStyle(
  fontFamily: 'Inter',
  fontSize: size,
  fontWeight: weight,
  color: resolve(c, color),
  letterSpacing: size >= 28 ? -1.4 : -0.25,
  height: 1.3,
);

bool get isApplePlatform => Platform.isIOS || Platform.isMacOS;

class AppPageScaffold extends StatelessWidget {
  const AppPageScaffold({
    super.key,
    this.navigationBar,
    required this.child,
    this.backgroundColor,
  });
  final AppTopBar? navigationBar;
  final Widget child;
  final Color? backgroundColor;
  @override
  Widget build(BuildContext context) {
    if (isApplePlatform) {
      return CupertinoPageScaffold(
        navigationBar: navigationBar,
        backgroundColor: backgroundColor,
        child: child,
      );
    }
    return Scaffold(
      backgroundColor:
          backgroundColor ?? Theme.of(context).scaffoldBackgroundColor,
      appBar: navigationBar,
      body: SafeArea(child: child),
    );
  }
}

class AppTopBar extends StatelessWidget
    implements ObstructingPreferredSizeWidget {
  const AppTopBar({super.key, this.title, this.trailing});
  final Widget? title;
  final Widget? trailing;
  @override
  bool shouldFullyObstruct(BuildContext context) => true;
  @override
  Size get preferredSize =>
      Size.fromHeight(isApplePlatform ? 44 : kToolbarHeight);
  @override
  Widget build(BuildContext context) => isApplePlatform
      ? CupertinoNavigationBar(
          middle: title,
          trailing: trailing,
          backgroundColor: resolve(context, surface),
        )
      : AppBar(title: title, actions: trailing == null ? null : [trailing!]);
}

class AppIconButton extends StatelessWidget {
  const AppIconButton(
    this.icon,
    this.label,
    this.onPressed, {
    this.color,
    super.key,
  });
  final Color? color;
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext c) => Semantics(
    label: label,
    button: true,
    child: isApplePlatform
        ? CupertinoButton(
            padding: EdgeInsets.zero,
            minimumSize: const Size(48, 48),
            onPressed: onPressed,
            child: Icon(icon, size: 21, color: color),
          )
        : IconButton(
            tooltip: label,
            onPressed: onPressed,
            icon: Icon(icon, size: 21, color: color),
          ),
  );
}

class AppButton extends StatelessWidget {
  const AppButton(this.label, this.action, {super.key});
  final String label;
  final VoidCallback? action;
  @override
  Widget build(BuildContext c) => isApplePlatform
      ? CupertinoButton.filled(
          minimumSize: const Size(48, 50),
          borderRadius: BorderRadius.circular(14),
          onPressed: action,
          child: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        )
      : FilledButton(
          onPressed: action,
          style: FilledButton.styleFrom(
            minimumSize: const Size(48, 52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        );
}

class AppAvatar extends StatelessWidget {
  const AppAvatar(
    this.name,
    this.index, {
    this.size = 48,
    this.group = false,
    super.key,
  });
  final String name;
  final int index;
  final double size;
  final bool group;
  static const fills = [
    0xffd1fae5,
    0xffdcefe6,
    0xfff5e1cb,
    0xffd8eae3,
    0xffe4f2d9,
    0xfffde0d9,
    0xffdfe9e4,
  ];
  static const inks = [
    0xff065f46,
    0xff26614a,
    0xff84582f,
    0xff416957,
    0xff466031,
    0xff905949,
    0xff52665c,
  ];
  @override
  Widget build(BuildContext c) {
    final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Color(fills[index % fills.length]),
      ),
      child: group
          ? Icon(
              LucideIcons.users,
              size: size * .43,
              color: Color(inks[index % inks.length]),
            )
          : Text(
              words.take(2).map((w) => w.characters.first).join().toUpperCase(),
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: size * .34,
                fontWeight: FontWeight.w600,
                color: Color(inks[index % inks.length]),
              ),
            ),
    );
  }
}

class AppNavigationBar extends StatelessWidget {
  const AppNavigationBar(this.title, {this.action, super.key});
  final String title;
  final Widget? action;
  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 18, 12, 12),
    child: Row(
      children: [
        Expanded(
          child: Text(title, style: type(c, 34, weight: FontWeight.w700)),
        ),
        ?action,
      ],
    ),
  );
}

class AppSection extends StatelessWidget {
  const AppSection(this.label, {super.key});
  final String label;
  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 20, 16, 8),
    child: Text(
      label.toUpperCase(),
      style: type(
        c,
        12,
        color: sub,
        weight: FontWeight.w600,
      ).copyWith(letterSpacing: 1.25),
    ),
  );
}

class AppSearchBar extends StatelessWidget {
  const AppSearchBar(this.hint, this.onChanged, {super.key});
  final String hint;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    child: isApplePlatform
        ? CupertinoSearchTextField(
            placeholder: hint,
            onChanged: onChanged,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          )
        : SearchBar(
            hintText: hint,
            onChanged: onChanged,
            leading: const Icon(LucideIcons.search),
            padding: const WidgetStatePropertyAll(
              EdgeInsets.symmetric(horizontal: 16),
            ),
            elevation: const WidgetStatePropertyAll(0),
            constraints: const BoxConstraints(minHeight: 52),
          ),
  );
}

class AppListTile extends StatelessWidget {
  const AppListTile(
    this.title, {
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    super.key,
  });
  final String title;
  final String? subtitle;
  final Widget? leading, trailing;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext c) => isApplePlatform
      ? CupertinoListTile(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          leadingSize: 44,
          leading: leading,
          title: Text(title, style: type(c, 16, weight: FontWeight.w600)),
          subtitle: subtitle == null
              ? null
              : Text(
                  subtitle!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: type(c, 14, color: sub),
                ),
          trailing:
              trailing ??
              (onTap != null
                  ? const Icon(LucideIcons.chevronRight, size: 16)
                  : null),
          onTap: onTap,
        )
      : ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 4,
          ),
          leading: leading,
          title: Text(title, style: type(c, 16, weight: FontWeight.w600)),
          subtitle: subtitle == null
              ? null
              : Text(
                  subtitle!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: type(c, 14, color: sub),
                ),
          trailing:
              trailing ??
              (onTap != null
                  ? const Icon(LucideIcons.chevronRight, size: 18)
                  : null),
          onTap: onTap,
          minTileHeight: 64,
        );
}

class AppEmptyState extends StatelessWidget {
  const AppEmptyState(this.icon, this.title, this.detail, {super.key});
  final IconData icon;
  final String title, detail;
  @override
  Widget build(BuildContext c) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 38, color: resolve(c, blue)),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: type(c, 20, weight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            detail,
            textAlign: TextAlign.center,
            style: type(c, 14, color: sub),
          ),
        ],
      ),
    ),
  );
}

class AppLoadingIndicator extends StatelessWidget {
  const AppLoadingIndicator({super.key});
  @override
  Widget build(BuildContext c) => Center(
    child: isApplePlatform
        ? const CupertinoActivityIndicator()
        : const CircularProgressIndicator(),
  );
}

class AsyncPanel<T> extends StatelessWidget {
  const AsyncPanel(this.value, this.data, {super.key});
  final AsyncValue<T> value;
  final Widget Function(T) data;
  @override
  Widget build(BuildContext c) => value.when(
    data: data,
    error: (e, _) => AppEmptyState(
      LucideIcons.circleAlert,
      'Couldn’t load this view',
      e.toString(),
    ),
    loading: () => const AppLoadingIndicator(),
  );
}

Future<String?> actions(BuildContext c, String title, List<String> options) =>
    !isApplePlatform
    ? showModalBottomSheet<String>(
        context: c,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              AppSection(title),
              for (final option in options)
                ListTile(
                  title: Text(option),
                  onTap: () => Navigator.pop(ctx, option),
                ),
            ],
          ),
        ),
      )
    : showCupertinoModalPopup<String>(
        context: c,
        builder: (ctx) => CupertinoActionSheet(
          title: Text(title),
          actions: [
            for (final a in options)
              CupertinoActionSheetAction(
                isDestructiveAction: a.startsWith('Delete'),
                onPressed: () => Navigator.pop(ctx, a),
                child: Text(a),
              ),
          ],
          cancelButton: CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
        ),
      );
Future<bool> confirm(BuildContext c, String title, String message) async =>
    !isApplePlatform
    ? (await showDialog<bool>(
            context: c,
            builder: (ctx) => AlertDialog(
              title: Text(title),
              content: SingleChildScrollView(child: Text(message)),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Continue'),
                ),
              ],
            ),
          ) ??
          false)
    : await showCupertinoDialog<bool>(
            context: c,
            builder: (ctx) => CupertinoAlertDialog(
              title: Text(title),
              content: Text(message),
              actions: [
                CupertinoDialogAction(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancel'),
                ),
                CupertinoDialogAction(
                  isDestructiveAction: true,
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Continue'),
                ),
              ],
            ),
          ) ??
          false;
Future<String?> prompt(BuildContext c, String title, [String initial = '']) {
  var value = initial;
  if (!isApplePlatform) {
    return showDialog<String>(
      context: c,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextFormField(
          initialValue: initial,
          autofocus: true,
          maxLines: 4,
          minLines: 1,
          onChanged: (v) => value = v,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (value.trim().isNotEmpty) Navigator.pop(ctx, value.trim());
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
  return showCupertinoDialog<String>(
    context: c,
    builder: (ctx) => CupertinoAlertDialog(
      title: Text(title),
      content: Padding(
        padding: const EdgeInsets.only(top: 12),
        child: CupertinoTextField(
          placeholder: initial.isEmpty ? title : initial,
          autofocus: true,
          onChanged: (v) => value = v,
          onSubmitted: (v) {
            if (v.trim().isNotEmpty) Navigator.pop(ctx, v.trim());
          },
        ),
      ),
      actions: [
        CupertinoDialogAction(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
        CupertinoDialogAction(
          onPressed: () {
            if (value.trim().isNotEmpty) Navigator.pop(ctx, value.trim());
          },
          child: const Text('Save'),
        ),
      ],
    ),
  );
}

Future<void> alert(BuildContext c, String title, String body) =>
    !isApplePlatform
    ? showDialog<void>(
        context: c,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(child: Text(body)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      )
    : showCupertinoDialog(
        context: c,
        builder: (ctx) => CupertinoAlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
String timeLabel(DateTime utc) {
  final d = utc.toLocal(), today = DateTime.now();
  if (DateUtilsLocal.same(d, today)) {
    return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }
  return '${d.day} ${const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][d.month - 1]}';
}

class DateUtilsLocal {
  static bool same(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

String bytes(int size) => size < 1024
    ? '$size B'
    : size < 1024 * 1024
    ? '${(size / 1024).toStringAsFixed(1)} KB'
    : '${(size / math.pow(1024, 2)).toStringAsFixed(1)} MB';

const accents = {
  'Emerald': Palette.inkSeed,
  'Sage': Color(0xff226953),
  'Forest': Palette.outgoing,
};

class SoftButton extends StatelessWidget {
  const SoftButton(this.child, this.tap, {this.active = false, super.key});
  final Widget child;
  final VoidCallback? tap;
  final bool active;
  @override
  Widget build(BuildContext c) {
    final fill = active
        ? resolve(c, blue).withValues(alpha: .13)
        : resolve(c, surface);
    final radius = BorderRadius.circular(18);
    return Semantics(
      selected: active,
      button: true,
      child: isApplePlatform
          ? CupertinoButton(
              color: fill,
              borderRadius: radius,
              padding: EdgeInsets.zero,
              onPressed: tap,
              child: child,
            )
          : Material(
              color: fill,
              borderRadius: radius,
              clipBehavior: Clip.antiAlias,
              child: InkWell(onTap: tap, child: child),
            ),
    );
  }
}

class Choices extends StatelessWidget {
  const Choices(this.options, this.selected, this.choose, {super.key});
  final List<String> options;
  final int selected;
  final ValueChanged<int> choose;
  @override
  Widget build(BuildContext c) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: Row(
      children: [
        for (final (i, label) in options.indexed)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: SoftButton(
              Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 12,
                  horizontal: 16,
                ),
                child: Text(
                  label,
                  style: type(
                    c,
                    14,
                    color: selected == i ? blue : sub,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
              () => choose(i),
              active: selected == i,
            ),
          ),
      ],
    ),
  );
}

class Arrival extends StatelessWidget {
  const Arrival(this.child, {super.key});
  final Widget child;
  @override
  Widget build(BuildContext c) => MediaQuery.disableAnimationsOf(c)
      ? child
      : TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
          builder: (c, t, w) => Opacity(
            opacity: t,
            child: Transform.translate(
              offset: Offset(0, 12 * (1 - t)),
              child: w,
            ),
          ),
          child: child,
        );
}

class ComposerField extends StatelessWidget {
  const ComposerField(
    this.controller,
    this.hint, {
    this.changed,
    this.maxLines = 4,
    this.submit,
    super.key,
  });
  final TextEditingController controller;
  final String hint;
  final int maxLines;
  final ValueChanged<String>? changed, submit;
  @override
  Widget build(BuildContext c) => isApplePlatform
      ? CupertinoTextField(
          controller: controller,
          placeholder: hint,
          padding: const EdgeInsets.all(13),
          minLines: 1,
          maxLines: maxLines,
          onChanged: changed,
          onSubmitted: submit,
          decoration: BoxDecoration(
            color: resolve(c, surface),
            borderRadius: BorderRadius.circular(20),
          ),
        )
      : TextField(
          controller: controller,
          onChanged: changed,
          onSubmitted: submit,
          minLines: 1,
          maxLines: maxLines,
          decoration: InputDecoration(
            hintText: hint,
            filled: true,
            fillColor: resolve(c, surface),
            border: OutlineInputBorder(
              borderSide: BorderSide.none,
              borderRadius: BorderRadius.circular(20),
            ),
          ),
        );
}

PageRoute<T> appRoute<T>(WidgetBuilder builder) => isApplePlatform
    ? CupertinoPageRoute<T>(builder: builder)
    : MaterialPageRoute<T>(builder: builder);

class AppToggle extends StatelessWidget {
  const AppToggle({super.key, required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool>? onChanged;
  @override
  Widget build(BuildContext c) => isApplePlatform
      ? CupertinoSwitch(
          value: value,
          onChanged: onChanged,
          activeTrackColor: resolve(c, blue),
        )
      : Switch(value: value, onChanged: onChanged);
}

class AppAction extends StatelessWidget {
  const AppAction({
    super.key,
    required this.onPressed,
    required this.child,
    this.padding,
    this.color,
  });
  final VoidCallback? onPressed;
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Color? color;
  @override
  Widget build(BuildContext c) => isApplePlatform
      ? CupertinoButton(
          padding: padding,
          color: color,
          onPressed: onPressed,
          child: child,
        )
      : Material(
          color: color ?? const Color(0x00000000),
          child: InkWell(
            onTap: onPressed,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              child: Padding(
                padding:
                    padding ??
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: DefaultTextStyle(
                    style: type(c, 15, color: blue, weight: FontWeight.w600),
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        );
}
