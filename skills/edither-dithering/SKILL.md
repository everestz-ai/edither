---
name: edither-dithering
description: >-
  Dither images to a fixed palette with the edither Dart package:
  Ditherer, error-diffusion matrices (Floyd-Steinberg, Atkinson,
  Sierra, and others), ordered Bayer/clustered-dot and noise
  mappers, and the edither CLI. Use when adding, fixing, or
  choosing a dithering algorithm or palette in Dart code.
---

# edither — Skills Guide

Guide for coding agents integrating or maintaining `edither`.

## Purpose

Fast, correct image dithering for Dart (pure Dart, on top of
`package:image`). Colors are linearized from sRGB and compared with
luminance-weighted distance in linear RGB before mapping to a fixed
palette — this is what makes the output "correct" vs naive implementations.

## Requirements

- Dart `^3.14.0`.
- Runtime dep: `image: ^4.13.1` (also re-exported by
  `package:edither/edither.dart` — see below).

## Installation

```yaml
dependencies:
  edither: ^0.1.1
```

```dart
import 'package:edither/edither.dart';
import 'package:image/image.dart' as img;
```

## Core API — `Ditherer`

```dart
final ditherer = Ditherer([
  ColorRgb8(0, 0, 0),
  ColorRgb8(255, 255, 255),
])
  ..matrix = floydSteinberg
  ..serpentine = true;

final result = ditherer.dither(source); // new image; source unchanged
```

Contract (enforced at runtime):

- Palette: non-empty (`ArgumentError` otherwise), copied at construction.
  Colors should be opaque. Mutating the passed list afterwards has no
  effect; read it back with `getPalette()` (also a copy).
- **Exactly one** of `matrix` or `mapper` must be set before calling
  `dither*` — otherwise `StateError`. Setting both is also an error.
- A `Ditherer` is reusable across images; it holds no per-image state.
- `dither(source)` → new RGBA image, source never modified. Alpha is
  preserved; RGB of fully transparent pixels is not dithered.
- `ditherCopy(source)` — equivalent alias kept for Go-library parity.
- `ditherPaletted(source)` — palette-indexed output image; palette ≤ 256
  colors (`StateError` above that), alpha not represented.

## Algorithms

Error diffusion — set `matrix` to one of the exported
`ErrorDiffusionMatrix` finals: `simple2d`, `floydSteinberg`,
`falseFloydSteinberg`, `jarvisJudiceNinke`, `atkinson`, `stucki`,
`burkes`, `sierra` (= `sierra3`), `twoRowSierra` (= `sierra2`),
`sierraLite` (= `sierra24A`), `stevenPigeon`.
`serpentine = true` alternates scan direction per row (fewer line
artifacts; ignored when `mapper` is used).

Ordered / mapper-based — set `mapper` instead:

- `bayer(x, y, strength)` — Bayer matrix mapper. Dimensions must be
  powers of two, or 3x3 / 5x3 / 3x5; `strength` normally in [-1, 1].
- `pixelMapperFromMatrix(orderedMatrix, strength)` — from `OrderedDitherMatrix`
  presets (clustered-dot variants, `horizontal3x5`, `vertical5x3`,
  horizontal/vertical-line matrices) or custom matrices.
- `bayerMatrix(x, y)` — raw Bayer matrix generation.
- `randomNoiseGrayscale(...)` / `randomNoiseRgb(...)` — noise mappers.

**Cache and reuse mapper instances** returned by `bayer`,
`pixelMapperFromMatrix`, and the noise factories — create once per
`Ditherer`, don't rebuild per image.

Re-exports: `package:edither/edither.dart` also exports `Color`, `ColorRgb8`,
`ColorRgba8`, `ColorUint8`, `ColorUint16`, `Image` from `package:image`,
plus color-space helpers (`linearize`, `toLinearRgb`, `toSrgb16`, …) and
`sameColor` / `samePalette`.

## CLI

`bin/edither.dart` ships as the `edither` executable: dithers an image to
black/white with Floyd–Steinberg (serpentine) and writes a PNG:

```bash
dart run edither <input> <output.png>   # from this package
dart pub global run edither:edither <input> <output.png>  # once published
```

Exit codes: 64 usage error, 65 undecodable input, 74 output could not be
written.

## Example in this repo

`example/example.dart` — builds a 128×128 gradient and writes
`floyd_steinberg.png`, `atkinson.png`, `bayer8.png` to the current
directory:

```bash
dart run example/example.dart
```

## Testing gotcha

`test/upstream_test.dart` is a golden-parity suite against the Go library
it ports. Its PNG fixtures under `test/fixtures/` are **not included** in
this source distribution, so the suite skips cleanly when
`test/fixtures/gradient.png` is absent (it loads once fixtures are added).
If you add fixtures, every `edm_*.png` expected output must match
pixel-for-pixel or the test reports mismatch counts.

## Verify

```bash
dart pub get
dart format .
dart analyze
dart test
```
