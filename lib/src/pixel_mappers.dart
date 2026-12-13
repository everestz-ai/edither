import 'dart:math' as math;

import 'package:edither/src/color_spaces.dart';
import 'package:edither/src/float32.dart';
import 'package:edither/src/ordered_ditherers.dart';

/// A 16-bit RGB color value.
typedef Rgb16 = ({int r, int g, int b});

/// Maps a pixel coordinate and its linear RGB value to a new linear RGB value.
///
/// Channel values are in the range [0, 65535].
typedef PixelMapper = Rgb16 Function(int x, int y, int r, int g, int b);

/// Clamps [value] to the 16-bit channel range and rounds ties to even.
int roundClamp(double value) {
  if (value < 0) {
    return 0;
  }
  if (value > channel16Max) {
    return channel16Max;
  }
  return roundToEven(value);
}

/// Returns a mapper that adds random noise to a grayscale version of a pixel.
///
/// The noise for each channel is chosen from [min] inclusive to [max]
/// exclusive, in normalized color units. For example, -0.5 and 0.5 allow the
/// color to shift through half of the available color range.
PixelMapper randomNoiseGrayscale(
  double min,
  double max, {
  math.Random? random,
}) {
  final randomSource = random ?? math.Random();
  final minimum = toFloat32(min);
  final range = toFloat32(toFloat32(max) - minimum);
  return (x, y, r, g, b) {
    final gray = (13933 * r + 46871 * g + 4732 * b + (1 << 15)) >> 16;
    final noise = toFloat32(
      toFloat32(toFloat32(randomSource.nextDouble()) * range) + minimum,
    );
    final value = roundClamp(
      toFloat32(toFloat32(gray.toDouble()) + toFloat32(65535.0 * noise)),
    );
    return (r: value, g: value, b: value);
  };
}

/// Returns a mapper that adds independent random noise to each RGB channel.
///
/// See [randomNoiseGrayscale] for the meaning of the minimum and maximum
/// values.
PixelMapper randomNoiseRgb(
  double minR,
  double maxR,
  double minG,
  double maxG,
  double minB,
  double maxB, {
  math.Random? random,
}) {
  final randomSource = random ?? math.Random();
  final minimumR = toFloat32(minR);
  final minimumG = toFloat32(minG);
  final minimumB = toFloat32(minB);
  final rangeR = toFloat32(toFloat32(maxR) - minimumR);
  final rangeG = toFloat32(toFloat32(maxG) - minimumG);
  final rangeB = toFloat32(toFloat32(maxB) - minimumB);

  int noisyChannel(int value, double minimum, double range) {
    final noise = toFloat32(
      toFloat32(toFloat32(randomSource.nextDouble()) * range) + minimum,
    );
    return roundClamp(
      toFloat32(toFloat32(value.toDouble()) + toFloat32(65535.0 * noise)),
    );
  }

  return (x, y, r, g, b) {
    return (
      r: noisyChannel(r, minimumR, rangeR),
      g: noisyChannel(g, minimumG, rangeG),
      b: noisyChannel(b, minimumB, rangeB),
    );
  };
}

int _log2(int value) {
  var result = 0;
  var remaining = value;
  remaining >>= 1;
  while (remaining != 0) {
    result++;
    remaining >>= 1;
  }
  return result;
}

/// Generates an unscaled Bayer threshold matrix.
///
/// The dimensions must be powers of two. The returned values must be divided
/// by `x * y` to produce thresholds.
List<List<int>> bayerMatrix(int xDim, int yDim) {
  if (xDim <= 0 || yDim <= 0) {
    throw ArgumentError('Bayer matrix dimensions must be positive.');
  }

  final m = _log2(xDim);
  final l = _log2(yDim);
  final matrix = List.generate(yDim, (_) => List<int>.filled(xDim, 0));

  for (var y = 0; y < yDim; y++) {
    for (var x = 0; x < xDim; x++) {
      var value = 0;
      var xMask = m;
      var yMask = l;
      var offset = 0;

      if (m == 0 || (m > l && l != 0)) {
        final xc = x ^ ((y << m) >> l);
        final yc = y;
        for (var bit = 0; bit < m + l;) {
          yMask--;
          value |= ((yc >> yMask) & 1) << bit;
          bit++;
          offset += m;
          while (offset >= l) {
            xMask--;
            value |= ((xc >> xMask) & 1) << bit;
            bit++;
            offset -= l;
          }
        }
      } else {
        final xc = x;
        final yc = y ^ ((x << l) >> m);
        for (var bit = 0; bit < m + l;) {
          xMask--;
          value |= ((xc >> xMask) & 1) << bit;
          bit++;
          offset += l;
          while (offset >= m) {
            yMask--;
            value |= ((yc >> yMask) & 1) << bit;
            bit++;
            offset -= m;
          }
        }
      }

      matrix[y][x] = value;
    }
  }

  return matrix;
}

