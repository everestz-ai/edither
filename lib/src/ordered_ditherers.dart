/// A matrix used for ordered dithering.
///
/// [max] is the divisor applied to every matrix value. It is usually the
/// product of the matrix dimensions, or one greater than the greatest value.
class OrderedDitherMatrix {
  /// Creates an ordered dither matrix from threshold [matrix] values and
  /// their divisor [max].
  const OrderedDitherMatrix({required this.matrix, required this.max});

  /// Threshold values, one list per matrix row.
  final List<List<int>> matrix;

  /// The divisor applied to every matrix value.
  final int max;
}

/// A 4x4 clustered-dot matrix.
///
/// Source: http://caca.zoy.org/study/part2.html
const OrderedDitherMatrix clusteredDot4x4 = OrderedDitherMatrix(
  matrix: [
    [12, 5, 6, 13],
    [4, 0, 1, 7],
    [11, 3, 2, 8],
    [15, 10, 9, 14],
  ],
  max: 16,
);

/// An 8x8 diagonal clustered-dot matrix.
///
/// Source: http://caca.zoy.org/study/part2.html
const OrderedDitherMatrix clusteredDotDiagonal8x8 = OrderedDitherMatrix(
  matrix: [
    [24, 10, 12, 26, 35, 47, 49, 37],
    [8, 0, 2, 14, 45, 59, 61, 51],
    [22, 6, 4, 16, 43, 57, 63, 53],
    [30, 20, 18, 28, 33, 41, 55, 39],
    [34, 46, 48, 36, 25, 11, 13, 27],
    [44, 58, 60, 50, 9, 1, 3, 15],
    [42, 56, 62, 52, 23, 7, 5, 17],
    [32, 40, 54, 38, 31, 21, 19, 29],
  ],
  max: 64,
);

/// A matrix that creates vertical line artifacts.
///
/// Source: http://caca.zoy.org/study/part2.html
const OrderedDitherMatrix vertical5x3 = OrderedDitherMatrix(
  matrix: [
    [9, 3, 0, 6, 12],
    [10, 4, 1, 7, 13],
    [11, 5, 2, 8, 14],
  ],
  max: 15,
);

/// A rotated version of [vertical5x3].
const OrderedDitherMatrix horizontal3x5 = OrderedDitherMatrix(
  matrix: [
    [9, 10, 11],
    [3, 4, 5],
    [0, 1, 2],
    [6, 7, 8],
    [12, 13, 14],
  ],
  max: 15,
);

/// A 6x6 diagonal clustered-dot matrix representing 19 levels of gray.
///
/// Source: Digital Halftoning by Robert Ulichney, Figure 5.4.
const OrderedDitherMatrix clusteredDotDiagonal6x6 = OrderedDitherMatrix(
  matrix: [
    [8, 6, 7, 9, 11, 10],
    [5, 0, 1, 12, 17, 16],
    [4, 3, 2, 13, 14, 15],
    [9, 11, 10, 8, 6, 8],
    [12, 17, 16, 5, 0, 1],
    [13, 14, 15, 4, 3, 2],
  ],
  max: 18,
);

/// An 8x8 diagonal clustered-dot matrix representing 33 levels of gray.
///
/// Source: Digital Halftoning by Robert Ulichney, Figure 5.4.
const OrderedDitherMatrix clusteredDotDiagonal8x82 = OrderedDitherMatrix(
  matrix: [
    [13, 11, 12, 15, 18, 20, 19, 16],
    [4, 3, 2, 9, 27, 28, 29, 22],
    [5, 0, 1, 10, 26, 31, 30, 21],
    [8, 6, 7, 14, 23, 25, 24, 17],
    [18, 20, 19, 16, 13, 11, 12, 15],
    [27, 28, 29, 22, 4, 3, 2, 9],
    [26, 31, 30, 21, 5, 0, 1, 10],
    [23, 25, 24, 17, 8, 6, 7, 14],
  ],
  max: 32,
);

/// A 16x16 diagonal clustered-dot matrix representing 129 levels of gray.
///
/// Source: Digital Halftoning by Robert Ulichney, Figure 5.4.
const OrderedDitherMatrix clusteredDotDiagonal16x16 = OrderedDitherMatrix(
  matrix: [
    [63, 58, 50, 40, 41, 51, 59, 60, 64, 69, 77, 87, 86, 76, 68, 67],
    [57, 33, 27, 18, 19, 28, 34, 52, 70, 94, 100, 109, 108, 99, 93, 75],
    [49, 26, 13, 11, 12, 15, 29, 44, 78, 101, 114, 116, 115, 112, 98, 83],
    [39, 17, 4, 3, 2, 9, 20, 42, 87, 110, 123, 124, 125, 118, 107, 85],
    [38, 16, 5, 0, 1, 10, 21, 43, 89, 111, 122, 127, 126, 117, 106, 84],
    [48, 25, 8, 6, 7, 14, 30, 45, 79, 102, 119, 121, 120, 113, 97, 82],
    [56, 32, 24, 23, 22, 31, 35, 53, 71, 95, 103, 104, 105, 96, 92, 74],
    [62, 55, 47, 37, 36, 46, 54, 61, 65, 72, 80, 90, 91, 81, 73, 66],
    [64, 69, 77, 87, 86, 76, 68, 67, 63, 58, 50, 40, 41, 51, 59, 60],
    [70, 94, 100, 109, 108, 99, 93, 75, 57, 33, 27, 18, 19, 28, 34, 52],
    [78, 101, 114, 116, 115, 112, 98, 83, 49, 26, 13, 11, 12, 15, 29, 44],
    [87, 110, 123, 124, 125, 118, 107, 85, 39, 17, 4, 3, 2, 9, 20, 42],
    [89, 111, 122, 127, 126, 117, 106, 84, 38, 16, 5, 0, 1, 10, 21, 43],
    [79, 102, 119, 121, 120, 113, 97, 82, 48, 25, 8, 6, 7, 14, 30, 45],
    [71, 95, 103, 104, 105, 96, 92, 74, 56, 32, 24, 23, 22, 31, 35, 53],
    [65, 72, 80, 90, 91, 81, 73, 66, 62, 55, 47, 37, 36, 46, 54, 61],
  ],
  max: 128,
);

