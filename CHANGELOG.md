## 0.1.0 - 2026-12-13

* Renamed `dither` → `edither` (the `dither` name is taken on pub.dev) and
  made the first public release under the new name.
* Requires Dart `^3.7.0` (previously pinned to a dev SDK).
* Upstream golden-fixture parity tests (`test/upstream_test.dart`) now
  skip cleanly when the golden PNGs under `test/fixtures/` are absent.
* Added the `edither` command-line executable.
