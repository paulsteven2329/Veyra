import 'package:flutter/widgets.dart';

abstract final class Palette {
  static const night = Color(0xff080c0b),
      nav = Color(0xff060908),
      charcoal = Color(0xff101715),
      nightSoft = Color(0xff151f1c),
      elevated = Color(0xff1a2722),
      rule = Color(0xff263730),
      emerald = Color(0xff10b981),
      deep = Color(0xff047857),
      hover = Color(0xff059669),
      bright = Color(0xff34d399),
      mint = Color(0xffa7f3d0),
      chosen = Color(0xff12382b),
      outgoing = Color(0xff065f46),
      incoming = Color(0xff17221e),
      snow = Color(0xfff2f7f5),
      quiet = Color(0xffa3b5ad),
      dim = Color(0xff84978f),
      warning = Color(0xfffbbf24),
      error = Color(0xfff87171),
      info = Color(0xff7dd3fc),
      background = Color(0xfff7faf9),
      paper = Color(0xffffffff),
      mist = Color(0xfff0f6f3),
      divider = Color(0xffdfe9e4),
      softMint = Color(0xffd1fae5),
      selected = Color(0xffe3f5ed),
      text = Color(0xff10251d),
      secondaryText = Color(0xff52665c),
      muted = Color(0xff687d73),
      inkSeed = deep,
      inkPrimary = deep,
      inkTint = selected,
      darkBackground = night,
      midnight = night,
      teal = deep,
      slate = dim,
      ivory = paper;
  static const signature = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [deep, emerald, bright],
  );
}

abstract final class Motion {
  static const fast = Duration(milliseconds: 140),
      standard = Duration(milliseconds: 220),
      page = Duration(milliseconds: 300);
  static Duration of(BuildContext c, Duration duration) =>
      (MediaQuery.maybeOf(c)?.disableAnimations ?? false)
      ? Duration.zero
      : duration;
}

abstract final class Metrics {
  static const button = 12.0,
      input = 14.0,
      card = 16.0,
      bubble = 18.0,
      dialog = 20.0,
      tablet = 600.0,
      desktop = 1024.0,
      large = 1440.0,
      reading = 840.0;
}
