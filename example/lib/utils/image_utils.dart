import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:steganography/steganography.dart';

Future<Uint8List?> prepareCarrierBytes(Uint8List raw) async {
  if (isSupportedCarrierImage(raw)) return raw;
  ui.Codec? codec;
  try {
    codec = await ui.instantiateImageCodec(raw);
    final frame = await codec.getNextFrame();
    final image = frame.image;
    try {
      final bd = await image.toByteData(format: ui.ImageByteFormat.png);
      return bd?.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  } catch (_) {
    return null;
  } finally {
    codec?.dispose();
  }
}
