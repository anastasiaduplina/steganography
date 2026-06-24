import 'dart:ffi' as ffi;
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

/// FFI bindings to the desktop `libjpegstego` shared library.
///
/// Build with: `bash tool/build_native.sh`
class JpegStegoNative {
  JpegStegoNative._(this._lib);

  static JpegStegoNative? _instance;

  static JpegStegoNative get instance {
    final existing = _instance;
    if (existing != null) return existing;
    final lib = _openLibrary();
    _instance = JpegStegoNative._(lib);
    return _instance!;
  }

  static bool get isAvailable {
    try {
      instance;
      return true;
    } on JpegStegoNativeException {
      return false;
    }
  }

  final ffi.DynamicLibrary _lib;
  late final _DctExtract _dctExtract =
      _lib.lookupFunction<_DctExtractC, _DctExtract>('jpeg_stego_dct_extract');
  late final _DctEmbed _dctEmbed =
      _lib.lookupFunction<_DctEmbedC, _DctEmbed>('jpeg_stego_dct_embed');
  late final _DctFree _dctFree =
      _lib.lookupFunction<_DctFreeC, _DctFree>('jpeg_stego_dct_free');
  late final _Robust2Extract _robust2Extract =
      _lib.lookupFunction<_Robust2ExtractC, _Robust2Extract>(
    'jpeg_stego_robust2_extract',
  );
  late final _Robust2Embed _robust2Embed =
      _lib.lookupFunction<_Robust2EmbedC, _Robust2Embed>(
    'jpeg_stego_robust2_embed',
  );
  late final _Robust2Free _robust2Free = _lib
      .lookupFunction<_Robust2FreeC, _Robust2Free>('jpeg_stego_robust2_free');

  Uint8List? dctExtract(Uint8List jpegBytes, int maxBytes) {
    final jpegPtr = calloc<ffi.Uint8>(jpegBytes.length);
    final outLenPtr = calloc<ffi.Size>();
    try {
      jpegPtr.asTypedList(jpegBytes.length).setAll(0, jpegBytes);
      final resultPtr = _dctExtract(
        jpegPtr,
        jpegBytes.length,
        maxBytes,
        outLenPtr,
      );
      if (resultPtr == ffi.nullptr) return null;
      try {
        final len = outLenPtr.value;
        return Uint8List.fromList(resultPtr.asTypedList(len));
      } finally {
        _dctFree(resultPtr);
      }
    } finally {
      calloc.free(jpegPtr);
      calloc.free(outLenPtr);
    }
  }

  Uint8List? dctEmbed(Uint8List jpegBytes, Uint8List payload) {
    final jpegPtr = calloc<ffi.Uint8>(jpegBytes.length);
    final payloadPtr = calloc<ffi.Uint8>(payload.length);
    final outLenPtr = calloc<ffi.Size>();
    try {
      jpegPtr.asTypedList(jpegBytes.length).setAll(0, jpegBytes);
      payloadPtr.asTypedList(payload.length).setAll(0, payload);
      final resultPtr = _dctEmbed(
        jpegPtr,
        jpegBytes.length,
        payloadPtr,
        payload.length,
        outLenPtr,
      );
      if (resultPtr == ffi.nullptr) return null;
      try {
        final len = outLenPtr.value;
        return Uint8List.fromList(resultPtr.asTypedList(len));
      } finally {
        _dctFree(resultPtr);
      }
    } finally {
      calloc.free(jpegPtr);
      calloc.free(payloadPtr);
      calloc.free(outLenPtr);
    }
  }

  Uint8List? robust2Extract(Uint8List jpegBytes) {
    final jpegPtr = calloc<ffi.Uint8>(jpegBytes.length);
    final outPayloadPtr = calloc<ffi.Pointer<ffi.Uint8>>();
    final outLenPtr = calloc<ffi.Int32>();
    try {
      jpegPtr.asTypedList(jpegBytes.length).setAll(0, jpegBytes);
      final rc = _robust2Extract(
        jpegPtr,
        jpegBytes.length,
        outPayloadPtr,
        outLenPtr,
      );
      if (rc != 0) return null;
      final payloadPtr = outPayloadPtr.value;
      if (payloadPtr == ffi.nullptr) return null;
      try {
        return Uint8List.fromList(payloadPtr.asTypedList(outLenPtr.value));
      } finally {
        _robust2Free(payloadPtr.cast<ffi.Void>());
      }
    } finally {
      calloc.free(jpegPtr);
      calloc.free(outPayloadPtr);
      calloc.free(outLenPtr);
    }
  }

