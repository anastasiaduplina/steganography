import 'package:flutter/services.dart';

import '../data/crypto/crypto_service.dart';
import '../data/payload_format.dart';
import '../data/platform/steganography_method_channel.dart';
import '../../../public/model/image_format.dart';
import '../../../public/model/steganography_cipher.dart';
import '../../../public/model/steganography_method.dart';

class SteganographyEngine {
  const SteganographyEngine();

  static const _native = MethodChannelSteganography();

  Future<Uint8List> embed({
    required Uint8List imageBytes,
    required Uint8List data,
    required Uint8List key,
    required SteganographyMethod method,
    SteganographyCipher cipher = SteganographyCipher.aes256Gcm,
  }) async {
    if (method != SteganographyMethod.telegramRobust2 &&
        !isSupportedCarrierImage(imageBytes)) {
      throw ArgumentError.value(
        imageBytes.length,
        'imageBytes',
        'Not a PNG or JPEG (invalid signature)',
      );
    }
    final encrypted = await SteganographyCrypto.encrypt(
      data,
      keyBytes: key,
      cipher: cipher,
    );
    final payload = switch (method) {
      SteganographyMethod.telegramRobust2 => StegoPayload.packRobust(
          encrypted,
          keyBytes: key,
          repetition: 5,
        ),
      SteganographyMethod.dct => StegoPayload.packRobust(
          encrypted,
          keyBytes: key,
          repetition: 5,
        ),
      SteganographyMethod.dctResidualModulation => StegoPayload.packDrm(
          encrypted,
        ),
      _ => StegoPayload.pack(encrypted),
    };
    try {
      return await _native.embedPng(
        pngBytes: imageBytes,
        payload: payload,
        method: steganographyMethodToInt(method),
      );
    } on PlatformException catch (e) {
      throw _mapPlatform(e);
    }
  }

  Future<Uint8List> extract({
    required Uint8List imageBytes,
    required Uint8List key,
    required SteganographyMethod method,
  }) async {
    if (method != SteganographyMethod.telegramRobust2 &&
        !isSupportedCarrierImage(imageBytes)) {
      throw ArgumentError.value(
        imageBytes.length,
        'imageBytes',
        'Not a PNG or JPEG (invalid signature)',
      );
    }
    Uint8List? packed;
    try {
      packed = await _native.extractPng(
        pngBytes: imageBytes,
        method: steganographyMethodToInt(method),
      );
    } on PlatformException catch (e) {
      throw _mapPlatform(e);
    }
    if (packed == null) {
      throw StateError('No steganographic payload found');
    }
    final encrypted = switch (method) {
      SteganographyMethod.telegramRobust2 => StegoPayload.tryUnpackRobust(
          packed,
          keyBytes: key,
        ),
      SteganographyMethod.dct => StegoPayload.tryUnpackRobust(
          packed,
          keyBytes: key,
        ),
      SteganographyMethod.dctResidualModulation => StegoPayload.tryUnpackDrm(
          packed,
        ),
      _ => StegoPayload.tryUnpack(packed),
    };
    if (encrypted == null) {
      throw StateError('Invalid payload header');
    }
    try {
      return await SteganographyCrypto.decrypt(encrypted, keyBytes: key);
    } catch (e) {
      final macLike = e.toString().contains('MAC') ||
          e.toString().contains('authentication') ||
          e.toString().contains('SecretBoxAuthentication');
      if (macLike) {
        throw StateError(
          'AES-GCM MAC mismatch: wrong key or payload corrupted after recompression. '
          'Use SteganographyMethod.telegramRobust2 for lossy channels.',
        );
      }
      throw StateError('Decryption failed: $e');
    }
  }

  Never _mapPlatform(PlatformException e) {
    final c = e.code;
    final m = e.message ?? e.code;
    if (c == 'CAPACITY_EXCEEDED') throw StateError(m);
    if (c == 'INVALID_PNG') throw ArgumentError(m);
    if (c == 'IMAGE_TOO_SMALL') throw StateError(m);
    throw StateError('Platform error: $m');
  }
}
