import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:steganography/steganography.dart';

Future<Uint8List> _whitePng({int size = 256}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
    Paint()..color = Colors.white,
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(size, size);
  final bd = await image.toByteData(format: ui.ImageByteFormat.png);
  return bd!.buffer.asUint8List();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('encrypt and decrypt roundtrip (native)', (WidgetTester tester) async {
    final key = Uint8List.fromList(List<int>.generate(32, (i) => (i * 13 + 1) % 256));
    final png = await _whitePng(size: 400);
    const secret = 'integration';

    for (final method in SteganographyMethod.values) {
      final controller = SteganographyController(key: key, method: method);
      final outPng = await controller.encrypt(
        imageBytes: png,
        text: secret,
      );
      final back = await controller.decrypt(imageBytes: outPng);
      expect(back, secret, reason: 'method=$method');
      controller.dispose();
    }
  });
}
