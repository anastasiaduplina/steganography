import 'dart:convert';
import 'dart:typed_data';

import '../internal/data/crypto/crypto_service.dart';
import '../internal/data/payload_format.dart';
import '../public/model/image_format.dart';
import '../public/model/steganography_cipher.dart';
import '../public/model/steganography_method.dart';
import 'jpeg_steganography.dart';
import 'jpeg_stego_native.dart';
import 'lsb_steganography.dart';

/// Desktop/terminal steganography without Flutter [MethodChannel].
///
/// - [SteganographyMethod.lsb] — pure Dart, PNG.
/// - [SteganographyMethod.dct] and [SteganographyMethod.telegramRobust2] —
///   native `libjpegstego` via FFI (`bash tool/build_native.sh`).
class CliSteganographyEngine {
  const CliSteganographyEngine();

  Future<Uint8List> encrypt({
    required Uint8List imageBytes,
    required String text,
    required Uint8List key,
    SteganographyMethod method = SteganographyMethod.lsb,
    SteganographyCipher cipher = SteganographyCipher.aes256Gcm,
  }) async {
    _ensureCliMethod(method);
    _validateCarrierForEncrypt(imageBytes, method);

    final encrypted = await SteganographyCrypto.encrypt(
      Uint8List.fromList(utf8.encode(text)),
      keyBytes: key,
      cipher: cipher,
    );
    final payload = _packPayload(encrypted, key: key, method: method);

    return switch (method) {
      SteganographyMethod.lsb => LsbSteganography.embedPng(imageBytes, payload),
      SteganographyMethod.dct => DctSteganography.embed(imageBytes, payload),
      SteganographyMethod.telegramRobust2 =>
        TelegramRobust2Steganography.embed(imageBytes, payload),
      SteganographyMethod.dctResidualModulation =>
        throw UnsupportedError(_drmUnsupportedMessage),
    };
  }

  Future<String> decrypt({
    required Uint8List imageBytes,
    required Uint8List key,
    SteganographyMethod method = SteganographyMethod.lsb,
  }) async {
    _ensureCliMethod(method);

    final packed = switch (method) {
      SteganographyMethod.lsb => LsbSteganography.extractPng(imageBytes),
      SteganographyMethod.dct => DctSteganography.extract(imageBytes),
      SteganographyMethod.telegramRobust2 =>
        TelegramRobust2Steganography.extract(imageBytes),
      SteganographyMethod.dctResidualModulation =>
        throw UnsupportedError(_drmUnsupportedMessage),
    };
    if (packed == null) {
      throw StateError('No steganographic payload found');
    }

    final encrypted = _unpackPayload(packed, key: key, method: method);
    if (encrypted == null) {
      throw StateError('Invalid payload header');
    }

    final clear = await SteganographyCrypto.decrypt(encrypted, keyBytes: key);
    return utf8.decode(clear);
  }

  static const _drmUnsupportedMessage =
      'dctResidualModulation is not available in the CLI yet.';

  void _ensureCliMethod(SteganographyMethod method) {
    if (method == SteganographyMethod.dctResidualModulation) {
      throw UnsupportedError(_drmUnsupportedMessage);
    }
    if (method == SteganographyMethod.dct ||
        method == SteganographyMethod.telegramRobust2) {
      if (!JpegStegoNative.isAvailable) {
        throw JpegStegoNativeException(
          'DCT methods require the native library. Run: bash tool/build_native.sh',
        );
      }
    }
  }

  void _validateCarrierForEncrypt(
      Uint8List imageBytes, SteganographyMethod method) {
    if (method == SteganographyMethod.lsb && !isPng(imageBytes)) {
      throw ArgumentError('LSB requires a PNG carrier image');
    }
    if (method == SteganographyMethod.dct &&
        !isPng(imageBytes) &&
        !isJpeg(imageBytes)) {
      throw ArgumentError('DCT requires a PNG or JPEG carrier image');
    }
  }

  Uint8List _packPayload(
    Uint8List encrypted, {
    required Uint8List key,
    required SteganographyMethod method,
  }) {
    return switch (method) {
      SteganographyMethod.lsb => StegoPayload.pack(encrypted),
      SteganographyMethod.telegramRobust2 ||
      SteganographyMethod.dct =>
        StegoPayload.packRobust(encrypted, keyBytes: key, repetition: 5),
      SteganographyMethod.dctResidualModulation =>
        StegoPayload.packDrm(encrypted),
    };
  }

  Uint8List? _unpackPayload(
    Uint8List packed, {
    required Uint8List key,
    required SteganographyMethod method,
  }) {
    return switch (method) {
      SteganographyMethod.lsb => StegoPayload.tryUnpack(packed),
      SteganographyMethod.telegramRobust2 ||
      SteganographyMethod.dct =>
        StegoPayload.tryUnpackRobust(packed, keyBytes: key),
      SteganographyMethod.dctResidualModulation =>
        StegoPayload.tryUnpackDrm(packed),
    };
  }
}
