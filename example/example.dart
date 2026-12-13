import 'dart:io';

import 'package:edither/edither.dart';
import 'package:image/image.dart' as img;

/// Dithers a generated gradient with three algorithms and writes one PNG
/// per algorithm (`floyd_steinberg.png`, `atkinson.png`, `bayer8.png`)
/// into the current directory.
///
/// Run from the package root: `dart run example/example.dart`
void main() {
  final source = _gradient();
  final palette = [ColorRgb8(0, 0, 0), ColorRgb8(255, 255, 255)];

  void save(String name, img.Image image) {
    File(name).writeAsBytesSync(img.encodePng(image));
    stdout.writeln('wrote $name');
  }

  save(
    'floyd_steinberg.png',
    (Ditherer(palette)
          ..matrix = floydSteinberg
          ..serpentine = true)
        .dither(source),
  );
  save('atkinson.png', (Ditherer(palette)..matrix = atkinson).dither(source));
  save(
    'bayer8.png',
    (Ditherer(palette)..mapper = bayer(8, 8, 1)).dither(source),
  );
}

img.Image _gradient() {
  final image = img.Image(width: 128, height: 128, numChannels: 4);
  for (var y = 0; y < image.height; y++) {
    for (var x = 0; x < image.width; x++) {
      final v = (x + y) * 255 ~/ (image.width + image.height - 2);
      image.setPixelRgb(x, y, v, v, v);
    }
  }
  return image;
}
