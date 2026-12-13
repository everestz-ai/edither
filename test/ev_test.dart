import 'dart:io';

import 'package:edither/edither.dart' as edither;
import 'package:image/image.dart' as img;
import 'package:test/test.dart';

/// Returns the pixel triples (r, g, b per pixel, row-major) of [image].
List<int> _rgbTriples(img.Image image) {
  final triples = <int>[];
  for (var y = 0; y < image.height; y++) {
    for (var x = 0; x < image.width; x++) {
      final pixel = image.getPixel(x, y);
      triples
        ..add(pixel.r.toInt())
        ..add(pixel.g.toInt())
        ..add(pixel.b.toInt());
    }
  }
  return triples;
}

/// Writes [image] as a PNG named [name] in `test/output/` and returns it.
File _writePng(String name, img.Image image) {
  return File('test/output/$name')
    ..createSync(recursive: true)
    ..writeAsBytesSync(img.encodePng(image));
}

void main() {
  if (!File('test/ev.jpg').existsSync()) {
    test(
      'ev.jpg fixture is present',
      () {},
      skip: 'test/ev.jpg is not included in the published archive',
    );
    return;
  }

  final black = edither.ColorRgb8(0, 0, 0);
  final white = edither.ColorRgb8(255, 255, 255);
  final source = img.decodeJpg(File('test/ev.jpg').readAsBytesSync())!;
  // Downscale for speed; the asserted invariants do not depend on size.
  final photo = img.copyResize(
    source,
    width: 96,
    interpolation: img.Interpolation.average,
  );

  group('ev.jpg', () {
    test('decodes at its native size', () {
      expect((source.width, source.height), (1001, 683));
    });

    test('B/W error diffusion only emits palette colors', () {
      final ditherer =
          edither.Ditherer([black, white])
            ..matrix = edither.floydSteinberg
            ..serpentine = true;
      final result = ditherer.dither(photo);

      expect((result.width, result.height), (photo.width, photo.height));

      var violations = 0;
      for (var y = 0; y < result.height; y++) {
        for (var x = 0; x < result.width; x++) {
          final pixel = result.getPixel(x, y);
          final isPaletteColor =
              pixel.r == pixel.g &&
              pixel.g == pixel.b &&
              (pixel.r == 0 || pixel.r == 255) &&
              pixel.a == 255;
          if (!isPaletteColor) {
            violations++;
          }
        }
      }
      expect(violations, 0);
    });

    test('error diffusion is deterministic', () {
      final ditherer =
          edither.Ditherer([black, white])
            ..matrix = edither.floydSteinberg
            ..serpentine = true;
      final first = _rgbTriples(ditherer.dither(photo));
      expect(first.length, photo.width * photo.height * 3);
      final second = _rgbTriples(ditherer.dither(photo));
      expect(second, first);
    });

    test('leaves the source photo unchanged', () {
      final before = _rgbTriples(photo);
      (edither.Ditherer([black, white])
        ..matrix = edither.atkinson).dither(photo);
      expect(_rgbTriples(photo), before);
    });

    test('Bayer output stays within a color palette', () {
      final palette = [
        black,
        white,
        edither.ColorRgb8(255, 0, 0),
        edither.ColorRgb8(0, 255, 0),
        edither.ColorRgb8(0, 0, 255),
      ];
      final ditherer = edither.Ditherer(palette)
        ..mapper = edither.bayer(4, 4, 1);
      final result = ditherer.dither(photo);

      var violations = 0;
      for (var y = 0; y < result.height; y++) {
        for (var x = 0; x < result.width; x++) {
          final pixel = result.getPixel(x, y);
          final inPalette = palette.any(
            (candidate) => edither.sameColor(pixel, candidate),
          );
          if (!inPalette) {
            violations++;
          }
        }
      }
      expect(violations, 0);
    });

    test('paletted output is palette-backed B/W', () {
      final ditherer = edither.Ditherer([black, white])
        ..matrix = edither.floydSteinberg;
      final result = ditherer.ditherPaletted(photo);

      expect(result.hasPalette, isTrue);

      var violations = 0;
      for (var y = 0; y < result.height; y++) {
        for (var x = 0; x < result.width; x++) {
          final pixel = result.getPixel(x, y);
          final isPaletteColor =
              pixel.r == pixel.g &&
              pixel.g == pixel.b &&
              (pixel.r == 0 || pixel.r == 255);
          if (!isPaletteColor) {
            violations++;
          }
        }
      }
      expect(violations, 0);
    });

    test('generates dithered PNGs in test/output', () {
      final ditherers = <String, edither.Ditherer>{
        'ev_floyd_steinberg.png':
            edither.Ditherer([black, white])
              ..matrix = edither.floydSteinberg
              ..serpentine = true,
        'ev_atkinson.png': edither.Ditherer([black, white])
          ..matrix = edither.atkinson,
        'ev_bayer8.png': edither.Ditherer([black, white])
          ..mapper = edither.bayer(8, 8, 1),
      };

      for (final entry in ditherers.entries) {
        final file = _writePng(entry.key, entry.value.dither(source));
        expect(file.lengthSync(), greaterThan(0));
      }
    });
  });
}