  Uint8List? robust2Embed(Uint8List jpegBytes, Uint8List payload) {
    final jpegPtr = calloc<ffi.Uint8>(jpegBytes.length);
    final payloadPtr = calloc<ffi.Uint8>(payload.length);
    final outJpegPtr = calloc<ffi.Pointer<ffi.Uint8>>();
    final outLenPtr = calloc<ffi.Int32>();
    try {
      jpegPtr.asTypedList(jpegBytes.length).setAll(0, jpegBytes);
      payloadPtr.asTypedList(payload.length).setAll(0, payload);
      final rc = _robust2Embed(
        jpegPtr,
        jpegBytes.length,
        payloadPtr,
        payload.length,
        outJpegPtr,
        outLenPtr,
      );
      if (rc != 0) return null;
      final resultPtr = outJpegPtr.value;
      if (resultPtr == ffi.nullptr) return null;
      try {
        return Uint8List.fromList(resultPtr.asTypedList(outLenPtr.value));
      } finally {
        _robust2Free(resultPtr.cast<ffi.Void>());
      }
    } finally {
      calloc.free(jpegPtr);
      calloc.free(payloadPtr);
      calloc.free(outJpegPtr);
      calloc.free(outLenPtr);
    }
  }

  static ffi.DynamicLibrary _openLibrary() {
    final envPath = Platform.environment['STEGANOGRAPHY_NATIVE_LIB'];
    if (envPath != null && envPath.isNotEmpty) {
      return _tryOpen(envPath);
    }

    final candidates = <String>[
      '${Directory.current.path}/native/build/libjpegstego.dylib',
      '${Directory.current.path}/native/build/libjpegstego.so',
    ];

    final scriptPath = Platform.script.toFilePath();
    if (scriptPath.contains('steganography')) {
      final packageRoot = _findPackageRoot(scriptPath);
      if (packageRoot != null) {
        candidates.addAll([
          '$packageRoot/native/build/libjpegstego.dylib',
          '$packageRoot/native/build/libjpegstego.so',
        ]);
      }
    }

    for (final path in candidates) {
      if (File(path).existsSync()) {
        return _tryOpen(path);
      }
    }

    throw JpegStegoNativeException(
      'Native JPEG stego library not found. '
      'Run: bash tool/build_native.sh\n'
      'Or set STEGANOGRAPHY_NATIVE_LIB to libjpegstego.dylib/.so path.',
    );
  }

  static ffi.DynamicLibrary _tryOpen(String path) {
    try {
      return ffi.DynamicLibrary.open(path);
    } on Object catch (e) {
      throw JpegStegoNativeException('Failed to open $path: $e');
    }
  }

  static String? _findPackageRoot(String scriptPath) {
    var dir = File(scriptPath).parent;
    for (var i = 0; i < 8; i++) {
      if (File('${dir.path}/pubspec.yaml').existsSync() &&
          File('${dir.path}/bin/steganography.dart').existsSync()) {
        return dir.path;
      }
      final parent = dir.parent;
      if (parent.path == dir.path) break;
      dir = parent;
    }
    return null;
  }
}

class JpegStegoNativeException implements Exception {
  JpegStegoNativeException(this.message);
  final String message;
  @override
  String toString() => message;
}

typedef _DctExtractC = ffi.Pointer<ffi.Uint8> Function(
  ffi.Pointer<ffi.Uint8>,
  ffi.Size,
  ffi.Int32,
  ffi.Pointer<ffi.Size>,
);
typedef _DctExtract = ffi.Pointer<ffi.Uint8> Function(
  ffi.Pointer<ffi.Uint8>,
  int,
  int,
  ffi.Pointer<ffi.Size>,
);

typedef _DctEmbedC = ffi.Pointer<ffi.Uint8> Function(
  ffi.Pointer<ffi.Uint8>,
  ffi.Size,
  ffi.Pointer<ffi.Uint8>,
  ffi.Size,
  ffi.Pointer<ffi.Size>,
);
typedef _DctEmbed = ffi.Pointer<ffi.Uint8> Function(
  ffi.Pointer<ffi.Uint8>,
  int,
  ffi.Pointer<ffi.Uint8>,
  int,
  ffi.Pointer<ffi.Size>,
);

typedef _DctFreeC = ffi.Void Function(ffi.Pointer<ffi.Uint8>);
typedef _DctFree = void Function(ffi.Pointer<ffi.Uint8>);

typedef _Robust2ExtractC = ffi.Int32 Function(
  ffi.Pointer<ffi.Uint8>,
  ffi.Int32,
  ffi.Pointer<ffi.Pointer<ffi.Uint8>>,
  ffi.Pointer<ffi.Int32>,
);
typedef _Robust2Extract = int Function(
  ffi.Pointer<ffi.Uint8>,
  int,
  ffi.Pointer<ffi.Pointer<ffi.Uint8>>,
  ffi.Pointer<ffi.Int32>,
);

typedef _Robust2EmbedC = ffi.Int32 Function(
  ffi.Pointer<ffi.Uint8>,
  ffi.Int32,
  ffi.Pointer<ffi.Uint8>,
  ffi.Int32,
  ffi.Pointer<ffi.Pointer<ffi.Uint8>>,
  ffi.Pointer<ffi.Int32>,
);
typedef _Robust2Embed = int Function(
  ffi.Pointer<ffi.Uint8>,
  int,
  ffi.Pointer<ffi.Uint8>,
  int,
  ffi.Pointer<ffi.Pointer<ffi.Uint8>>,
  ffi.Pointer<ffi.Int32>,
);

typedef _Robust2FreeC = ffi.Void Function(ffi.Pointer<ffi.Void>);
typedef _Robust2Free = void Function(ffi.Pointer<ffi.Void>);
