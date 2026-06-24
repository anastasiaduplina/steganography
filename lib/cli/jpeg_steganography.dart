import 'dart:typed_data';

import '../public/model/image_format.dart';
import 'jpeg_preprocess.dart';
import 'jpeg_stego_native.dart';

/// DCT coefficient steganography via native libjpeg-turbo (matches mobile plugin).
class DctSteganography {
  DctSteganography._();

  static const _robustHeaderLen = 20;
  static final _magic = Uint8List.fromList([0x53, 0x54, 0x47, 0x32]);

  static final _native = JpegStegoNative.instance;

  static Uint8List embed(Uint8List imageBytes, Uint8List data) {
    if (data.length < _robustHeaderLen || !_matchesMagic(data, 0, _magic)) {
      throw ArgumentError('INVALID_PAYLOAD');
    }

    final jpegBytes = toJpegQ92(imageBytes);
    if (jpegBytes == null) {
      throw ArgumentError('INVALID_PNG');
    }

    final result = _native.dctEmbed(jpegBytes, data);
    if (result == null) {
      throw StateError('EMBED_FAILED');
    }
    return result;
  }

  static Uint8List? extract(Uint8List imageBytes) {
    if (!isJpeg(imageBytes)) return null;

    final header = _native.dctExtract(imageBytes, _robustHeaderLen);
    if (header == null || header.length < _robustHeaderLen) return null;
    if (!_matchesMagic(header, 0, _magic)) return null;

    final encodedLen = ((header[12] & 0xff) << 24) |
        ((header[13] & 0xff) << 16) |
        ((header[14] & 0xff) << 8) |
        (header[15] & 0xff);
    if (encodedLen < 0 || _robustHeaderLen + encodedLen > 1000000) {
      return null;
    }

    return _native.dctExtract(imageBytes, _robustHeaderLen + encodedLen);
  }

  static bool _matchesMagic(Uint8List data, int offset, Uint8List magic) {
    for (var i = 0; i < magic.length; i++) {
      if (data[offset + i] != magic[i]) return false;
    }
    return true;
  }
}

/// TelegramRobust2 DCT steganography (resize + JPEG Q80 + robust2 channel).
class TelegramRobust2Steganography {
  TelegramRobust2Steganography._();

  static final _magic = Uint8List.fromList([0x53, 0x54, 0x47, 0x32]);
  static final _native = JpegStegoNative.instance;

  static Uint8List embed(Uint8List imageBytes, Uint8List data) {
    if (data.length < 8 || !_matchesMagic(data, 0, _magic)) {
      throw ArgumentError('INVALID_PAYLOAD');
    }

    final jpegBytes = toJpegQ80(imageBytes);
    if (jpegBytes == null) {
      throw ArgumentError('INVALID_PNG');
    }

    final result = _native.robust2Embed(jpegBytes, data);
    if (result == null) {
      throw StateError('CAPACITY_EXCEEDED');
    }
    return result;
  }

  static Uint8List? extract(Uint8List imageBytes) {
    final jpegBytes = toJpegQ80(imageBytes);
    if (jpegBytes == null) return null;
    return _native.robust2Extract(jpegBytes);
  }

  static bool _matchesMagic(Uint8List data, int offset, Uint8List magic) {
    for (var i = 0; i < magic.length; i++) {
      if (data[offset + i] != magic[i]) return false;
    }
    return true;
  }
}
