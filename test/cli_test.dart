import 'dart:io';

import 'package:image/image.dart' as img;
import 'package:test/test.dart';

void main() {
  group('edither CLI', () {
    late Directory temp;

    setUp(() {
      temp = Directory.systemTemp.createTempSync('edither_cli_');
    });

    tearDown(() {
      temp.deleteSync(recursive: true);
    });

    Future<ProcessResult> runCli(List<String> args) => Process.run(
      Platform.resolvedExecutable,
      ['bin/edither.dart', ...args],
    );

    test('exits 64 on usage error', () async {
      final result = await runCli([]);
      expect(result.exitCode, 64);
      expect(result.stderr.toString(), contains('usage: edither'));
    });

    test('exits 65 on undecodable input', () async {
      final input = File('${temp.path}/not-an-image.png')
        ..writeAsStringSync('this is not an image');
      final result = await runCli([input.path, '${temp.path}/out.png']);
      expect(result.exitCode, 65);
    });

    test('dithers a small image to a black-and-white PNG', () async {
      final image = img.Image(width: 4, height: 1)
        ..setPixelRgb(0, 0, 0, 0, 0)
        ..setPixelRgb(1, 0, 85, 85, 85)
        ..setPixelRgb(2, 0, 170, 170, 170)
        ..setPixelRgb(3, 0, 255, 255, 255);
      final input = File('${temp.path}/in.png')
        ..writeAsBytesSync(img.encodePng(image));
      final outputPath = '${temp.path}/out.png';

      final result = await runCli([input.path, outputPath]);

      expect(result.exitCode, 0, reason: result.stderr.toString());
      final output = img.decodePng(File(outputPath).readAsBytesSync())!;
      expect((output.width, output.height), (4, 1));
      for (var x = 0; x < output.width; x++) {
        final pixel = output.getPixel(x, 0);
        expect(pixel.r, pixel.g);
        expect(pixel.g, pixel.b);
        expect(pixel.r == 0 || pixel.r == 255, isTrue);
        expect(pixel.a, 255);
      }
    });
  });
}
