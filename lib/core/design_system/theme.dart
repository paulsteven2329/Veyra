import 'package:material_ui/material_ui.dart';

import 'palette.dart';

class VeyraSurfaces extends ThemeExtension<VeyraSurfaces> {
  const VeyraSurfaces(this.navigation, this.muted);
  final Color navigation, muted;
  @override
  VeyraSurfaces copyWith({Color? navigation, Color? muted}) =>
      VeyraSurfaces(navigation ?? this.navigation, muted ?? this.muted);
  @override
  VeyraSurfaces lerp(VeyraSurfaces? other, double t) => other == null
      ? this
      : VeyraSurfaces(
          Color.lerp(navigation, other.navigation, t)!,
          Color.lerp(muted, other.muted, t)!,
        );
}

ThemeData veyraTheme(Brightness mode, {Color seed = Palette.deep}) {
  final dark = mode == Brightness.dark;
  final base = dark ? Palette.night : Palette.background;
  final panel = dark ? Palette.charcoal : Palette.paper;
  final soft = dark ? Palette.nightSoft : Palette.mist;
  final accent = dark
      ? (seed == Palette.deep ? Palette.emerald : Palette.bright)
      : seed;
  final fg = dark ? Palette.snow : Palette.text;
  final secondary = dark ? Palette.quiet : Palette.secondaryText;
  final edge = dark ? Palette.rule : Palette.divider;
  final active = dark ? Palette.chosen : Palette.selected;
  final nav = dark ? Palette.nav : Palette.paper;
  final colors = ColorScheme.fromSeed(seedColor: seed, brightness: mode)
      .copyWith(
        primary: accent,
        onPrimary: dark ? Palette.night : Palette.paper,
        secondary: dark ? Palette.bright : Palette.deep,
        onSecondary: dark ? Palette.night : Palette.paper,
        primaryContainer: active,
        secondaryContainer: active,
        onPrimaryContainer: fg,
        onSecondaryContainer: fg,
        surface: panel,
        surfaceContainerLowest: base,
        surfaceContainerLow: panel,
        surfaceContainer: soft,
        surfaceContainerHigh: dark ? Palette.elevated : Palette.paper,
        surfaceContainerHighest: soft,
        onSurface: fg,
        onSurfaceVariant: secondary,
        outlineVariant: edge,
        outline: dark ? Palette.dim : Palette.muted,
        error: dark ? Palette.error : const Color(0xffb42332),
      );
  RoundedRectangleBorder shape(double r) =>
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(r));
  OutlineInputBorder border(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(Metrics.input),
    borderSide: BorderSide(color: color),
  );
  final icons = WidgetStateProperty.resolveWith<IconThemeData>(
    (states) => IconThemeData(
      size: 22,
      color: states.contains(WidgetState.selected) ? accent : secondary,
    ),
  );
  final typography = ThemeData(
    brightness: mode,
    fontFamily: 'Inter',
    colorScheme: colors,
  ).textTheme;
  return ThemeData(
    fontFamily: 'Inter',
    brightness: mode,
    colorScheme: colors,
    scaffoldBackgroundColor: base,
    extensions: [VeyraSurfaces(nav, dark ? Palette.dim : Palette.muted)],
    textTheme: typography.copyWith(
      displaySmall: typography.displaySmall!.copyWith(
        fontSize: 32,
        fontWeight: FontWeight.w700,
      ),
      headlineSmall: typography.headlineSmall!.copyWith(
        fontSize: 26,
        fontWeight: FontWeight.w600,
      ),
      titleLarge: typography.titleLarge!.copyWith(
        fontSize: 20,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: typography.bodyLarge!.copyWith(fontSize: 16, height: 1.45),
      bodyMedium: typography.bodyMedium!.copyWith(fontSize: 14, height: 1.45),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: base,
      centerTitle: false,
      scrolledUnderElevation: 0,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: panel,
      shape: shape(Metrics.card),
      margin: EdgeInsets.zero,
    ),
    dialogTheme: DialogThemeData(
      shape: shape(Metrics.dialog),
      backgroundColor: panel,
    ),
    dividerColor: edge,
    hoverColor: Palette.hover.withValues(alpha: .09),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: soft,
      border: border(edge),
      enabledBorder: border(edge),
      focusedBorder: border(accent),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: shape(Metrics.button),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: nav,
      indicatorColor: active,
      selectedIconTheme: IconThemeData(color: accent),
      unselectedIconTheme: IconThemeData(color: secondary),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 68,
      elevation: 0,
      backgroundColor: nav,
      indicatorColor: active,
      iconTheme: icons,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: states.contains(WidgetState.selected) ? accent : secondary,
        ),
      ),
    ),
  );
}
