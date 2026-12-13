/// A fast, correct image dithering library.
///
/// The library linearizes sRGB before dithering and compares colors using
/// luminance-weighted distance in linear RGB space.
library;

export 'package:image/image.dart'
    show Color, ColorRgb8, ColorRgba8, ColorUint16, ColorUint8, Image;

export 'src/color_spaces.dart'
    show
        alphaTo16,
        channel16Max,
        channel8To16,
        channelTo16,
        linearize,
        linearize255To65535,
        linearize65535,
        roundToEven,
        toLinearRgb,
        toSrgb16;
export 'src/ditherer.dart' show Ditherer, sameColor, samePalette;
export 'src/error_diffusers.dart';
export 'src/ordered_ditherers.dart';
export 'src/pixel_mappers.dart';
