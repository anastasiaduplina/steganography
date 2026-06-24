import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import 'gost_magma.dart';
import '../../../public/model/steganography_cipher.dart';

class SteganographyCrypto {
  static final AesGcm _gcm = AesGcm.with256bits();

  static const List<int> _magmaMagic = [0x4d, 0x47, 0x4d, 0x31];

  SteganographyCrypto._();

  static bool _isMagmaPacked(Uint8List packed) {
    if (packed.length < 4 + 8) return false;
    for (var i = 0; i < 4; i++) {
      if (packed[i] != _magmaMagic[i]) return false;
    }
    return true;
  }

  static Future<Uint8List> encrypt(
    Uint8List plaintext, {
    required Uint8List keyBytes,
    SteganographyCipher cipher = SteganographyCipher.aes256Gcm,
  }) async {
    switch (cipher) {
      case SteganographyCipher.aes256Gcm:
        return _encryptAesGcm(plaintext, keyBytes);
      case SteganographyCipher.gostMagmaCtr:
        return Future.value(_encryptMagmaCtr(plaintext, keyBytes));
    }
  }

  static Future<Uint8List> _encryptAesGcm(
    Uint8List plaintext,
    Uint8List keyBytes,
  ) async {
    final secretKey = SecretKey(keyBytes);
    final secretBox = await _gcm.encrypt(plaintext, secretKey: secretKey);
    final nonce = secretBox.nonce;
    final mac = secretBox.mac.bytes;
    final ct = secretBox.cipherText;
    final out = Uint8List(nonce.length + ct.length + mac.length);
    var o = 0;
    out.setRange(o, o + nonce.length, nonce);
    o += nonce.length;
    out.setRange(o, o + ct.length, ct);
    o += ct.length;
    out.setRange(o, o + mac.length, mac);
    return out;
  }

  static Uint8List _encryptMagmaCtr(Uint8List plaintext, Uint8List keyBytes) {
    final iv = Uint8List(8);
    final rnd = Random.secure();
    for (var i = 0; i < 8; i++) {
      iv[i] = rnd.nextInt(256);
    }
    final body = GostMagma.ctrCrypt(plaintext, keyBytes, iv);
    final out = Uint8List(_magmaMagic.length + iv.length + body.length);
    var o = 0;
    out.setRange(o, o + _magmaMagic.length, _magmaMagic);
    o += _magmaMagic.length;
    out.setRange(o, o + iv.length, iv);
    o += iv.length;
    out.setRange(o, out.length, body);
    return out;
  }

  static Future<Uint8List> decrypt(
    Uint8List packed, {
    required Uint8List keyBytes,
  }) async {
    if (_isMagmaPacked(packed)) {
      return Future.value(_decryptMagmaCtr(packed, keyBytes));
    }
    return _decryptAesGcm(packed, keyBytes);
  }

  static Uint8List _decryptMagmaCtr(Uint8List packed, Uint8List keyBytes) {
    if (packed.length < _magmaMagic.length + 8) {
      throw ArgumentError('Invalid Magma package');
    }
    final iv = packed.sublist(_magmaMagic.length, _magmaMagic.length + 8);
    final ct = packed.sublist(_magmaMagic.length + 8);
    return GostMagma.ctrCrypt(ct, keyBytes, iv);
  }

  static Future<Uint8List> _decryptAesGcm(
    Uint8List packed,
    Uint8List keyBytes,
  ) async {
    if (packed.length < 12 + 16) {
      throw ArgumentError('Invalid ciphertext package');
    }
    final secretKey = SecretKey(keyBytes);
    const nonceLen = 12;
    const macLen = 16;
    final nonce = packed.sublist(0, nonceLen);
    final macBytes = packed.sublist(packed.length - macLen);
    final cipherText = packed.sublist(nonceLen, packed.length - macLen);
    final box = SecretBox(cipherText, nonce: nonce, mac: Mac(macBytes));
    final clear = await _gcm.decrypt(box, secretKey: secretKey);
    return Uint8List.fromList(clear);
  }
}
