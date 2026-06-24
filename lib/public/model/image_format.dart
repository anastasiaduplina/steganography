import 'dart:typed_data';

/// Returns `true` if [bytes] starts with the PNG file signature (`89 50 4E 47 …`).
bool isPng(Uint8List bytes) {
  if (bytes.length < 8) return false;
  return bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4e &&
      bytes[3] == 0x47 &&
      bytes[4] == 0x0d &&
      bytes[5] == 0x0a &&
      bytes[6] == 0x1a &&
      bytes[7] == 0x0a;
}

/// Returns `true` if [bytes] starts with JPEG SOI marker `FF D8 FF`.
bool isJpeg(Uint8List bytes) {
  if (bytes.length < 4) return false;
  return bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF;
}

/// Returns `true` when [bytes] is a supported PNG or JPEG carrier image.
bool isSupportedCarrierImage(Uint8List bytes) {
  return isPng(bytes) || isJpeg(bytes);
}
