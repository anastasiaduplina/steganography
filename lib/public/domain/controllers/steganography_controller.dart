import 'dart:convert';
import 'dart:typed_data';

import '../../../internal/domain/steganography_engine.dart';
import '../../model/steganography_cipher.dart';
import '../../model/steganography_method.dart';

/// Main API: encrypts UTF-8 text into an image and extracts it back.
///
/// Create once with a 32-byte [key], [method], and optional [cipher], then call
/// [encrypt] / [decrypt]. Call [dispose] when the key is no longer needed.
///
/// ```dart
/// final key = Uint8List.fromList(List.filled(32, 0x42));
/// final controller = SteganographyController(
///   key: key,
///   method: SteganographyMethod.lsb,
/// );
/// final stego = await controller.encrypt(
///   imageBytes: pngBytes,
///   text: 'secret',
/// );
/// final text = await controller.decrypt(imageBytes: stego);
/// controller.dispose();
/// ```
class SteganographyController {
  static const int _keyLength = 32;

  /// Symmetric key material (256-bit). Must be exactly 32 bytes.
  final Uint8List _key;

  /// Steganography algorithm used for embed and extract.
  final SteganographyMethod method;

  /// Cipher used to protect the payload before embedding.
  final SteganographyCipher cipher;

  final SteganographyEngine _engine;

  bool _disposed = false;

  /// Creates a controller.
  ///
  /// Throws [ArgumentError] if [key] is not exactly 32 bytes.
  SteganographyController({
    required Uint8List key,
    required this.method,
    this.cipher = SteganographyCipher.aes256Gcm,
  })  : _key = Uint8List.fromList(key),
        _engine = const SteganographyEngine() {
    if (key.length != _keyLength) {
      throw ArgumentError.value(
        key.length,
        'key.length',
        'Steganography requires a 32-byte key',
      );
    }
  }

  /// Encrypts [text] and embeds it into [imageBytes].
  ///
  /// Returns stego image bytes (PNG or JPEG, matching the carrier format).
  Future<Uint8List> encrypt({
    required Uint8List imageBytes,
    required String text,
  }) {
    _ensureActive();
    return _engine.embed(
      imageBytes: imageBytes,
      data: Uint8List.fromList(utf8.encode(text)),
      key: _key,
      method: method,
      cipher: cipher,
    );
  }

  /// Extracts and decrypts hidden data from [imageBytes] as UTF-8 text.
  ///
  /// [method] and [cipher] must match the values used when [encrypt] was called.
  Future<String> decrypt({
    required Uint8List imageBytes,
  }) async {
    _ensureActive();
    final bytes = await _engine.extract(
      imageBytes: imageBytes,
      key: _key,
      method: method,
    );
    return utf8.decode(bytes);
  }

  /// Zeroes the key in memory. Further calls throw [StateError].
  void dispose() {
    if (_disposed) return;
    _key.fillRange(0, _key.length, 0);
    _disposed = true;
  }

  void _ensureActive() {
    if (_disposed) {
      throw StateError('SteganographyController has been disposed');
    }
  }
}
