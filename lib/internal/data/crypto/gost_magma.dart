import 'dart:typed_data';

/// GOST R 34.12-2015 «Магма» (64-bit block, 256-bit key).
class GostMagma {
  static final List<List<int>> _pi = [
    [12, 4, 6, 2, 10, 5, 11, 9, 14, 8, 13, 7, 0, 3, 15, 1],
    [6, 8, 2, 3, 9, 10, 5, 12, 1, 14, 4, 7, 11, 13, 0, 15],
    [11, 3, 5, 8, 2, 15, 10, 13, 14, 1, 7, 4, 12, 9, 6, 0],
    [12, 8, 2, 1, 13, 4, 15, 6, 7, 0, 10, 5, 3, 14, 9, 11],
    [7, 15, 5, 10, 8, 1, 6, 13, 0, 9, 3, 14, 11, 4, 2, 12],
    [5, 13, 15, 6, 9, 2, 12, 10, 11, 7, 8, 1, 4, 3, 14, 0],
    [8, 14, 2, 5, 6, 9, 1, 12, 15, 4, 11, 0, 13, 10, 3, 7],
    [1, 7, 14, 13, 0, 5, 8, 3, 4, 15, 10, 6, 9, 12, 11, 2],
  ];

  GostMagma._();

  static int _readUint32Be(Uint8List key, int offset) {
    return (key[offset] << 24) |
        (key[offset + 1] << 16) |
        (key[offset + 2] << 8) |
        key[offset + 3];
  }

  static List<int> expandKey(Uint8List key256) {
    if (key256.length != 32) {
      throw ArgumentError.value(
          key256.length, 'key256', 'Magma needs 32 bytes');
    }
    final k = List<int>.generate(8, (i) => _readUint32Be(key256, i * 4));
    final round = List<int>.filled(32, 0);
    for (var i = 0; i < 8; i++) {
      round[i] = k[i];
      round[i + 8] = k[i];
      round[i + 16] = k[i];
    }
    for (var i = 0; i < 8; i++) {
      round[i + 24] = k[7 - i];
    }
    return round;
  }

  static int _t(int x) {
    var y = 0;
    for (var i = 0; i < 8; i++) {
      final n = (x >> (4 * i)) & 0xf;
      y |= (_pi[i][n] & 0xf) << (4 * i);
    }
    return y;
  }

  static int _g(int k, int a) {
    final s = (a + k) & 0xffffffff;
    final ts = _t(s) & 0xffffffff;
    return ((ts << 11) | (ts >>> 21)) & 0xffffffff;
  }

  static (int, int) _roundG(int roundKey, int a1, int a0) {
    final g = _g(roundKey, a0);
    return (a0, g ^ a1);
  }

  static (int, int) _roundGstar(int roundKey, int a1, int a0) {
    final g = _g(roundKey, a0);
    return (g ^ a1, a0);
  }

  static Uint8List _pack64(int hi, int lo) {
    final out = Uint8List(8);
    out[0] = (hi >>> 24) & 0xff;
    out[1] = (hi >>> 16) & 0xff;
    out[2] = (hi >>> 8) & 0xff;
    out[3] = hi & 0xff;
    out[4] = (lo >>> 24) & 0xff;
    out[5] = (lo >>> 16) & 0xff;
    out[6] = (lo >>> 8) & 0xff;
    out[7] = lo & 0xff;
    return out;
  }

  static (int, int) _unpack64(Uint8List block, int off) {
    final hi = (block[off] << 24) |
        (block[off + 1] << 16) |
        (block[off + 2] << 8) |
        block[off + 3];
    final lo = (block[off + 4] << 24) |
        (block[off + 5] << 16) |
        (block[off + 6] << 8) |
        block[off + 7];
    return (hi, lo);
  }

  static Uint8List encryptBlock(Uint8List block, List<int> roundKeys) {
    var (a1, a0) = _unpack64(block, 0);
    for (var i = 0; i < 31; i++) {
      (a1, a0) = _roundG(roundKeys[i], a1, a0);
    }
    final (hi, lo) = _roundGstar(roundKeys[31], a1, a0);
    return _pack64(hi, lo);
  }

  static Uint8List decryptBlock(Uint8List block, List<int> roundKeys) {
    var (a1, a0) = _unpack64(block, 0);
    for (var i = 31; i >= 1; i--) {
      (a1, a0) = _roundG(roundKeys[i], a1, a0);
    }
    final (hi, lo) = _roundGstar(roundKeys[0], a1, a0);
    return _pack64(hi, lo);
  }

  static Uint8List ctrCrypt(Uint8List data, Uint8List key256, Uint8List iv) {
    if (iv.length != 8) {
      throw ArgumentError.value(
          iv.length, 'iv.length', 'CTR IV must be 8 bytes');
    }
    final rk = expandKey(key256);
    final out = Uint8List(data.length);
    var counter = _readUint64Be(iv);
    for (var off = 0; off < data.length; off += 8) {
      final ctrBlock = _packUint64Be(counter);
      final ks = encryptBlock(ctrBlock, rk);
      final n = data.length - off < 8 ? data.length - off : 8;
      for (var j = 0; j < n; j++) {
        out[off + j] = data[off + j] ^ ks[j];
      }
      counter = (counter + 1) & 0xffffffffffffffff;
    }
    return out;
  }

  static int _readUint64Be(Uint8List b) {
    if (b.length != 8) throw ArgumentError('need 8 bytes');
    var v = 0;
    for (var i = 0; i < 8; i++) {
      v = (v << 8) | b[i];
    }
    return v;
  }

  static Uint8List _packUint64Be(int v) {
    final u = v & 0xffffffffffffffff;
    return Uint8List(8)
      ..[0] = (u >>> 56) & 0xff
      ..[1] = (u >>> 48) & 0xff
      ..[2] = (u >>> 40) & 0xff
      ..[3] = (u >>> 32) & 0xff
      ..[4] = (u >>> 24) & 0xff
      ..[5] = (u >>> 16) & 0xff
      ..[6] = (u >>> 8) & 0xff
      ..[7] = u & 0xff;
  }
}
