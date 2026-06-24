import 'dart:typed_data';

class StegoPayload {
  static final Uint8List magic = Uint8List.fromList([
    0x53,
    0x54,
    0x47,
    0x31,
  ]);

  static final Uint8List robustMagic = Uint8List.fromList([
    0x53,
    0x54,
    0x47,
    0x32,
  ]);

  static final Uint8List drmMagic = Uint8List.fromList([
    0x53,
    0x54,
    0x47,
    0x34,
  ]);

  static const int _robustHeaderLen = 20;
  static const int _robustVersion = 1;
  static const int _defaultRepetition = 3;

  StegoPayload._();

  static Uint8List pack(Uint8List encryptedPackage) {
    final out = Uint8List(4 + 4 + encryptedPackage.length);
    out.setRange(0, 4, magic);
    final len = encryptedPackage.length;
    out[4] = (len >> 24) & 0xff;
    out[5] = (len >> 16) & 0xff;
    out[6] = (len >> 8) & 0xff;
    out[7] = len & 0xff;
    out.setRange(8, out.length, encryptedPackage);
    return out;
  }

  static Uint8List? tryUnpack(Uint8List embedded) {
    if (embedded.length < 8) return null;
    for (var i = 0; i < 4; i++) {
      if (embedded[i] != magic[i]) return null;
    }
    final len = (embedded[4] << 24) |
        (embedded[5] << 16) |
        (embedded[6] << 8) |
        embedded[7];
    if (len < 0 || 8 + len > embedded.length) return null;
    return Uint8List.sublistView(embedded, 8, 8 + len);
  }

  static Uint8List packDrm(Uint8List encryptedPackage) {
    final out = Uint8List(4 + 4 + encryptedPackage.length);
    out.setRange(0, 4, drmMagic);
    final len = encryptedPackage.length;
    out[4] = (len >> 24) & 0xff;
    out[5] = (len >> 16) & 0xff;
    out[6] = (len >> 8) & 0xff;
    out[7] = len & 0xff;
    out.setRange(8, out.length, encryptedPackage);
    return out;
  }

  static Uint8List? tryUnpackDrm(Uint8List embedded) {
    if (embedded.length < 8) return null;
    for (var i = 0; i < 4; i++) {
      if (embedded[i] != drmMagic[i]) return null;
    }
    final len = (embedded[4] << 24) |
        (embedded[5] << 16) |
        (embedded[6] << 8) |
        embedded[7];
    if (len < 0 || 8 + len > embedded.length) return null;
    return Uint8List.sublistView(embedded, 8, 8 + len);
  }

  static Uint8List packRobust(
    Uint8List encryptedPackage, {
    required Uint8List keyBytes,
    int repetition = _defaultRepetition,
  }) {
    if (repetition < 1 || repetition > 15) {
      throw ArgumentError.value(repetition, 'repetition', 'must be in 1..15');
    }
    final repeated = _repeatEncodeBits(encryptedPackage, repetition);
    final seed = _seedFromKey(keyBytes);
    final interleaved = _permuteBytes(repeated, seed);
    final crc = _crc32(encryptedPackage);

    final out = Uint8List(_robustHeaderLen + interleaved.length);
    out.setRange(0, 4, robustMagic);
    out[4] = _robustVersion;
    out[5] = repetition & 0xff;
    out[6] = 0;
    out[7] = 0;
    _writeBe32(out, 8, encryptedPackage.length);
    _writeBe32(out, 12, interleaved.length);
    _writeBe32(out, 16, crc);
    out.setRange(_robustHeaderLen, out.length, interleaved);
    return out;
  }

