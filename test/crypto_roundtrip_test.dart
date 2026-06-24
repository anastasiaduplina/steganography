import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:steganography/internal/data/crypto/crypto_service.dart';
import 'package:steganography/steganography.dart';

void main() {
  test('AES-GCM encrypt decrypt', () async {
    final key = Uint8List.fromList(List<int>.generate(32, (i) => i * 3 % 256));
    const msg = 'Секрет и ASCII';
    final enc = await SteganographyCrypto.encrypt(
      Uint8List.fromList(utf8.encode(msg)),
      keyBytes: key,
    );
    final dec = await SteganographyCrypto.decrypt(enc, keyBytes: key);
    expect(utf8.decode(dec), msg);
  });

  test('GOST Magma CTR encrypt decrypt (auto-detect)', () async {
    final key = Uint8List.fromList(List<int>.generate(32, (i) => i * 3 % 256));
    const msg = 'Магма и UTF-8';
    final enc = await SteganographyCrypto.encrypt(
      Uint8List.fromList(utf8.encode(msg)),
      keyBytes: key,
      cipher: SteganographyCipher.gostMagmaCtr,
    );
    expect(enc.length >= 12, true);
    final dec = await SteganographyCrypto.decrypt(enc, keyBytes: key);
    expect(utf8.decode(dec), msg);
  });
}
