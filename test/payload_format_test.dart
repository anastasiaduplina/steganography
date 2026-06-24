import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:steganography/internal/data/payload_format.dart';

void main() {
  test('pack / tryUnpack roundtrip', () {
    final inner = Uint8List.fromList(List<int>.generate(64, (i) => i & 0xff));
    final packed = StegoPayload.pack(inner);
    expect(packed.length, 8 + inner.length);
    expect(StegoPayload.tryUnpack(packed), inner);
  });

  test('tryUnpack rejects bad magic', () {
    final bad = Uint8List(20);
    expect(StegoPayload.tryUnpack(bad), isNull);
  });

  test('packDrm / tryUnpackDrm roundtrip', () {
    final inner = Uint8List.fromList(List<int>.generate(40, (i) => (i * 11) & 0xff));
    final packed = StegoPayload.packDrm(inner);
    expect(packed.sublist(0, 4), StegoPayload.drmMagic);
    expect(StegoPayload.tryUnpackDrm(packed), inner);
  });

  test('packRobust / tryUnpackRobust roundtrip', () {
    final key = Uint8List.fromList(
      List<int>.generate(32, (i) => (i * 7 + 11) & 0xff),
    );
    final inner = Uint8List.fromList(
      List<int>.generate(48, (i) => (i * 3) & 0xff),
    );
    final packed = StegoPayload.packRobust(inner, keyBytes: key, repetition: 3);
    final out = StegoPayload.tryUnpackRobust(packed, keyBytes: key);
    expect(out, inner);
  });

  test('tryUnpackRobust tolerates light replica corruption', () {
    final key = Uint8List.fromList(
      List<int>.generate(32, (i) => (i * 5 + 1) & 0xff),
    );
    final inner = Uint8List.fromList(
      List<int>.generate(24, (i) => (200 - i) & 0xff),
    );
    final packed = StegoPayload.packRobust(inner, keyBytes: key, repetition: 3);
    final damaged = Uint8List.fromList(packed);
    for (var i = 20; i < damaged.length; i += 13) {
      damaged[i] ^= 0x01;
    }
    final out = StegoPayload.tryUnpackRobust(damaged, keyBytes: key);
    expect(out, inner);
  });
}