  static Uint8List? tryUnpackRobust(
    Uint8List embedded, {
    required Uint8List keyBytes,
  }) {
    if (embedded.length < _robustHeaderLen) return null;
    for (var i = 0; i < 4; i++) {
      if (embedded[i] != robustMagic[i]) return null;
    }
    final version = embedded[4];
    if (version != _robustVersion) return null;
    final repetition = embedded[5];
    if (repetition < 1 || repetition > 15) return null;
    final originalLen = _readBe32(embedded, 8);
    final encodedLen = _readBe32(embedded, 12);
    final expectedCrc = _readBe32(embedded, 16);
    if (originalLen < 0 || encodedLen < 0) return null;
    if (_robustHeaderLen + encodedLen > embedded.length) return null;

    final encoded = Uint8List.sublistView(
      embedded,
      _robustHeaderLen,
      _robustHeaderLen + encodedLen,
    );
    final seed = _seedFromKey(keyBytes);
    final deinterleaved = _invertPermuteBytes(encoded, seed);
    final decoded = _repeatDecodeBits(deinterleaved, repetition, originalLen);
    if (decoded == null) return null;
    if (_crc32(decoded) != expectedCrc) return null;
    return decoded;
  }

  static void _writeBe32(Uint8List out, int offset, int v) {
    out[offset] = (v >> 24) & 0xff;
    out[offset + 1] = (v >> 16) & 0xff;
    out[offset + 2] = (v >> 8) & 0xff;
    out[offset + 3] = v & 0xff;
  }

  static int _readBe32(Uint8List bytes, int offset) {
    return (bytes[offset] << 24) |
        (bytes[offset + 1] << 16) |
        (bytes[offset + 2] << 8) |
        bytes[offset + 3];
  }

  static Uint8List _repeatEncodeBits(Uint8List input, int repetition) {
    final inBits = input.length * 8;
    final outBits = inBits * repetition;
    final out = Uint8List((outBits + 7) >> 3);
    var oBit = 0;
    for (var i = 0; i < input.length; i++) {
      final b = input[i];
      for (var bit = 7; bit >= 0; bit--) {
        final v = (b >> bit) & 1;
        for (var r = 0; r < repetition; r++) {
          if (v == 1) {
            out[oBit >> 3] |= (1 << (7 - (oBit & 7)));
          }
          oBit++;
        }
      }
    }
    return out;
  }

  static Uint8List? _repeatDecodeBits(
    Uint8List input,
    int repetition,
    int originalLen,
  ) {
    final originalBits = originalLen * 8;
    final requiredBits = originalBits * repetition;
    if (input.length * 8 < requiredBits) return null;
    final out = Uint8List(originalLen);
    var inBit = 0;
    for (var i = 0; i < originalLen; i++) {
      var outByte = 0;
      for (var bit = 7; bit >= 0; bit--) {
        var ones = 0;
        for (var r = 0; r < repetition; r++) {
          final v = (input[inBit >> 3] >> (7 - (inBit & 7))) & 1;
          ones += v;
          inBit++;
        }
        final majority = ones * 2 >= repetition ? 1 : 0;
        outByte |= (majority << bit);
      }
      out[i] = outByte;
    }
    return out;
  }

  static int _seedFromKey(Uint8List key) {
    var s = 0x811C9DC5;
    for (final b in key) {
      s ^= b;
      s = (s * 0x01000193) & 0x7fffffff;
    }
    return s == 0 ? 1 : s;
  }

  static List<int> _permutation(int n, int seed) {
    final idx = List<int>.generate(n, (i) => i);
    var state = seed & 0x7fffffff;
    for (var i = n - 1; i > 0; i--) {
      state = ((1103515245 * state) + 12345) & 0x7fffffff;
      final j = state % (i + 1);
      final tmp = idx[i];
      idx[i] = idx[j];
      idx[j] = tmp;
    }
    return idx;
  }

  static Uint8List _permuteBytes(Uint8List input, int seed) {
    final p = _permutation(input.length, seed);
    final out = Uint8List(input.length);
    for (var i = 0; i < input.length; i++) {
      out[i] = input[p[i]];
    }
    return out;
  }

  static Uint8List _invertPermuteBytes(Uint8List input, int seed) {
    final p = _permutation(input.length, seed);
    final out = Uint8List(input.length);
    for (var i = 0; i < input.length; i++) {
      out[p[i]] = input[i];
    }
    return out;
  }

  static int _crc32(Uint8List data) {
    var crc = 0xffffffff;
    for (final b in data) {
      crc ^= b;
      for (var k = 0; k < 8; k++) {
        final mask = -(crc & 1);
        crc = (crc >> 1) ^ (0xedb88320 & mask);
      }
    }
    return (crc ^ 0xffffffff) & 0xffffffff;
  }
}
