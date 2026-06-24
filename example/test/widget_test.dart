import 'package:flutter_test/flutter_test.dart';
import 'package:steganography_example/app.dart';

import 'package:steganography_example/main.dart';

void main() {
  testWidgets('Tabs and key field are visible', (WidgetTester tester) async {
    await tester.pumpWidget(const SteganographyDemoApp());
    expect(find.text('Steganography example'), findsOneWidget);
    expect(find.text('Зашифровать и вшить'), findsOneWidget);
    expect(find.text('Извлечь и расшифровать'), findsOneWidget);
    expect(find.textContaining('Ключ 256 бит'), findsOneWidget);
  });
}
