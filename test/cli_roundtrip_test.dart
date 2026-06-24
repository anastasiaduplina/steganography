import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:steganography/cli/cli_engine.dart';
import 'package:steganography/cli/jpeg_stego_native.dart';
import 'package:steganography/cli/key_parser.dart';
import 'package:steganography/public/model/steganography_method.dart';

void main() {
  final key = parseSteganographyKey(
    '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
  );
  const engine = CliSteganographyEngine();

  test('CLI LSB roundtrip on synthetic PNG', () async {
    final carrier = _pngCarrier(64, 64);
    const message = 'hello from terminal';

    final stego = await engine.encrypt(
      imageBytes: carrier,
      text: message,
      key: key,
    );
    final recovered = await engine.decrypt(imageBytes: stego, key: key);

    expect(recovered, message);
  });

  test('CLI DCT roundtrip when native lib is built', () async {
    if (!JpegStegoNative.isAvailable) return;

    final carrier = _pngCarrier(1024, 1024);
    const message = 'dct cli';

    final stego = await engine.encrypt(
      imageBytes: carrier,
      text: message,
      key: key,
      method: SteganographyMethod.dct,
    );
    expect(stego[0], 0xFF);
    expect(stego[1], 0xD8);

    final recovered = await engine.decrypt(
      imageBytes: stego,
      key: key,
      method: SteganographyMethod.dct,
    );
    expect(recovered, message);
  }, skip: JpegStegoNative.isAvailable ? false : 'native lib not built');

  test('CLI TelegramRobust2 roundtrip when native lib is built', () async {
    if (!JpegStegoNative.isAvailable) return;

    final carrier = _pngCarrier(1024, 1024);
    const message = 'tg2';

    final stego = await engine.encrypt(
      imageBytes: carrier,
      text: message,
      key: key,
      method: SteganographyMethod.telegramRobust2,
    );

    final recovered = await engine.decrypt(
      imageBytes: stego,
      key: key,
      method: SteganographyMethod.telegramRobust2,
    );
    expect(recovered, message);
  }, skip: JpegStegoNative.isAvailable ? false : 'native lib not built');

  test('parseSteganographyKey accepts 32-char UTF-8 string', () {
    final parsed = parseSteganographyKey('12345678901234567890123456789012');
    expect(parsed.length, 32);
  });
}

Uint8List _pngCarrier(int w, int h) {
  final image = img.Image(width: w, height: h);
  img.fill(image, color: img.ColorRgb8(120, 80, 200));
  return Uint8List.fromList(img.encodePng(image));
}
