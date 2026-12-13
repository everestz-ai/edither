import 'dart:typed_data';

import 'package:edither/src/color_spaces.dart';
import 'package:edither/src/error_diffusers.dart';
import 'package:edither/src/float32.dart';
import 'package:edither/src/pixel_mappers.dart';
import 'package:image/image.dart' as img;

class _SourcePixels {
  _SourcePixels({
    required this.srgb,
    required this.linear,
    required this.alpha,
  });

  final Uint16List srgb;
  final Uint16List linear;
  final Uint16List alpha;
}

/// Dithers images using a fixed color palette.
///
/// Exactly one of [matrix] or [mapper] must be set before calling [dither].
/// A [Ditherer] can be reused for multiple images.
class Ditherer {
  /// Creates a ditherer using a copy of [palette].
  ///
  /// The palette must not be empty. Palette colors should be opaque.
  Ditherer(List<img.Color> palette) : _palette = _copyPalette(palette) {
    if (palette.isEmpty) {
      throw ArgumentError('The palette must not be empty.');
    }
    _linearPalette = [for (final color in _palette) toLinearRgb(color)];
    _srgbPalette = [for (final color in _palette) toSrgb16(color)];
  }

  final List<img.Color> _palette;
  late final List<({int r, int g, int b})> _linearPalette;
  late final List<({int r, int g, int b})> _srgbPalette;

  /// The error-diffusion matrix to use, or null when using [mapper].
  ErrorDiffusionMatrix? matrix;

  /// The per-pixel mapper to use, or null when using [matrix].
  PixelMapper? mapper;

  /// Whether error diffusion alternates direction on every row.
  ///
  /// This reduces line artifacts. It has no effect when [mapper] is used.
  bool serpentine = false;

  /// Returns a copy of the palette used by this ditherer.
  List<img.Color> getPalette() => _copyPalette(_palette);

  static List<img.Color> _copyPalette(List<img.Color> palette) => [
    for (final color in palette) color.clone(),
  ];

  void _validate() {
    if ((matrix == null) == (mapper == null)) {
      throw StateError('Exactly one of matrix or mapper must be set.');
    }
  }

  /// Dithers [source] and returns a new RGBA image.
  ///
  /// The source image is not modified. Alpha values are preserved; RGB values
  /// in fully transparent pixels are not dithered.
  img.Image dither(img.Image source) {
    _validate();
    final sourcePixels = _readSource(source);
    final output = _createOutput(source);

    final pixelMapper = mapper;
    if (pixelMapper != null) {
      _ditherWithMapper(sourcePixels, output, pixelMapper);
    } else {
      _ditherWithMatrix(sourcePixels, output, matrix!);
    }
    return output;
  }

  /// Dithers a copy of [source].
  ///
  /// This is equivalent to [dither], which never modifies its input.
  img.Image ditherCopy(img.Image source) => dither(source);

  /// Dithers [source] into an image backed by this ditherer's palette.
  ///
  /// The palette must contain at most 256 colors. Alpha is not represented in
  /// the returned palette image.
  img.Image ditherPaletted(img.Image source) {
    if (_palette.length > 256) {
      throw StateError('A paletted image supports at most 256 colors.');
    }

    final rgba = dither(source);
    final palette = img.PaletteUint8(_palette.length, 3);
    final indices = <String, int>{};

    String key(int r, int g, int b) => '$r,$g,$b';

    for (var i = 0; i < _srgbPalette.length; i++) {
      final color = _srgbPalette[i];
      final r = (color.r / 257).round();
      final g = (color.g / 257).round();
      final b = (color.b / 257).round();
      palette.setRgb(i, r, g, b);
      indices[key(r, g, b)] = i;
    }

    final output = img.Image(
      width: source.width,
      height: source.height,
      palette: palette,
    );
    final use16Bit = rgba.format == img.Format.uint16;

    for (var y = 0; y < output.height; y++) {
      for (var x = 0; x < output.width; x++) {
        final pixel = rgba.getPixel(x, y);
        final r = use16Bit ? (pixel.r / 257).round() : pixel.r.toInt();
        final g = use16Bit ? (pixel.g / 257).round() : pixel.g.toInt();
        final b = use16Bit ? (pixel.b / 257).round() : pixel.b.toInt();
        output.setPixelIndex(x, y, indices[key(r, g, b)] ?? 0);
      }
    }
    return output;
  }

