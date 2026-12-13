import 'package:edither/src/float32.dart';

/// A matrix used for error-diffusion dithering.
///
/// Zero values represent pixels that have already been processed. The current
/// pixel is assumed to be the right-most zero value in the top row.
typedef ErrorDiffusionMatrix = List<List<double>>;

/// Helpers for [ErrorDiffusionMatrix] values.
extension ErrorDiffusionMatrixExtension on ErrorDiffusionMatrix {
  /// Returns the column of the current pixel in the top row.
  int get currentPixel {
    if (isEmpty || this[0].isEmpty) {
      throw StateError('An error-diffusion matrix must not be empty.');
    }
    final firstRow = this[0];
    for (var x = 0; x < firstRow.length; x++) {
      if (firstRow[x] != 0) {
        return x - 1;
      }
    }
    return firstRow.length ~/ 2;
  }

  /// Returns the offset from the current pixel for a matrix cell.
  (int x, int y) offset(int x, int y, int currentPixel) {
    return (x - currentPixel, y);
  }
}

/// Returns [matrix] scaled to the requested diffusion [strength].
///
/// A strength of 1 returns the original matrix. Values below 1 reduce noise
/// and increase contrast.
ErrorDiffusionMatrix errorDiffusionStrength(
  ErrorDiffusionMatrix matrix,
  double strength,
) {
  if (strength == 1) {
    return matrix;
  }
  final floatStrength = toFloat32(strength);
  return [
    for (final row in matrix)
      [for (final value in row) toFloat32(value * floatStrength)],
  ];
}

/// A simple 2D error-diffusion matrix spreading error across two rows.
final ErrorDiffusionMatrix simple2d = [
  [0, 0.5],
  [0.5, 0],
];

/// The Floyd–Steinberg error-diffusion matrix.
final ErrorDiffusionMatrix floydSteinberg = [
  [0, 0, 7.0 / 16],
  [3.0 / 16, 5.0 / 16, 1.0 / 16],
];

/// The false Floyd–Steinberg error-diffusion matrix.
final ErrorDiffusionMatrix falseFloydSteinberg = [
  [0, 3.0 / 8],
  [3.0 / 8, 2.0 / 8],
];

/// The Jarvis–Judice–Ninke error-diffusion matrix.
final ErrorDiffusionMatrix jarvisJudiceNinke = [
  [0, 0, 0, toFloat32(7.0 / 48), toFloat32(5.0 / 48)],
  [
    toFloat32(3.0 / 48),
    toFloat32(5.0 / 48),
    toFloat32(7.0 / 48),
    toFloat32(5.0 / 48),
    toFloat32(3.0 / 48),
  ],
  [
    toFloat32(1.0 / 48),
    toFloat32(3.0 / 48),
    toFloat32(5.0 / 48),
    toFloat32(3.0 / 48),
    toFloat32(1.0 / 48),
  ],
];

/// The Atkinson error-diffusion matrix, which diffuses only part of the
/// error for higher contrast.
final ErrorDiffusionMatrix atkinson = [
  [0, 0, 1.0 / 8, 1.0 / 8],
  [1.0 / 8, 1.0 / 8, 1.0 / 8, 0],
  [0, 1.0 / 8, 0, 0],
];

/// The Stucki error-diffusion matrix.
final ErrorDiffusionMatrix stucki = [
  [0, 0, 0, toFloat32(8.0 / 42), toFloat32(4.0 / 42)],
  [
    toFloat32(2.0 / 42),
    toFloat32(4.0 / 42),
    toFloat32(8.0 / 42),
    toFloat32(4.0 / 42),
    toFloat32(2.0 / 42),
  ],
  [
    toFloat32(1.0 / 42),
    toFloat32(2.0 / 42),
    toFloat32(4.0 / 42),
    toFloat32(2.0 / 42),
    toFloat32(1.0 / 42),
  ],
];

/// The Burkes error-diffusion matrix.
final ErrorDiffusionMatrix burkes = [
  [0, 0, 0, 8.0 / 32, 4.0 / 32],
  [2.0 / 32, 4.0 / 32, 8.0 / 32, 4.0 / 32, 2.0 / 32],
];

/// The Sierra three-row error-diffusion matrix.
final ErrorDiffusionMatrix sierra = [
  [0, 0, 0, 5.0 / 32, 3.0 / 32],
  [2.0 / 32, 4.0 / 32, 5.0 / 32, 4.0 / 32, 2.0 / 32],
  [0, 2.0 / 32, 3.0 / 32, 2.0 / 32, 0],
];

/// Sierra3 is another name for the original Sierra matrix.
final ErrorDiffusionMatrix sierra3 = sierra;

/// The two-row Sierra error-diffusion matrix.
final ErrorDiffusionMatrix twoRowSierra = [
  [0, 0, 0, 4.0 / 16, 3.0 / 16],
  [1.0 / 16, 2.0 / 16, 3.0 / 16, 2.0 / 16, 1.0 / 16],
];

/// Sierra2 is another name for [twoRowSierra].
final ErrorDiffusionMatrix sierra2 = twoRowSierra;

/// The Sierra Lite error-diffusion matrix.
final ErrorDiffusionMatrix sierraLite = [
  [0, 0, 2.0 / 4],
  [1.0 / 4, 1.0 / 4, 0],
];

/// Sierra2-4A is another name for [sierraLite].
final ErrorDiffusionMatrix sierra24A = sierraLite;

/// An error-diffusion matrix developed by Steven Pigeon.
///
/// Source: https://hbfs.wordpress.com/2013/12/31/dithering/
final ErrorDiffusionMatrix stevenPigeon = [
  [0, 0, 0, toFloat32(2.0 / 14), toFloat32(1.0 / 14)],
  [0, toFloat32(2.0 / 14), toFloat32(2.0 / 14), toFloat32(2.0 / 14), 0],
  [toFloat32(1.0 / 14), 0, toFloat32(1.0 / 14), 0, toFloat32(1.0 / 14)],
];
