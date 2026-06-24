import 'package:flutter/material.dart';

import 'demo_home_page.dart';

class SteganographyDemoApp extends StatelessWidget {
  const SteganographyDemoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Steganography example',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      home: const DemoHomePage(),
    );
  }
}
