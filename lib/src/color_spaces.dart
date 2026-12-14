import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// The maximum value of a 16-bit color channel.
const int channel16Max = 65535;

/// Converts one non-linear sRGB channel in the range [0, 1] to linear RGB.
double linearize(double value) {
  if (value <= 0.04045) {
    return value / 12.92;
  }
  return math.pow((value + 0.055) / 1.055, 2.4).toDouble();
}

/// Rounds to the nearest integer, resolving halfway cases to the even integer.
int roundToEven(double value) {
  final lower = value.floor();
  final fraction = value - lower;
  if (fraction < 0.5) {
    return lower;
  }
  if (fraction > 0.5) {
    return lower + 1;
  }
  return lower.isEven ? lower : lower + 1;
}

int _linearize65535Raw(int value) {
  final normalized = value / channel16Max;
  return roundToEven(linearize(normalized) * channel16Max);
}

int _linearize255Raw(int value) {
  final normalized = value / 255.0;
  return roundToEven(linearize(normalized) * channel16Max);
}

/// Lookup table for [_linearize255Raw] over all 256 inputs. Built once,
/// lazily, through the raw formula above so results are bit-identical to
/// computing `pow` per call.
final Uint16List _linearize255Lut = Uint16List.fromList([
  for (var i = 0; i < 256; i++) _linearize255Raw(i),
]);

/// Lookup table for [_linearize65535Raw] over all 65536 inputs. Built once,
/// lazily on first 16-bit use, through the raw formula above.
final Uint16List _linearize65535Lut = Uint16List.fromList([
  for (var i = 0; i <= channel16Max; i++) _linearize65535Raw(i),
]);

/// Linearizes a 16-bit sRGB channel and returns a 16-bit linear channel.
int linearize65535(int value) {
  if (value >= 0 && value <= channel16Max) {
    return _linearize65535Lut[value];
  }
  return _linearize65535Raw(value);
}

/// Linearizes an 8-bit sRGB channel and returns a 16-bit linear channel.
int linearize255To65535(int value) {
  if (value >= 0 && value < 256) {
    return _linearize255Lut[value];
  }
  return _linearize255Raw(value);
}

/// Converts an 8-bit channel to a 16-bit channel.
int channel8To16(int value) => value * 257;

/// Converts a channel with an arbitrary maximum to a 16-bit channel.
int channelTo16(num value, num maxValue) {
  if (maxValue == 255) {
    return channel8To16(value.toInt());
  }
  if (maxValue == channel16Max) {
    return value.toInt();
  }
  if (maxValue == 0) {
    return 0;
  }
  return (value / maxValue * channel16Max).round();
}

/// Converts a color to 16-bit linear RGB, ignoring its alpha channel.
({int r, int g, int b}) toLinearRgb(img.Color color) {
  final maxValue = color.maxChannelValue;
  if (maxValue == 255) {
    return (
      r: linearize255To65535(color.r.toInt()),
      g: linearize255To65535(color.g.toInt()),
      b: linearize255To65535(color.b.toInt()),
    );
  }
  if (maxValue == channel16Max) {
    return (
      r: linearize65535(color.r.toInt()),
      g: linearize65535(color.g.toInt()),
      b: linearize65535(color.b.toInt()),
    );
  }
  return (
    r: roundToEven(linearize(color.rNormalized.toDouble()) * channel16Max),
    g: roundToEven(linearize(color.gNormalized.toDouble()) * channel16Max),
    b: roundToEven(linearize(color.bNormalized.toDouble()) * channel16Max),
  );
}

/// Converts a color to 16-bit non-linear sRGB, ignoring its alpha channel.
({int r, int g, int b}) toSrgb16(img.Color color) {
  final maxValue = color.maxChannelValue;
  return (
    r: channelTo16(color.r, maxValue),
    g: channelTo16(color.g, maxValue),
    b: channelTo16(color.b, maxValue),
  );
}

/// Returns the alpha channel of [color] as a 16-bit value.
int alphaTo16(img.Color color) => channelTo16(color.a, color.maxChannelValue);
