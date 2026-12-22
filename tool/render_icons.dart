// Run from the app root with flutter test tool/render_icons.dart.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as raster;
import 'package:veyra/core/design_system/brand.dart';

Future<void> render(
  String path,
  int pixels, {
  double corner = .24,
  double inset = .13,
  bool foreground = false,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final size = Size.square(pixels.toDouble());
  WavePainter(
    const AlwaysStoppedAnimation(0),
    const Color(0xffffffff),
    tile: true,
    corner: corner,
    inset: inset,
    foreground: foreground,
  ).paint(canvas, size);
  final picture = recorder.endRecording();
  final image = await picture.toImage(pixels, pixels);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  final file = File(path);
  await file.parent.create(recursive: true);
  final png = bytes!.buffer.asUint8List();
  if (path.startsWith('ios/') && corner == 0) {
    // iOS app icons must omit the alpha channel altogether.
    await file.writeAsBytes(
      raster.encodePng(raster.decodePng(png)!.convert(numChannels: 3)),
    );
  } else {
    await file.writeAsBytes(png);
  }
  image.dispose();
  picture.dispose();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Export Veyra icons from the shared painter', () async {
    const res = 'android/app/src/main/res';
    for (final (density, scale) in [
      ('mdpi', 1.0),
      ('hdpi', 1.5),
      ('xhdpi', 2.0),
      ('xxhdpi', 3.0),
      ('xxxhdpi', 4.0),
    ]) {
      await render(
        '$res/mipmap-$density/ic_launcher.png',
        (48 * scale).round(),
      );
      await render(
        '$res/drawable-$density/veyra_wave.png',
        (108 * scale).round(),
        foreground: true,
        inset: .215,
      );
      await render(
        '$res/drawable-$density/veyra_splash.png',
        (80 * scale).round(),
      );
      await render(
        '$res/drawable-$density/veyra_notification.png',
        (24 * scale).round(),
        foreground: true,
        inset: .06,
      );
    }
    const ios = 'ios/Runner/Assets.xcassets';
    for (final f in Directory('$ios/AppIcon.appiconset').listSync()) {
      final m = RegExp(r'Icon-App-([0-9.]+)x[0-9.]+@(\d)x.png$')
          .firstMatch(f.path);
      if (m != null) {
        await render(
          f.path,
          (double.parse(m[1]!) * int.parse(m[2]!)).round(),
          corner: 0,
        );
      }
    }
    for (final scale in [1, 2, 3]) {
      await render(
        '$ios/LaunchImage.imageset/LaunchImage${scale == 1 ? "" : "@${scale}x"}.png',
        80 * scale,
      );
    }
    for (final px in [16, 32, 64, 128, 256, 512, 1024]) {
      await render(
        'macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_$px.png',
        px,
      );
    }
    for (final px in [192, 512]) {
      await render('web/icons/Icon-$px.png', px);
      await render(
        'web/icons/Icon-maskable-$px.png',
        px,
        corner: 0,
        inset: .17,
      );
    }
    await render('web/favicon.png', 16);
    // ICO supports embedded PNGs. Keep all sizes from the same vector source.
    final icons = [
      for (final px in [16, 32, 64, 128, 256])
        File('macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_$px.png')
            .readAsBytesSync(),
    ];
    final out = <int>[];
    void le(int n, int bytes) {
      for (var i = 0; i < bytes; i++) {
        out.add((n >> (i * 8)) & 255);
      }
    }

    le(0, 2);
    le(1, 2);
    le(icons.length, 2);
    var offset = 6 + 16 * icons.length;
    for (final (i, png) in icons.indexed) {
      le(16 << i, 1);
      le(16 << i, 1);
      le(0, 2);
      le(1, 2);
      le(32, 2);
      le(png.length, 4);
      le(offset, 4);
      offset += png.length;
    }
    await File('windows/runner/resources/app_icon.ico')
        .writeAsBytes([...out, ...icons.expand((v) => v)]);
  });
}