/// A 6x6 clustered-dot matrix representing 37 levels of gray.
///
/// Source: Digital Halftoning by Robert Ulichney, Figure 5.9.
const OrderedDitherMatrix clusteredDot6x6 = OrderedDitherMatrix(
  matrix: [
    [34, 29, 17, 21, 30, 35],
    [28, 14, 9, 16, 20, 31],
    [13, 8, 4, 5, 15, 19],
    [12, 3, 0, 1, 10, 18],
    [27, 7, 2, 6, 23, 24],
    [33, 26, 11, 22, 25, 32],
  ],
  max: 36,
);

/// A 5x5 spiral clustered-dot matrix representing 26 levels of gray.
///
/// Source: Digital Halftoning by Robert Ulichney, Figure 5.13.
const OrderedDitherMatrix clusteredDotSpiral5x5 = OrderedDitherMatrix(
  matrix: [
    [20, 21, 22, 23, 24],
    [19, 6, 7, 8, 9],
    [18, 5, 0, 1, 10],
    [17, 4, 3, 2, 11],
    [16, 15, 14, 13, 12],
  ],
  max: 25,
);

/// A 6x6 matrix that clusters pixels about horizontal lines.
///
/// Source: Digital Halftoning by Robert Ulichney, Figure 5.13.
const OrderedDitherMatrix clusteredDotHorizontalLine = OrderedDitherMatrix(
  matrix: [
    [35, 33, 31, 30, 32, 34],
    [23, 21, 19, 18, 20, 22],
    [11, 9, 7, 6, 8, 10],
    [5, 3, 1, 0, 2, 4],
    [17, 15, 13, 12, 14, 16],
    [29, 27, 25, 24, 26, 28],
  ],
  max: 36,
);

/// A rotated version of [clusteredDotHorizontalLine].
const OrderedDitherMatrix clusteredDotVerticalLine = OrderedDitherMatrix(
  matrix: [
    [35, 23, 11, 5, 17, 29],
    [33, 21, 9, 3, 15, 27],
    [31, 19, 7, 1, 13, 25],
    [30, 18, 6, 0, 12, 24],
    [32, 20, 8, 2, 14, 26],
    [34, 22, 10, 4, 16, 28],
  ],
  max: 36,
);

/// An 8x8 clustered-dot matrix representing 65 gray levels.
///
/// Source: Modern Digital Halftoning, Second Edition, Figure 1.5.
const OrderedDitherMatrix clusteredDot8x8 = OrderedDitherMatrix(
  matrix: [
    [3, 9, 17, 27, 25, 15, 7, 1],
    [11, 29, 38, 46, 44, 36, 23, 5],
    [19, 40, 52, 58, 56, 50, 34, 13],
    [31, 48, 60, 63, 62, 54, 42, 21],
    [30, 47, 59, 63, 61, 53, 41, 20],
    [18, 39, 51, 57, 55, 49, 33, 12],
    [10, 28, 37, 45, 43, 35, 22, 4],
    [2, 8, 16, 26, 24, 14, 6, 0],
  ],
  max: 64,
);

/// A 6x6 central-white-point clustered-dot matrix.
///
/// Source: https://archive.is/71e9G
const OrderedDitherMatrix clusteredDot6x62 = OrderedDitherMatrix(
  matrix: [
    [34, 25, 21, 17, 29, 33],
    [30, 13, 9, 5, 12, 24],
    [18, 6, 1, 0, 8, 20],
    [22, 10, 2, 3, 4, 16],
    [26, 14, 7, 11, 15, 28],
    [35, 31, 19, 23, 27, 32],
  ],
  max: 36,
);

/// A 6x6 balanced-centered-point clustered-dot matrix.
///
/// Source: https://archive.is/71e9G
const OrderedDitherMatrix clusteredDot6x63 = OrderedDitherMatrix(
  matrix: [
    [30, 22, 16, 21, 33, 35],
    [24, 11, 7, 9, 26, 28],
    [13, 5, 0, 2, 14, 19],
    [15, 3, 1, 4, 12, 18],
    [27, 8, 6, 10, 25, 29],
    [32, 20, 17, 23, 31, 34],
  ],
  max: 36,
);

/// An 8x8 diagonal matrix with balanced centered points.
///
/// Source: https://archive.is/71e9G
const OrderedDitherMatrix clusteredDotDiagonal8x83 = OrderedDitherMatrix(
  matrix: [
    [13, 9, 5, 12, 18, 22, 26, 19],
    [6, 1, 0, 8, 25, 30, 31, 23],
    [10, 2, 3, 4, 21, 29, 28, 27],
    [14, 7, 11, 15, 17, 24, 20, 16],
    [18, 22, 26, 19, 13, 9, 5, 12],
    [25, 30, 31, 23, 6, 1, 0, 8],
    [21, 29, 28, 27, 10, 2, 3, 4],
    [17, 24, 20, 16, 14, 7, 11, 15],
  ],
  max: 32,
);
