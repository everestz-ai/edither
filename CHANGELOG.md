## 0.1.1 - 2026-12-14

* Performance: sRGB linearization now uses lookup tables (256 entries for
  8-bit channels, lazily built 65536 entries for 16-bit) instead of calling
  `pow` per channel per pixel. Source pixels and output pixels use flat
  typed buffers for uint8/uint16 RGB/RGBA images; the generic `getPixel`
  path is retained for 1/2-channel, paletted, and other formats. Output is
  pixel-identical for all existing inputs (see `bench/benchmark.dart`).
* `ditherPaletted` now records palette indices during dithering instead of
  re-reading the RGBA result through a string-keyed map; output unchanged.
* Restored the `edither` command-line executable (`bin/edither.dart`):
  Floyd-Steinberg (serpentine) to black-and-white, PNG output. Exit codes
  64 (usage), 65 (undecodable input), 74 (output could not be written).
* Requires Dart `^3.14.0`.
* Added `bench/benchmark.dart`: 2/16/256-color palettes x
  Floyd-Steinberg/Atkinson/Bayer on `test/ev.jpg`, with baseline checksum
  recording/checking.

## 0.1.0 - 2026-12-13

* Renamed `dither` → `edither` (the `dither` name is taken on pub.dev) and
  made the first public release under the new name.
* Requires Dart `^3.7.0` (previously pinned to a dev SDK).
* Upstream golden-fixture parity tests (`test/upstream_test.dart`) now
  skip cleanly when the golden PNGs under `test/fixtures/` are absent.
* Added the `edither` command-line executable.
