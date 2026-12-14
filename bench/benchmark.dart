/// Benchmark harness for edither.
///
/// Times Floyd-Steinberg, Atkinson and Bayer 8x8 dithering at palette
/// sizes 2, 16 and 256 on `test/ev.jpg` (1001x683), and records a checksum
/// of every result so optimizations can be verified pixel-identical.
///
/// Run from the package root:
///
/// ```bash
/// dart run bench/benchmark.dart               # time + print checksums
/// dart run bench/benchmark.dart --iterations 5
/// dart run bench/benchmark.dart --write-baseline bench/baseline.txt
/// dart run bench/benchmark.dart --check-baseline bench/baseline.txt
/// ```
///
/// `--check-baseline` exits non-zero if any result differs from the
/// recorded baseline. Capture a baseline before changing the library, then
/// re-check after the change.
library;

import 'dart:io';

import 'package:edither/edither.dart' as edither;
import 'package:image/image.dart' as img;

const _palette2 = <(int, int, int)>[(0, 0, 0), (255, 255, 255)];

const _palette16 = <(int, int, int)>[
  (0, 0, 0),
  (255, 255, 255),
  (255, 0, 0),
  (0, 255, 0),
  (0, 0, 255),
  (255, 255, 0),
  (0, 255, 255),
  (255, 0, 255),
  (255, 128, 0),
  (128, 0, 255),
  (255, 128, 128),
  (128, 128, 128),
  (64, 64, 64),
  (128, 64, 0),
  (0, 0, 128),
  (0, 128, 0),
];

/// A 256-color stress palette: the 6x6x6 web-safe cube plus 40 grays.
List<(int, int, int)> _palette256() {
  const levels = [0, 51, 102, 153, 204, 255];
  return [
    for (final r in levels)
      for (final g in levels)
        for (final b in levels) (r, g, b),
    for (var i = 0; i < 40; i++)
      ((i * 255) ~/ 39, (i * 255) ~/ 39, (i * 255) ~/ 39),
  ];
}

List<img.Color> _colors(List<(int, int, int)> rgb) => [
  for (final (r, g, b) in rgb) edither.ColorRgb8(r, g, b),
];

/// FNV-1a (64-bit) over [bytes]; used only to detect output changes.
int _checksum(List<int> bytes) {
  // Assembled from 32-bit halves so no literal exceeds 2^53 (the wrapped
  // VM int is the intended 64-bit FNV offset basis bit pattern).
  var hash = (0xcbf29ce4 << 32) | 0x84222325;
  for (final byte in bytes) {
    hash ^= byte;
    hash *= 0x100000001b3;
  }
  return hash;
}

String _hex64(int value) {
  final high = (value >> 32) & 0xffffffff;
  final low = value & 0xffffffff;
  return '${high.toRadixString(16).padLeft(8, '0')}'
      '${low.toRadixString(16).padLeft(8, '0')}';
}

String _resultDigest(img.Image image) {
  final bytes = image.toUint8List();
  return '${image.width}x${image.height} ch=${image.numChannels} '
      'fmt=${image.format.name} bytes=${bytes.length} '
      'fnv=${_hex64(_checksum(bytes))}';
}

File _evSource() {
  final fromCwd = File('test/ev.jpg');
  if (fromCwd.existsSync()) return fromCwd;
  final scriptDir = File.fromUri(Platform.script).parent;
  final fromScript = File('${scriptDir.parent.path}/test/ev.jpg');
  if (fromScript.existsSync()) return fromScript;
  stderr.writeln('bench: test/ev.jpg not found (run from the package root)');
  exit(2);
}

void _usage() {
  stderr.writeln(
    'usage: dart run bench/benchmark.dart '
    '[--iterations N] [--warmup N] '
    '[--write-baseline FILE | --check-baseline FILE]',
  );
}

