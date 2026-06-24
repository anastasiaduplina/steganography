import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:steganography/steganography.dart';

void main() {
  test('dispose blocks further calls', () {
    final key = Uint8List.fromList(List.filled(32, 1));
    final controller = SteganographyController(
      key: key,
      method: SteganographyMethod.lsb,
    );
    controller.dispose();
    expect(
      () => controller.encrypt(
        imageBytes: Uint8List(8),
        text: 'x',
      ),
      throwsStateError,
    );
  });
}
