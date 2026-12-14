import 'dart:typed_data';

import 'package:edither/src/color_spaces.dart';
import 'package:edither/src/error_diffusers.dart';
import 'package:edither/src/float32.dart';
import 'package:edither/src/pixel_mappers.dart';
import 'package:image/image.dart' as img;

class _SourcePixels {
  new({
    required this.srgb,
    required this.linear,
    required this.alpha,
  });

  final Uint16List srgb;
  final Uint16List linear;
  final Uint16List alpha;
}

/// Flat writable view over an output image's pixel buffer.
///
/// [bytes8] and [bytes16] are the live backing lists of an
/// [img.ImageDataUint8] / [img.ImageDataUint16] image (exactly one is
/// non-null on the fast path). When both are null, writes fall back to
/// [img.Image.setPixelRgba].
class _OutputSink {
  new(this.image, this.bytes8, this.bytes16);

  final img.Image image;
  final Uint8List? bytes8;
  final Uint16List? bytes16;

  void write(
    int index,
    int x,
    int y,
    ({int r, int g, int b}) color,
    int alpha,
  ) {
    final offset = index * 4;
    final bytes16 = this.bytes16;
    if (bytes16 != null) {
      bytes16[offset] = color.r;
      bytes16[offset + 1] = color.g;
      bytes16[offset + 2] = color.b;
      bytes16[offset + 3] = alpha;
      return;
    }
    final bytes8 = this.bytes8;
    if (bytes8 != null) {
      bytes8[offset] = (color.r / 257).round();
      bytes8[offset + 1] = (color.g / 257).round();
      bytes8[offset + 2] = (color.b / 257).round();
      bytes8[offset + 3] = (alpha / 257).round();
      return;
    }
    if (image.format == img.Format.uint16) {
      image.setPixelRgba(x, y, color.r, color.g, color.b, alpha);
      return;
    }
    image.setPixelRgba(
      x,
      y,
      (color.r / 257).round(),
      (color.g / 257).round(),
      (color.b / 257).round(),
      (alpha / 257).round(),
    );
  }
}

/// Packs 16-bit sRGB channels into the 8-bit key used for palette lookups,
/// matching the rounding done when writing 8-bit output.
int _packedSrgb8(int r, int g, int b) =>
    ((r / 257).round() << 16) | ((g / 257).round() << 8) | (b / 257).round();

