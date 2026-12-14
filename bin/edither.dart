import 'dart:io';

import 'package:edither/edither.dart';
import 'package:image/image.dart' as img;

/// Dithers an image to black and white with Floyd-Steinberg error
/// diffusion (serpentine) and writes it as a PNG.
///
/// Usage: `edither <input> <output.png>`
///
/// Exit codes: 64 usage error, 65 undecodable input, 74 output could not
/// be written.
void main(List<String> args) {
  if (args.length != 2) {
    stderr.writeln('usage: edither <input> <output.png>');
    exitCode = 64;
    return;
  }
  final (inputPath, outputPath) = (args[0], args[1]);

  img.Image? source;
  try {
    source = img.decodeImage(File(inputPath).readAsBytesSync());
  } on FileSystemException {
    source = null;
  }
  if (source == null) {
    stderr.writeln('edither: could not decode input: $inputPath');
    exitCode = 65;
    return;
  }

  final result =
      (Ditherer([
              ColorRgb8(0, 0, 0),
              ColorRgb8(255, 255, 255),
            ])
            ..matrix = floydSteinberg
            ..serpentine = true)
          .dither(source);

  try {
    File(outputPath).writeAsBytesSync(img.encodePng(result));
  } on FileSystemException catch (error) {
    stderr.writeln('edither: could not write output: $outputPath ($error)');
    exitCode = 74;
  }
}