double _thresholdToAddition(double scale, int value, int max) {
  final quotient = toFloat32(
    toFloat32((value + 1).toDouble()) / toFloat32(max.toDouble()),
  );
  return toFloat32(scale * toFloat32(quotient - 0.50000006));
}

/// Returns a mapper that applies a Bayer matrix of size [x] by [y].
///
/// Supported dimensions are powers of two, plus 3x3, 5x3, and 3x5. [strength]
/// controls how strongly the matrix is applied and is normally in [-1, 1].
/// Cache and reuse the returned mapper.
PixelMapper bayer(int x, int y, double strength) {
  if (x <= 0 || y <= 0) {
    throw ArgumentError('Bayer matrix dimensions must be positive.');
  }

  List<List<int>> matrix;
  if (x == 3 && y == 3) {
    matrix = [
      [0, 5, 2],
      [3, 8, 7],
      [6, 1, 4],
    ];
  } else if (x == 5 && y == 3) {
    matrix = [
      [0, 12, 7, 3, 9],
      [14, 8, 1, 5, 11],
      [6, 4, 10, 13, 2],
    ];
  } else if (x == 3 && y == 5) {
    matrix = [
      [0, 14, 16],
      [12, 8, 4],
      [7, 1, 10],
      [3, 5, 13],
      [9, 11, 2],
    ];
  } else if ((x & (x - 1)) == 0 && (y & (y - 1)) == 0) {
    matrix = bayerMatrix(x, y);
  } else {
    throw ArgumentError(
      'Bayer dimensions must both be powers of two, or one of 3x3, 5x3, 3x5.',
    );
  }

  final scale = toFloat32(65535.0 * toFloat32(strength));
  final max = x * y;
  final additions = List.generate(
    y,
    (row) => List.generate(
      x,
      (column) => _thresholdToAddition(scale, matrix[row][column], max),
    ),
  );

  return (xx, yy, r, g, b) {
    final addition = additions[yy % y][xx % x];
    return (
      r: roundClamp(toFloat32(toFloat32(r.toDouble()) + addition)),
      g: roundClamp(toFloat32(toFloat32(g.toDouble()) + addition)),
      b: roundClamp(toFloat32(toFloat32(b.toDouble()) + addition)),
    );
  };
}

/// Creates a [PixelMapper] from an [OrderedDitherMatrix].
///
/// Cache and reuse the returned mapper. See [bayer] for the meaning of
/// [strength].
PixelMapper pixelMapperFromMatrix(
  OrderedDitherMatrix orderedMatrix,
  double strength,
) {
  final matrix = orderedMatrix.matrix;
  if (matrix.isEmpty || matrix.first.isEmpty) {
    throw ArgumentError('An ordered dither matrix must not be empty.');
  }
  if (orderedMatrix.max == 0) {
    throw ArgumentError('An ordered dither matrix max must not be zero.');
  }

  final yDim = matrix.length;
  final xDim = matrix.first.length;
  if (matrix.any((row) => row.length != xDim)) {
    throw ArgumentError('An ordered dither matrix must be rectangular.');
  }

  final scale = toFloat32(65535.0 * toFloat32(strength));
  final additions = List.generate(
    yDim,
    (row) => List.generate(
      xDim,
      (column) =>
          _thresholdToAddition(scale, matrix[row][column], orderedMatrix.max),
    ),
  );

  return (xx, yy, r, g, b) {
    final addition = additions[yy % yDim][xx % xDim];
    return (
      r: roundClamp(toFloat32(toFloat32(r.toDouble()) + addition)),
      g: roundClamp(toFloat32(toFloat32(g.toDouble()) + addition)),
      b: roundClamp(toFloat32(toFloat32(b.toDouble()) + addition)),
    );
  };
}