/// Dithers images using a fixed color palette.
///
/// Exactly one of [matrix] or [mapper] must be set before calling [dither].
/// A [Ditherer] can be reused for multiple images.
class Ditherer {
  /// Creates a ditherer using a copy of [palette].
  ///
  /// The palette must not be empty. Palette colors should be opaque.
  new(List<img.Color> palette) : _palette = _copyPalette(palette) {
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
  img.Image dither(img.Image source) =>
      _run(source, recordIndices: false).image;

  /// Runs the dither, optionally recording the palette index of every
  /// pixel (in row-major order) for [ditherPaletted].
  ///
  /// When indices are recorded, the packed-palette map maps a packed
  /// 8-bit sRGB color to its palette index; it is only consulted for fully
  /// transparent pixels, whose written RGB differs between the mapper
  /// path (source color) and the matrix path (black). Recorded indices are
  /// canonicalized through that map, so when a palette contains duplicate
  /// colors the last duplicate wins — exactly as the previous RGBA
  /// round-trip through a string-keyed map behaved.
  ({img.Image image, Uint8List? indices}) _run(
    img.Image source, {
    required bool recordIndices,
  }) {
    _validate();
    final sourcePixels = _readSource(source);
    final output = _createOutput(source);
    final sink = _sinkFor(output);
    final indices = recordIndices
        ? Uint8List(source.width * source.height)
        : null;
    final packedPalette = indices == null ? null : _packedPaletteIndices();
    final canonicalIndices = packedPalette == null
        ? null
        : [
            for (final color in _srgbPalette)
              packedPalette[_packedSrgb8(color.r, color.g, color.b)]!,
          ];

    final pixelMapper = mapper;
    if (pixelMapper != null) {
      _ditherWithMapper(
        sourcePixels,
        sink,
        pixelMapper,
        indices: indices,
        packedPalette: packedPalette,
        canonicalIndices: canonicalIndices,
      );
    } else {
      _ditherWithMatrix(
        sourcePixels,
        sink,
        matrix!,
        indices: indices,
        packedPalette: packedPalette,
        canonicalIndices: canonicalIndices,
      );
    }
    return (image: output, indices: indices);
  }

  static _OutputSink _sinkFor(img.Image output) {
    final data = output.data;
    if (data is img.ImageDataUint8) {
      return _OutputSink(output, data.data, null);
    }
    if (data is img.ImageDataUint16) {
      return _OutputSink(output, null, data.data);
    }
    return _OutputSink(output, null, null);
  }

  /// Maps each palette color, packed as 8-bit sRGB, to its palette index.
  /// Later duplicates overwrite earlier ones, as in the previous
  /// string-keyed lookup.
  Map<int, int> _packedPaletteIndices() {
    final map = <int, int>{};
    for (var i = 0; i < _srgbPalette.length; i++) {
      final color = _srgbPalette[i];
      map[_packedSrgb8(color.r, color.g, color.b)] = i;
    }
    return map;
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

    final indices = _run(source, recordIndices: true).indices!;
    final palette = img.PaletteUint8(_palette.length, 3);

    for (var i = 0; i < _srgbPalette.length; i++) {
      final color = _srgbPalette[i];
      palette.setRgb(
        i,
        (color.r / 257).round(),
        (color.g / 257).round(),
        (color.b / 257).round(),
      );
    }

    final output = img.Image(
      width: source.width,
      height: source.height,
      palette: palette,
    );
    final outData = output.data;
    if (outData is img.ImageDataUint8) {
      // Paletted uint8 data is one index byte per pixel, row-major.
      outData.data.setAll(0, indices);
    } else {
      for (var y = 0; y < output.height; y++) {
        for (var x = 0; x < output.width; x++) {
          output.setPixelIndex(x, y, indices[y * output.width + x]);
        }
      }
    }
    return output;
  }

  _SourcePixels _readSource(img.Image source) {
    final width = source.width;
    final height = source.height;
    final pixelCount = width * height;

    // Fast path: flat typed buffer for the common uint8/uint16 RGB/RGBA
    // layouts. 1/2-channel, paletted, and other formats (float, int,
    // sub-byte) keep the generic getPixel path below.
    final numChannels = source.numChannels;
    if (!source.hasPalette && (numChannels == 3 || numChannels == 4)) {
      final data = source.data;
      if (data is img.ImageDataUint8) {
        return _readSourceUint8(data.data, numChannels, pixelCount);
      }
      if (data is img.ImageDataUint16) {
        return _readSourceUint16(data.data, numChannels, pixelCount);
      }
    }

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

  static _SourcePixels _readSourceUint8(
    Uint8List raw,
    int numChannels,
    int pixelCount,
  ) {
    final srgb = Uint16List(pixelCount * 3);
    final linear = Uint16List(pixelCount * 3);
    final alpha = Uint16List(pixelCount);
    final hasAlpha = numChannels == 4;

    var srcOffset = 0;
    var offset = 0;
    for (var i = 0; i < pixelCount; i++) {
      final r8 = raw[srcOffset];
      final g8 = raw[srcOffset + 1];
      final b8 = raw[srcOffset + 2];
      srgb[offset] = r8 * 257;
      srgb[offset + 1] = g8 * 257;
      srgb[offset + 2] = b8 * 257;
      linear[offset] = linearize255To65535(r8);
      linear[offset + 1] = linearize255To65535(g8);
      linear[offset + 2] = linearize255To65535(b8);
      alpha[i] = hasAlpha ? raw[srcOffset + 3] * 257 : channel16Max;

      srcOffset += numChannels;
      offset += 3;
    }

    return _SourcePixels(srgb: srgb, linear: linear, alpha: alpha);
  }

  static _SourcePixels _readSourceUint16(
    Uint16List raw,
    int numChannels,
    int pixelCount,
  ) {
    final srgb = Uint16List(pixelCount * 3);
    final linear = Uint16List(pixelCount * 3);
    final alpha = Uint16List(pixelCount);
    final hasAlpha = numChannels == 4;

    var srcOffset = 0;
    var offset = 0;
    for (var i = 0; i < pixelCount; i++) {
      final r = raw[srcOffset];
      final g = raw[srcOffset + 1];
      final b = raw[srcOffset + 2];
      srgb[offset] = r;
      srgb[offset + 1] = g;
      srgb[offset + 2] = b;
      linear[offset] = linearize65535(r);
      linear[offset + 1] = linearize65535(g);
      linear[offset + 2] = linearize65535(b);
      alpha[i] = hasAlpha ? raw[srcOffset + 3] : channel16Max;

      srcOffset += numChannels;
      offset += 3;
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
    _OutputSink sink,
    PixelMapper pixelMapper, {
    Uint8List? indices,
    Map<int, int>? packedPalette,
    List<int>? canonicalIndices,
  }) {
    final width = sink.image.width;
    final height = sink.image.height;

    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final index = y * width + x;
        final offset = index * 3;
        final alpha = source.alpha[index];

        if (alpha == 0) {
          final r = source.srgb[offset];
          final g = source.srgb[offset + 1];
          final b = source.srgb[offset + 2];
          sink.write(index, x, y, (r: r, g: g, b: b), 0);
          if (indices != null) {
            indices[index] = packedPalette![_packedSrgb8(r, g, b)] ?? 0;
          }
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
        sink.write(index, x, y, _srgbPalette[paletteIndex], alpha);
        if (indices != null) {
          indices[index] = canonicalIndices![paletteIndex];
        }
      }
    }
  }

  void _ditherWithMatrix(
    _SourcePixels source,
    _OutputSink sink,
    ErrorDiffusionMatrix diffusionMatrix, {
    Uint8List? indices,
    Map<int, int>? packedPalette,
    List<int>? canonicalIndices,
  }) {
    final width = sink.image.width;
    final height = sink.image.height;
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
          sink.write(index, pixelX, y, (r: 0, g: 0, b: 0), 0);
          if (indices != null) {
            // Transparent pixels were written as black; the paletted
            // image records black's palette index (or 0 when absent).
            indices[index] = packedPalette![0] ?? 0;
          }
        } else {
          sink.write(index, pixelX, y, _srgbPalette[paletteIndex], alpha);
          if (indices != null) {
            indices[index] = canonicalIndices![paletteIndex];
          }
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