  _SourcePixels _readSource(img.Image source) {
    final width = source.width;
    final height = source.height;
    final pixelCount = width * height;
    final srgb = Uint16List(pixelCount * 3);
    final linear = Uint16List(pixelCount * 3);
    final alpha = Uint16List(pixelCount);

    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final pixel = source.getPixel(x, y);
        final index = y * width + x;
        final offset = index * 3;
        final int r;
        final int g;
        final int b;

        if (!source.hasPalette && source.numChannels == 1) {
          r = channelTo16(pixel.r, pixel.maxChannelValue);
          g = r;
          b = r;
        } else if (!source.hasPalette && source.numChannels == 2) {
          r = channelTo16(pixel.r, pixel.maxChannelValue);
          g = r;
          b = r;
        } else {
          r = channelTo16(pixel.r, pixel.maxChannelValue);
          g = channelTo16(pixel.g, pixel.maxChannelValue);
          b = channelTo16(pixel.b, pixel.maxChannelValue);
        }

        srgb[offset] = r;
        srgb[offset + 1] = g;
        srgb[offset + 2] = b;
        linear[offset] = linearize65535(r);
        linear[offset + 1] = linearize65535(g);
        linear[offset + 2] = linearize65535(b);
        alpha[index] = alphaTo16(pixel);
      }
    }

    return _SourcePixels(srgb: srgb, linear: linear, alpha: alpha);
  }

  img.Image _createOutput(img.Image source) {
    final use16Bit =
        source.format != img.Format.uint8 ||
        _palette.any((color) => color.maxChannelValue > 255);
    return img.Image(
      width: source.width,
      height: source.height,
      format: use16Bit ? img.Format.uint16 : img.Format.uint8,
      numChannels: 4,
    );
  }

  void _writePixel(
    img.Image output,
    int x,
    int y,
    ({int r, int g, int b}) color,
    int alpha,
  ) {
    if (output.format == img.Format.uint16) {
      output.setPixelRgba(x, y, color.r, color.g, color.b, alpha);
      return;
    }
    output.setPixelRgba(
      x,
      y,
      (color.r / 257).round(),
      (color.g / 257).round(),
      (color.b / 257).round(),
      (alpha / 257).round(),
    );
  }

  int _closestColor(int r, int g, int b) {
    var bestIndex = 0;
    var bestDistance = 0xFFFFFFFF;

    for (var i = 0; i < _linearPalette.length; i++) {
      final color = _linearPalette[i];
      final distance =
          1063 * _squaredDifference(r, color.r) ~/ 5000 +
          447 * _squaredDifference(g, color.g) ~/ 625 +
          361 * _squaredDifference(b, color.b) ~/ 5000;

      if (distance < bestDistance) {
        if (distance == 0) {
          return i;
        }
        bestIndex = i;
        bestDistance = distance;
      }
    }
    return bestIndex;
  }

  static int _squaredDifference(int first, int second) {
    final difference = first - second;
    return (difference * difference) >> 2;
  }

  void _ditherWithMapper(
    _SourcePixels source,
    img.Image output,
    PixelMapper pixelMapper,
  ) {
    final width = output.width;
    final height = output.height;

    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final index = y * width + x;
        final offset = index * 3;
        final alpha = source.alpha[index];

        if (alpha == 0) {
          _writePixel(output, x, y, (
            r: source.srgb[offset],
            g: source.srgb[offset + 1],
            b: source.srgb[offset + 2],
          ), 0);
          continue;
        }

        final mapped = pixelMapper(
          x,
          y,
          source.linear[offset],
          source.linear[offset + 1],
          source.linear[offset + 2],
        );
        final paletteIndex = _closestColor(mapped.r, mapped.g, mapped.b);
        _writePixel(output, x, y, _srgbPalette[paletteIndex], alpha);
      }
    }
  }

  void _ditherWithMatrix(
    _SourcePixels source,
    img.Image output,
    ErrorDiffusionMatrix diffusionMatrix,
  ) {
    final width = output.width;
    final height = output.height;
    final linear = Uint16List.fromList(source.linear);
    final currentPixel = diffusionMatrix.currentPixel;

    for (var y = 0; y < height; y++) {
      final reverse = serpentine && y.isEven;
      for (var x = 0; x < width; x++) {
        final pixelX = reverse ? width - 1 - x : x;
        final index = y * width + pixelX;
        final offset = index * 3;
        final oldR = linear[offset];
        final oldG = linear[offset + 1];
        final oldB = linear[offset + 2];
        final paletteIndex = _closestColor(oldR, oldG, oldB);
        final alpha = source.alpha[index];

        if (alpha == 0) {
          _writePixel(output, pixelX, y, (r: 0, g: 0, b: 0), 0);
        } else {
          _writePixel(output, pixelX, y, _srgbPalette[paletteIndex], alpha);
        }

        final newColor = _linearPalette[paletteIndex];
        final errorR = oldR - newColor.r;
        final errorG = oldG - newColor.g;
        final errorB = oldB - newColor.b;

        for (var matrixY = 0; matrixY < diffusionMatrix.length; matrixY++) {
          final row = diffusionMatrix[matrixY];
          for (var matrixX = 0; matrixX < row.length; matrixX++) {
            final weight = row[matrixX];
            if (weight == 0) {
              continue;
            }

            final (deltaX, deltaY) = diffusionMatrix.offset(
              matrixX,
              matrixY,
              currentPixel,
            );
            final targetX = pixelX + (reverse ? -deltaX : deltaX);
            final targetY = y + deltaY;
            if (targetX < 0 ||
                targetX >= width ||
                targetY < 0 ||
                targetY >= height) {
              continue;
            }

            final targetOffset = (targetY * width + targetX) * 3;
            final floatWeight = toFloat32(weight);
            linear[targetOffset] = roundClamp(
              toFloat32(
                toFloat32(linear[targetOffset].toDouble()) +
                    toFloat32(toFloat32(errorR.toDouble()) * floatWeight),
              ),
            );
            linear[targetOffset + 1] = roundClamp(
              toFloat32(
                toFloat32(linear[targetOffset + 1].toDouble()) +
                    toFloat32(toFloat32(errorG.toDouble()) * floatWeight),
              ),
            );
            linear[targetOffset + 2] = roundClamp(
              toFloat32(
                toFloat32(linear[targetOffset + 2].toDouble()) +
                    toFloat32(toFloat32(errorB.toDouble()) * floatWeight),
              ),
            );
          }
        }
      }
    }
  }
}

/// Returns whether two colors have the same 16-bit RGBA values.
bool sameColor(img.Color first, img.Color second) {
  final firstRgb = toSrgb16(first);
  final secondRgb = toSrgb16(second);
  return firstRgb == secondRgb && alphaTo16(first) == alphaTo16(second);
}

/// Returns whether two palettes contain the same colors, regardless of order.
bool samePalette(List<img.Color> first, List<img.Color> second) {
  if (first.length != second.length) {
    return false;
  }

  String key(img.Color color) {
    final rgb = toSrgb16(color);
    return '${rgb.r},${rgb.g},${rgb.b},${alphaTo16(color)}';
  }

  final counts = <String, int>{};
  for (final color in first) {
    final colorKey = key(color);
    counts[colorKey] = (counts[colorKey] ?? 0) + 1;
  }
  for (final color in second) {
    final colorKey = key(color);
    final count = counts[colorKey];
    if (count == null) {
      return false;
    }
    if (count == 1) {
      counts.remove(colorKey);
    } else {
      counts[colorKey] = count - 1;
    }
  }
  return counts.isEmpty;
}
