import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../public/model/image_format.dart';

/// Matches [TelegramRobust2Steganography.toJpegQ80] on Android/iOS.
Uint8List? toJpegQ80(Uint8List imageBytes) {
  final decoded = img.decodeImage(imageBytes);
  if (decoded == null) return null;

  var image = decoded;
  final maxSide = max(image.width, image.height);
  if (maxSide > 1280) {
    final scale = 1280 / maxSide;
    final nw = max((image.width * scale).round(), 8);
    final nh = max((image.height * scale).round(), 8);
    image = img.copyResize(image, width: nw, height: nh);
  }

  return Uint8List.fromList(img.encodeJpg(image, quality: 80));
}

/// PNG (or other) → JPEG Q92 for DCT embed, same quality as native DCT path.
Uint8List? toJpegQ92(Uint8List imageBytes) {
  if (isJpeg(imageBytes)) return imageBytes;
  final decoded = img.decodeImage(imageBytes);
  if (decoded == null) return null;
  return Uint8List.fromList(img.encodeJpg(decoded, quality: 92));
}
