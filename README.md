# edither

A fast, correct image dithering library for Dart. It linearizes sRGB
before dithering and compares colors using luminance-weighted distance
in linear RGB space. It supports:

- Random noise in grayscale and RGB
- Ordered dithering with Bayer matrices and custom matrices
- Clustered-dot, horizontal-line, and vertical-line matrices
- Error diffusion: Simple 2D, Floyd-Steinberg, False Floyd-Steinberg,
  Jarvis-Judice-Ninke, Atkinson, Stucki, Burkes, Sierra variants, and
  Steven Pigeon
- Serpentine error diffusion and adjustable diffusion strength
- Alpha preservation

## Preview

The same source photograph dithered to a black-and-white palette:

| Floyd–Steinberg                                            | Atkinson                                            | Bayer 8×8                                       |
| :--------------------------------------------------------- | :-------------------------------------------------- | :---------------------------------------------- |
| ![Floyd–Steinberg](test/output/ev_floyd_steinberg.png)     | ![Atkinson](test/output/ev_atkinson.png)            | ![Bayer 8×8](test/output/ev_bayer8.png)         |

## Installation

```yaml
dependencies:
  edither: ^0.1.1
```

Requires Dart `^3.14.0`.

## Usage

```dart
import 'package:edither/edither.dart';
import 'package:image/image.dart' as img;

final source = img.decodeImage(imageBytes)!;

final ditherer = Ditherer([
  ColorRgb8(0, 0, 0),
  ColorRgb8(255, 255, 255),
])
  ..matrix = floydSteinberg
  ..serpentine = true;

final result = ditherer.dither(source);
final pngBytes = img.encodePng(result);
```

For ordered dithering, set `mapper` instead of `matrix`:

```dart
final ditherer = Ditherer(palette)..mapper = bayer(8, 8, 1.0);
```

Cache and reuse mappers returned by `bayer`, `pixelMapperFromMatrix`,
`randomNoiseGrayscale`, and `randomNoiseRgb`.

`dither` always returns a new image and leaves the source unchanged.
`ditherCopy` is provided as an equivalent API for parity with the Go library.
Use `ditherPaletted` when an image backed by the ditherer's palette is needed.

## Command line

The package ships an `edither` executable that dithers an image to
black-and-white with Floyd–Steinberg (serpentine) and writes a PNG:

```bash
dart pub global run edither:edither <input> <output.png>
```

Exit codes: 64 usage error, 65 undecodable input, 74 output could not be
written.

## Benchmarks

`bench/benchmark.dart` times Floyd–Steinberg, Atkinson, and Bayer 8×8 at
palette sizes 2, 16, and 256 on `test/ev.jpg`, and can record/check output
checksums to verify pixel-identical results after changes:

```bash
dart run bench/benchmark.dart --write-baseline bench/baseline.txt
dart run bench/benchmark.dart --check-baseline bench/baseline.txt
```

## Example

`example/example.dart` dithers a generated gradient with Floyd–Steinberg,
Atkinson, and Bayer ordered dithering, writing one PNG per algorithm:

```bash
dart run example/example.dart
```

## License

MIT. See [LICENSE](LICENSE).

