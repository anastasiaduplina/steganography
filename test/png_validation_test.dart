import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:steganography/public/model/image_format.dart';

void main() {
  test('isJpeg recognizes common headers', () {
    expect(isJpeg(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0])), isTrue);
    expect(isJpeg(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE1])), isTrue);
    expect(isJpeg(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xDB])), isTrue);
  });

  test('isJpeg rejects too short and non-jpeg', () {
    expect(isJpeg(Uint8List.fromList([0xFF, 0xD8])), isFalse);
    expect(isJpeg(Uint8List.fromList([0x89, 0x50, 0x4E, 0x47])), isFalse);
  });

  test('isSupportedCarrierImage is PNG or JPEG', () {
    final png = Uint8List.fromList([
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
    ]);
    final jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]);
    expect(isSupportedCarrierImage(png), isTrue);
    expect(isSupportedCarrierImage(jpeg), isTrue);
    expect(isSupportedCarrierImage(Uint8List.fromList([1, 2, 3, 4])), isFalse);
  });
}
