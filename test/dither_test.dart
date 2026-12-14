import 'package:edither/edither.dart' as edither;
import 'package:image/image.dart' as img;
import 'package:test/test.dart';

void main() {
  group('color spaces', () {
    test('linearizes sRGB channels', () {
      expect(edither.linearize(0), 0);
      expect(edither.linearize(1), closeTo(1, 1e-12));
      expect(edither.linearize(0.5), closeTo(0.21404114048223255, 1e-12));
      expect(edither.linearize255To65535(0), 0);
      expect(edither.linearize255To65535(255), 65535);
      expect(edither.linearize65535(65535), 65535);
    });

    test('linearization tables match the pow formula', () {
      for (var i = 0; i < 256; i++) {
        expect(
          edither.linearize255To65535(i),
          edither.roundToEven(edither.linearize(i / 255.0) * 65535),
        );
      }
      for (final value in [0, 1, 255, 256, 1000, 4095, 32768, 65534, 65535]) {
        expect(
          edither.linearize65535(value),
          edither.roundToEven(edither.linearize(value / 65535) * 65535),
        );
      }
      // Out-of-range inputs keep the original formula behavior.
      expect(
        edither.linearize255To65535(300),
        edither.roundToEven(edither.linearize(300 / 255.0) * 65535),
      );
      expect(
        edither.linearize65535(70000),
        edither.roundToEven(edither.linearize(70000 / 65535) * 65535),
      );
    });

    test('rounds halfway cases to even', () {
      expect(edither.roundToEven(0.5), 0);
      expect(edither.roundToEven(1.5), 2);
      expect(edither.roundToEven(2.5), 2);
      expect(edither.roundToEven(3.5), 4);
    });
  });

  group('matrices', () {
    test('generates Bayer matrices', () {
      expect(edither.bayerMatrix(2, 2), [
        [0, 3],
        [2, 1],
      ]);
      expect(edither.bayerMatrix(4, 4), [
        [0, 12, 3, 15],
        [8, 4, 11, 7],
        [2, 14, 1, 13],
        [10, 6, 9, 5],
      ]);
      expect(edither.bayerMatrix(4, 2), [
        [0, 4, 2, 6],
        [3, 7, 1, 5],
      ]);
      expect(edither.bayerMatrix(2, 4), [
        [0, 3],
        [4, 7],
        [2, 1],
        [6, 5],
      ]);
    });

    test('finds the current pixel in error-diffusion matrices', () {
      expect(edither.simple2d.currentPixel, 0);
      expect(edither.floydSteinberg.currentPixel, 1);
      expect(edither.jarvisJudiceNinke.currentPixel, 2);
    });

    test('scales error-diffusion strength', () {
      final scaled = edither.errorDiffusionStrength(
        edither.floydSteinberg,
        0.5,
      );
      expect(scaled[0][2], closeTo(7.0 / 32, 1e-7));
      expect(scaled[1][0], closeTo(3.0 / 32, 1e-7));
    });

    test('ships rectangular ordered matrices with valid values', () {
      final matrices = [
        edither.clusteredDot4x4,
        edither.clusteredDotDiagonal8x8,
        edither.vertical5x3,
        edither.horizontal3x5,
        edither.clusteredDotDiagonal6x6,
        edither.clusteredDotDiagonal8x82,
        edither.clusteredDotDiagonal16x16,
        edither.clusteredDot6x6,
        edither.clusteredDotSpiral5x5,
        edither.clusteredDotHorizontalLine,
        edither.clusteredDotVerticalLine,
        edither.clusteredDot8x8,
        edither.clusteredDot6x62,
        edither.clusteredDot6x63,
        edither.clusteredDotDiagonal8x83,
      ];

      for (final matrix in matrices) {
        final width = matrix.matrix.first.length;
        expect(matrix.matrix.every((row) => row.length == width), isTrue);
        expect(
          matrix.matrix
              .expand((row) => row)
              .every((value) => value >= 0 && value < matrix.max),
          isTrue,
        );
      }
    });
  });

  group('Ditherer', () {
    test('rejects an empty palette', () {
      expect(() => edither.Ditherer([]), throwsArgumentError);
    });

    test('requires exactly one dithering method', () {
      final ditherer = edither.Ditherer([
        edither.ColorRgb8(0, 0, 0),
        edither.ColorRgb8(255, 255, 255),
      ]);
      final source = img.Image(width: 1, height: 1);

      expect(() => ditherer.dither(source), throwsStateError);
      ditherer
        ..matrix = edither.floydSteinberg
        ..mapper = edither.bayer(2, 2, 1);
      expect(() => ditherer.dither(source), throwsStateError);
    });

    test('copies the palette', () {
      final palette = [
        edither.ColorRgb8(0, 0, 0),
        edither.ColorRgb8(255, 255, 255),
      ];
      final ditherer = edither.Ditherer(palette);
      palette[0] = edither.ColorRgb8(255, 0, 0);

      final copy = ditherer.getPalette();
      expect(copy[0].r, 0);
      copy[1] = edither.ColorRgb8(0, 255, 0);
      expect(ditherer.getPalette()[1].g, 255);
    });

    test('maps pixels to the closest palette color', () {
      final source = img.Image(width: 2, height: 1)
        ..setPixelRgb(0, 0, 255, 0, 0)
        ..setPixelRgb(1, 0, 0, 255, 0);
      final ditherer = edither.Ditherer([
        edither.ColorRgb8(255, 0, 0),
        edither.ColorRgb8(0, 255, 0),
      ])..mapper = ((x, y, r, g, b) => (r: r, g: g, b: b));

      final result = ditherer.dither(source);

      expect(result.getPixel(0, 0).r, 255);
      expect(result.getPixel(0, 0).g, 0);
      expect(result.getPixel(1, 0).r, 0);
      expect(result.getPixel(1, 0).g, 255);
    });

    test('preserves alpha with ordered dithering', () {
      final source = img.Image(width: 2, height: 1, numChannels: 4)
        ..setPixelRgba(0, 0, 255, 0, 0, 128)
        ..setPixelRgba(1, 0, 0, 255, 0, 0);
      final ditherer = edither.Ditherer([
        edither.ColorRgb8(255, 0, 0),
        edither.ColorRgb8(0, 255, 0),
      ])..mapper = ((x, y, r, g, b) => (r: r, g: g, b: b));

      final result = ditherer.dither(source);

      expect(result.getPixel(0, 0).a, 128);
      expect(result.getPixel(0, 0).r, 255);
      expect(result.getPixel(1, 0).a, 0);
    });

    test('preserves alpha with error diffusion', () {
      final source = img.Image(width: 2, height: 1, numChannels: 4)
        ..setPixelRgba(0, 0, 255, 0, 0, 128)
        ..setPixelRgba(1, 0, 0, 255, 0, 0);
      final ditherer = edither.Ditherer([
        edither.ColorRgb8(255, 0, 0),
        edither.ColorRgb8(0, 255, 0),
      ])..matrix = edither.floydSteinberg;

      final result = ditherer.dither(source);

      expect(result.getPixel(0, 0).a, 128);
      expect(result.getPixel(0, 0).r, 255);
      expect(result.getPixel(1, 0).a, 0);
      expect(result.getPixel(1, 0).r, 0);
      expect(result.getPixel(1, 0).g, 0);
      expect(result.getPixel(1, 0).b, 0);
    });

    test('does not modify the source image', () {
      final source = img.Image(width: 1, height: 1)
        ..setPixelRgb(0, 0, 12, 34, 56);
      (edither.Ditherer([
        edither.ColorRgb8(0, 0, 0),
        edither.ColorRgb8(255, 255, 255),
      ])..matrix = edither.floydSteinberg).dither(source);

      expect(source.getPixel(0, 0).r, 12);
      expect(source.getPixel(0, 0).g, 34);
      expect(source.getPixel(0, 0).b, 56);
    });

    test('supports 16-bit images', () {
      final source = img.Image(
        width: 1,
        height: 1,
        format: img.Format.uint16,
        numChannels: 4,
      )..setPixelRgba(0, 0, 65535, 0, 0, 32768);
      final ditherer = edither.Ditherer([
        edither.ColorRgb8(255, 0, 0),
        edither.ColorRgb8(0, 255, 0),
      ])..mapper = ((x, y, r, g, b) => (r: r, g: g, b: b));

      final result = ditherer.dither(source);

      expect(result.format, img.Format.uint16);
      expect(result.getPixel(0, 0).r, 65535);
      expect(result.getPixel(0, 0).a, 32768);
    });

    test('creates paletted output', () {
      final source = img.Image(width: 2, height: 1)
        ..setPixelRgb(0, 0, 255, 0, 0)
        ..setPixelRgb(1, 0, 0, 255, 0);
      final ditherer = edither.Ditherer([
        edither.ColorRgb8(255, 0, 0),
        edither.ColorRgb8(0, 255, 0),
      ])..mapper = ((x, y, r, g, b) => (r: r, g: g, b: b));

      final result = ditherer.ditherPaletted(source);

      expect(result.hasPalette, isTrue);
      expect(result.getPixel(0, 0).r, 255);
      expect(result.getPixel(0, 0).g, 0);
      expect(result.getPixel(1, 0).r, 0);
      expect(result.getPixel(1, 0).g, 255);
    });

    test('paletted transparent pixels use black with error diffusion', () {
      final source = img.Image(width: 2, height: 1, numChannels: 4)
        ..setPixelRgba(0, 0, 255, 0, 0, 255)
        ..setPixelRgba(1, 0, 0, 255, 0, 0);
      final ditherer = edither.Ditherer([
        edither.ColorRgb8(255, 0, 0),
        edither.ColorRgb8(0, 255, 0),
        edither.ColorRgb8(0, 0, 0),
      ])..matrix = edither.floydSteinberg;

      final result = ditherer.ditherPaletted(source);

      // The transparent pixel is written as black in RGBA output, so its
      // palette index is black's index (2), not its closest color (green).
      expect(result.getPixel(0, 0).r, 255);
      expect(result.getPixel(1, 0).r, 0);
      expect(result.getPixel(1, 0).g, 0);
      expect(result.getPixel(1, 0).b, 0);
    });

    test('paletted transparent pixels keep source color with a mapper', () {
      final source = img.Image(width: 2, height: 1, numChannels: 4)
        ..setPixelRgba(0, 0, 255, 0, 0, 255)
        ..setPixelRgba(1, 0, 0, 255, 0, 0);
      final ditherer = edither.Ditherer([
        edither.ColorRgb8(255, 0, 0),
        edither.ColorRgb8(0, 255, 0),
        edither.ColorRgb8(0, 0, 0),
      ])..mapper = ((x, y, r, g, b) => (r: r, g: g, b: b));

      final result = ditherer.ditherPaletted(source);

      // The transparent pixel keeps its source green in RGBA output, so
      // its palette index is green's index (1).
      expect(result.getPixel(0, 0).r, 255);
      expect(result.getPixel(1, 0).r, 0);
      expect(result.getPixel(1, 0).g, 255);
    });

    test('paletted output canonicalizes duplicate palette colors', () {
      final source = img.Image(width: 1, height: 1)
        ..setPixelRgb(0, 0, 255, 0, 0);
      final ditherer = edither.Ditherer([
        edither.ColorRgb8(255, 0, 0),
        edither.ColorRgb8(0, 255, 0),
        edither.ColorRgb8(255, 0, 0),
      ])..mapper = ((x, y, r, g, b) => (r: r, g: g, b: b));

      final result = ditherer.ditherPaletted(source);

      // Duplicate reds: the last duplicate wins, matching the previous
      // string-keyed RGBA round-trip.
      expect(result.getPixelIndex(0, 0), 2);
    });

    test('supports 1-channel grayscale sources via the generic path', () {
      final source = img.Image(width: 2, height: 1, numChannels: 1)
        ..setPixelRgb(0, 0, 0, 0, 0)
        ..setPixelRgb(1, 0, 255, 0, 0);
      final ditherer = edither.Ditherer([
        edither.ColorRgb8(0, 0, 0),
        edither.ColorRgb8(255, 255, 255),
      ])..mapper = ((x, y, r, g, b) => (r: r, g: g, b: b));

      final result = ditherer.dither(source);

      expect(result.getPixel(0, 0).r, 0);
      expect(result.getPixel(1, 0).r, 255);
      expect(result.getPixel(1, 0).g, 255);
      expect(result.getPixel(1, 0).b, 255);
      expect(result.getPixel(1, 0).a, 255);
    });

    test('supports 2-channel grayscale+alpha sources', () {
      final source = img.Image(width: 1, height: 1, numChannels: 2)
        ..setPixelRgba(0, 0, 255, 0, 0, 128);
      final ditherer = edither.Ditherer([
        edither.ColorRgb8(0, 0, 0),
        edither.ColorRgb8(255, 255, 255),
      ])..mapper = ((x, y, r, g, b) => (r: r, g: g, b: b));

      final result = ditherer.dither(source);

      expect(result.getPixel(0, 0).r, 255);
      expect(result.getPixel(0, 0).g, 255);
      expect(result.getPixel(0, 0).a, 128);
    });
  });

  group('palette helpers', () {
    test('compares palettes regardless of order', () {
      final black = edither.ColorRgb8(0, 0, 0);
      final white = edither.ColorRgb8(255, 255, 255);
      final red = edither.ColorRgb8(255, 0, 0);

      expect(edither.samePalette([black, white], [white, black]), isTrue);
      expect(edither.samePalette([black, white], [black, red]), isFalse);
      expect(edither.samePalette([black, black], [black]), isFalse);
    });
  });
}
