import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:steganography/internal/data/crypto/gost_magma.dart';

Uint8List _hex(String s) {
  final c = s.replaceAll(RegExp(r'\s'), '');
  final out = Uint8List(c.length ~/ 2);
  for (var i = 0; i < out.length; i++) {
    out[i] = int.parse(c.substring(i * 2, i * 2 + 2), radix: 16);
  }
  return out;
}

void main() {
  test('GOST R 34.12-2015 Magma annex A.2.4 vector', () {
    final key = _hex(
      'ffeeddccbbaa99887766554433221100f0f1f2f3f4f5f6f7f8f9fafbfcfdfeff',
    );
    final plain = _hex('fedcba9876543210');
    final expected = _hex('4ee901e5c2d8ca3d');
    final rk = GostMagma.expandKey(key);
    final ct = GostMagma.encryptBlock(plain, rk);
    expect(ct, expected);
    final dec = GostMagma.decryptBlock(ct, rk);
    expect(dec, plain);
  });

  test('Magma CTR roundtrip', () {
    final key = Uint8List.fromList(List<int>.generate(32, (i) => i * 7 % 256));
    final iv = Uint8List.fromList(List<int>.generate(8, (i) => i + 1));
    final msg = Uint8List.fromList(utf8.encode('Hello Магма'));
    final ct = GostMagma.ctrCrypt(msg, key, iv);
    expect(ct, isNot(msg));
    final dec = GostMagma.ctrCrypt(ct, key, iv);
    expect(dec, msg);
  });
}
