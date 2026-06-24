import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steganography/internal/data/platform/steganography_method_channel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const platform = MethodChannelSteganography();
  const channel = MethodChannel('steganography');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('embedPng forwards to channel', () async {
    final fakePng = Uint8List.fromList([
      0x89,
      0x50,
      0x4e,
      0x47,
      0x0d,
      0x0a,
      0x1a,
      0x0a,
    ]);
    final fakePayload = Uint8List.fromList([1, 2, 3, 4]);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          expect(call.method, 'embedPng');
          final m = call.arguments as Map<dynamic, dynamic>?;
          expect(m?['method'], 1);
          expect(m?['png'], fakePng);
          expect(m?['payload'], fakePayload);
          return fakePng;
        });

    final out = await platform.embedPng(
      pngBytes: fakePng,
      payload: fakePayload,
      method: 1,
    );
    expect(out, fakePng);
  });

  test('extractPng returns null when native returns null', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          expect(call.method, 'extractPng');
          return null;
        });

    final out = await platform.extractPng(pngBytes: Uint8List(8), method: 0);
    expect(out, isNull);
  });
}
