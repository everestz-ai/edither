import 'dart:io';

import 'package:edither/edither.dart' as edither;
import 'package:image/image.dart' as img;
import 'package:test/test.dart';

img.Image readFixture(String name) {
  return img.decodePng(File('test/fixtures/$name').readAsBytesSync())!;
}

void main() {
  if (!File('test/fixtures/gradient.png').existsSync()) {
    test(
      'upstream golden fixtures are present',
      () {},
      skip:
          'test/fixtures/ golden PNGs are not included in this '
          'source distribution',
    );
    return;
  }
  final source = readFixture('gradient.png');
  final black = edither.ColorRgb8(0, 0, 0);
  final white = edither.ColorRgb8(255, 255, 255);

  void check(String name, void Function(edither.Ditherer) configure) {
    test(name, () {
      final ditherer = edither.Ditherer([black, white]);
      configure(ditherer);
      final actual = ditherer.dither(source);
      final expected = readFixture(name);
      var mismatches = 0;
      for (var y = 0; y < expected.height; y++) {
        for (var x = 0; x < expected.width; x++) {
          if (actual.getPixel(x, y).r != expected.getPixel(x, y).r) {
            mismatches++;
          }
        }
      }
      expect(mismatches, 0);
    });
  }

  check('edm_simple2d.png', (d) => d.matrix = edither.simple2d);
  check('edm_floyd-steinberg.png', (d) => d.matrix = edither.floydSteinberg);
  check(
    'edm_jarvis-judice-ninke.png',
    (d) => d.matrix = edither.jarvisJudiceNinke,
  );
  check('edm_atkinson.png', (d) => d.matrix = edither.atkinson);
  check(
    'edm_simple2d_serpentine.png',
    (d) =>
        d
          ..matrix = edither.simple2d
          ..serpentine = true,
  );
  check(
    'edm_floyd-steinberg_serpentine.png',
    (d) =>
        d
          ..matrix = edither.floydSteinberg
          ..serpentine = true,
  );
  check(
    'edm_floyd-steinberg_strength_02.png',
    (d) =>
        d.matrix = edither.errorDiffusionStrength(edither.floydSteinberg, 0.5),
  );

  check('bayer_2x2_gradient.png', (d) => d.mapper = edither.bayer(2, 2, 1));
  check('bayer_4x4_gradient.png', (d) => d.mapper = edither.bayer(4, 4, 1));
  check('bayer_8x8_gradient.png', (d) => d.mapper = edither.bayer(8, 8, 1));
  check('bayer_16x16_gradient.png', (d) => d.mapper = edither.bayer(16, 16, 1));
  check('bayer_16x8_gradient.png', (d) => d.mapper = edither.bayer(16, 8, 1));

  check(
    'ClusteredDot4x4.png',
    (d) => d.mapper = edither.pixelMapperFromMatrix(edither.clusteredDot4x4, 1),
  );
  check(
    'ClusteredDotDiagonal8x8.png',
    (d) =>
        d.mapper = edither.pixelMapperFromMatrix(
          edither.clusteredDotDiagonal8x8,
          1,
        ),
  );
  check(
    'Vertical5x3.png',
    (d) => d.mapper = edither.pixelMapperFromMatrix(edither.vertical5x3, 1),
  );
  check(
    'Horizontal3x5.png',
    (d) => d.mapper = edither.pixelMapperFromMatrix(edither.horizontal3x5, 1),
  );
  check(
    'ClusteredDotDiagonal6x6.png',
    (d) =>
        d.mapper = edither.pixelMapperFromMatrix(
          edither.clusteredDotDiagonal6x6,
          1,
        ),
  );
  check(
    'ClusteredDotDiagonal8x8_2.png',
    (d) =>
        d.mapper = edither.pixelMapperFromMatrix(
          edither.clusteredDotDiagonal8x82,
          1,
        ),
  );
  check(
    'ClusteredDotDiagonal16x16_gradient.png',
    (d) =>
        d.mapper = edither.pixelMapperFromMatrix(
          edither.clusteredDotDiagonal16x16,
          1,
        ),
  );
  check(
    'ClusteredDot6x6.png',
    (d) => d.mapper = edither.pixelMapperFromMatrix(edither.clusteredDot6x6, 1),
  );
  check(
    'ClusteredDotSpiral5x5.png',
    (d) =>
        d.mapper = edither.pixelMapperFromMatrix(
          edither.clusteredDotSpiral5x5,
          1,
        ),
  );
  check(
    'ClusteredDotHorizontalLine.png',
    (d) =>
        d.mapper = edither.pixelMapperFromMatrix(
          edither.clusteredDotHorizontalLine,
          1,
        ),
  );
  check(
    'ClusteredDotVerticalLine.png',
    (d) =>
        d.mapper = edither.pixelMapperFromMatrix(
          edither.clusteredDotVerticalLine,
          1,
        ),
  );
  check(
    'ClusteredDot8x8.png',
    (d) => d.mapper = edither.pixelMapperFromMatrix(edither.clusteredDot8x8, 1),
  );
  check(
    'ClusteredDot6x6_2.png',
    (d) =>
        d.mapper = edither.pixelMapperFromMatrix(edither.clusteredDot6x62, 1),
  );
  check(
    'ClusteredDot6x6_3.png',
    (d) =>
        d.mapper = edither.pixelMapperFromMatrix(edither.clusteredDot6x63, 1),
  );
  check(
    'ClusteredDotDiagonal8x8_3.png',
    (d) =>
        d.mapper = edither.pixelMapperFromMatrix(
          edither.clusteredDotDiagonal8x83,
          1,
        ),
  );

  void checkRgba(
    String name,
    img.Image source,
    List<edither.Color> palette,
    void Function(edither.Ditherer) configure,
  ) {
    test(name, () {
      final ditherer = edither.Ditherer(palette);
      configure(ditherer);
      final actual = ditherer.dither(source);
      final expected = readFixture(name);
      var mismatches = 0;
      for (var y = 0; y < expected.height; y++) {
        for (var x = 0; x < expected.width; x++) {
          final actualPixel = actual.getPixel(x, y);
          final expectedPixel = expected.getPixel(x, y);
          if (actualPixel.r != expectedPixel.r ||
              actualPixel.g != expectedPixel.g ||
              actualPixel.b != expectedPixel.b ||
              actualPixel.a != expectedPixel.a) {
            mismatches++;
          }
        }
      }
      expect(mismatches, 0);
    });
  }

  final peppers = readFixture('peppers.png');
  final colorPalette = [
    edither.ColorRgb8(255, 0, 0),
    edither.ColorRgb8(0, 255, 0),
    edither.ColorRgb8(255, 255, 0),
    edither.ColorRgb8(0, 0, 0),
  ];
  checkRgba(
    'bayer_16x16_red-green-yellow-black.png',
    peppers,
    colorPalette,
    (d) => d.mapper = edither.bayer(16, 16, 1),
  );
  checkRgba(
    'edm_peppers_floyd-steinberg_red-green-yellow-black.png',
    peppers,
    colorPalette,
    (d) => d.matrix = edither.floydSteinberg,
  );

  final redGreenBlack = [
    edither.ColorRgb8(255, 0, 0),
    edither.ColorRgb8(0, 255, 0),
    edither.ColorRgb8(0, 0, 0),
  ];
  checkRgba(
    'edm_peppers_simpled2d_red-green-black.png',
    peppers,
    redGreenBlack,
    (d) => d.matrix = edither.simple2d,
  );
  checkRgba(
    'edm_peppers_floyd-steinberg_red-green-black.png',
    peppers,
    redGreenBlack,
    (d) => d.matrix = edither.floydSteinberg,
  );
  checkRgba(
    'edm_peppers_jarvis-judice-ninke_red-green-black.png',
    peppers,
    redGreenBlack,
    (d) => d.matrix = edither.jarvisJudiceNinke,
  );
  checkRgba(
    'edm_peppers_atkinson_red-green-black.png',
    peppers,
    redGreenBlack,
    (d) => d.matrix = edither.atkinson,
  );
  checkRgba(
    'edm_peppers_simpled2d_red-green-yellow-black.png',
    peppers,
    colorPalette,
    (d) => d.matrix = edither.simple2d,
  );
  checkRgba(
    'edm_peppers_jarvis-judice-ninke_red-green-yellow-black.png',
    peppers,
    colorPalette,
    (d) => d.matrix = edither.jarvisJudiceNinke,
  );
  checkRgba(
    'edm_peppers_atkinson_red-green-yellow-black.png',
    peppers,
    colorPalette,
    (d) => d.matrix = edither.atkinson,
  );

  final dice = readFixture('dice.png');
  final alphaPalette = [
    edither.ColorRgb8(0, 0, 0),
    edither.ColorRgb8(255, 255, 255),
    edither.ColorRgb8(255, 0, 0),
    edither.ColorRgb8(0, 255, 0),
    edither.ColorRgb8(0, 0, 255),
  ];
  checkRgba(
    'alpha_bayer.png',
    dice,
    alphaPalette,
    (d) => d.mapper = edither.bayer(4, 4, 1),
  );
  checkRgba(
    'alpha_floyd-steinberg.png',
    dice,
    alphaPalette,
    (d) => d.matrix = edither.floydSteinberg,
  );
}
