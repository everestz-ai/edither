import 'dart:typed_data';

final Float32List _float32 = Float32List(1);

/// Rounds [value] to the nearest IEEE-754 32-bit floating point value.
double toFloat32(double value) {
  _float32[0] = value;
  return _float32[0];
}