void main(List<String> args) {
  var iterations = 3;
  var warmup = 1;
  String? writeBaseline;
  String? checkBaseline;

  for (var i = 0; i < args.length; i++) {
    final arg = args[i];
    String value() {
      if (i + 1 >= args.length) {
        _usage();
        exit(2);
      }
      return args[++i];
    }

    if (arg == '--iterations') {
      iterations = int.tryParse(value()) ?? -1;
    } else if (arg == '--warmup') {
      warmup = int.tryParse(value()) ?? -1;
    } else if (arg == '--write-baseline') {
      writeBaseline = value();
    } else if (arg == '--check-baseline') {
      checkBaseline = value();
    } else {
      _usage();
      exit(2);
    }
    if (iterations < 1 || warmup < 0) {
      _usage();
      exit(2);
    }
  }
  if (writeBaseline != null && checkBaseline != null) {
    _usage();
    exit(2);
  }

  final source = img.decodeJpg(_evSource().readAsBytesSync());
  if (source == null) {
    stderr.writeln('bench: could not decode test/ev.jpg');
    exit(2);
  }
  final megapixels = source.width * source.height / 1e6;

  final palettes = <String, List<(int, int, int)>>{
    'pal2': _palette2,
    'pal16': _palette16,
    'pal256': _palette256(),
  };

  edither.Ditherer makeDitherer(String algo, List<img.Color> palette) {
    final ditherer = edither.Ditherer(palette);
    return switch (algo) {
      'floyd-steinberg' =>
        ditherer
          ..matrix = edither.floydSteinberg
          ..serpentine = true,
      'atkinson' => ditherer..matrix = edither.atkinson,
      'bayer8' => ditherer..mapper = edither.bayer(8, 8, 1),
      _ => throw ArgumentError(algo),
    };
  }

  const algos = ['floyd-steinberg', 'atkinson', 'bayer8'];
  final digests = <String, String>{};

  stdout.writeln(
    'source: ${source.width}x${source.height} '
    '(${megapixels.toStringAsFixed(3)} MP), '
    'warmup=$warmup iterations=$iterations\n'
    '${'combo'.padRight(28)} ${'min ms'.padLeft(10)} '
    '${'mean ms'.padLeft(10)} ${'min ms/MPix'.padLeft(13)}',
  );

  for (final paletteEntry in palettes.entries) {
    final palette = _colors(paletteEntry.value);
    for (final algo in algos) {
      final ditherer = makeDitherer(algo, palette);
      final key = '${paletteEntry.key}/$algo';

      var result = ditherer.dither(source);
      digests[key] = _resultDigest(result);
      for (var i = 1; i < warmup; i++) {
        result = ditherer.dither(source);
      }

      final runs = <double>[];
      for (var i = 0; i < iterations; i++) {
        final stopwatch = Stopwatch()..start();
        result = ditherer.dither(source);
        stopwatch.stop();
        runs.add(stopwatch.elapsedMicroseconds / 1000);
        digests[key] = _resultDigest(result);
      }
      runs.sort();
      final minMs = runs.first;
      final meanMs = runs.reduce((a, b) => a + b) / runs.length;
      stdout.writeln(
        '${key.padRight(28)} ${minMs.toStringAsFixed(1).padLeft(10)} '
        '${meanMs.toStringAsFixed(1).padLeft(10)} '
        '${(minMs / megapixels).toStringAsFixed(1).padLeft(13)}',
      );
    }

    // Paletted output is part of the pixel-equality surface too: one
    // checksum-only run per palette (Floyd-Steinberg).
    final paletted = makeDitherer('floyd-steinberg', palette);
    digests['${paletteEntry.key}/floyd-steinberg-paletted'] = _resultDigest(
      paletted.ditherPaletted(source),
    );
  }

  final sortedKeys = digests.keys.toList()..sort();
  final baselineText = [for (final key in sortedKeys) '$key=${digests[key]}']
      .join('\n');

  if (writeBaseline != null) {
    File(writeBaseline)
      ..parent.createSync(recursive: true)
      ..writeAsStringSync('$baselineText\n');
    stdout.writeln('wrote baseline to $writeBaseline');
  }

  if (checkBaseline != null) {
    final expected = <String, String>{};
    for (final line in File(checkBaseline).readAsLinesSync()) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) continue;
      final split = trimmed.indexOf('=');
      expected[trimmed.substring(0, split)] = trimmed.substring(split + 1);
    }
    var mismatches = 0;
    for (final key in sortedKeys) {
      final want = expected[key];
      if (want != digests[key]) {
        mismatches++;
        stdout.writeln(
          'MISMATCH $key\n  expected: $want\n  actual:   ${digests[key]}',
        );
      }
    }
    for (final key in expected.keys) {
      if (!digests.containsKey(key)) {
        mismatches++;
        stdout.writeln('MISSING $key (in baseline, not produced now)');
      }
    }
    if (mismatches > 0) {
      stderr.writeln('bench: $mismatches result(s) differ from $checkBaseline');
      exit(1);
    }
    stdout.writeln(
      'baseline check passed: ${sortedKeys.length} results identical',
    );
  } else {
    stdout.writeln('\ndigests:\n$baselineText');
  }
}
