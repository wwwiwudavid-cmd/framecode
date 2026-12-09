import 'package:flutter/material.dart';

import 'screens/home_screen.dart';

void main() {
  runApp(const FrameCodeApp());
}

class FrameCodeApp extends StatelessWidget {
  const FrameCodeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FrameCode',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF6C4DF6),
          brightness: Brightness.dark,
        ),
      ),
      home: const HomeScreen(),
    );
  }
}
