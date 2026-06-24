import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Pure-Dart LSB embed/extract (matches native [LsbSteganography] on Android/iOS).
class LsbSteganography {
  LsbSteganography._();

  static Uint8List embedPng(Uint8List pngBytes, Uint8List data) {
    final image = img.decodeImage(pngBytes);
    if (image == null) {
      throw ArgumentError('INVALID_PNG');
    }

    final w = image.width;
    final h = image.height;
    final totalBits = data.length * 8;
    if (w == 0 || h == 0 || totalBits > w * h * 3) {
      throw StateError('CAPACITY_EXCEEDED');
    }

    var bitIndex = 0;
    outer:
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        if (bitIndex >= totalBits) break outer;
        final pixel = image.getPixel(x, y);
        var r = pixel.r.toInt();
        var g = pixel.g.toInt();
        var b = pixel.b.toInt();

        for (var ch = 0; ch < 3; ch++) {
          if (bitIndex >= totalBits) break;
          final bit =
              ((data[bitIndex ~/ 8] & 0xff) >> (7 - (bitIndex % 8))) & 1;
          switch (ch) {
            case 0:
              r = (r & 0xfe) | bit;
            case 1:
              g = (g & 0xfe) | bit;
            case 2:
              b = (b & 0xfe) | bit;
          }
          bitIndex++;
        }
        image.setPixelRgb(x, y, r, g, b);
      }
    }

    if (bitIndex < totalBits) {
      throw StateError('CAPACITY_EXCEEDED');
    }

    return Uint8List.fromList(img.encodePng(image));
  }

  static Uint8List? extractPng(Uint8List pngBytes) {
    final image = img.decodeImage(pngBytes);
    if (image == null) return null;

    final w = image.width;
    final h = image.height;
    final bits = <int>[];
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final pixel = image.getPixel(x, y);
        bits
          ..add(pixel.r.toInt() & 1)
          ..add(pixel.g.toInt() & 1)
          ..add(pixel.b.toInt() & 1);
      }
    }

    if (bits.length < 64) return null;
    final header = _bitsToBytes(bits, 0, 8);
    for (var i = 0; i < StegoPayloadMagic.stg1.length; i++) {
      if (header[i] != StegoPayloadMagic.stg1[i]) return null;
    }

    final len = ((header[4] & 0xff) << 24) |
        ((header[5] & 0xff) << 16) |
        ((header[6] & 0xff) << 8) |
        (header[7] & 0xff);
    if (len < 0 || 8 + len > 100000000) return null;

    final totalBytes = 8 + len;
    if (totalBytes * 8 > bits.length) return null;
    return _bitsToBytes(bits, 0, totalBytes);
  }

  static Uint8List _bitsToBytes(List<int> bits, int startBit, int byteCount) {
    final out = Uint8List(byteCount);
    for (var i = 0; i < byteCount; i++) {
      var value = 0;
      for (var j = 0; j < 8; j++) {
        value = (value << 1) | bits[startBit + i * 8 + j];
      }
      out[i] = value;
    }
    return out;
  }
}

/// STG1 magic bytes used by LSB extract (avoid importing full payload_format).
abstract final class StegoPayloadMagic {
  static const stg1 = [0x53, 0x54, 0x47, 0x31];
}
