import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'ui/kit.dart';

void main() {
  runApp(const FrameCodeApp());
}

class FrameCodeApp extends StatelessWidget {
  const FrameCodeApp({super.key});

  @override
  Widget build(BuildContext context) {
    final ThemeData base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: Palette.electric,
        brightness: Brightness.dark,
      ),
    );
    return MaterialApp(
      title: 'FrameCode',
      debugShowCheckedModeBanner: false,
      theme: base.copyWith(
        scaffoldBackgroundColor: Palette.black,
        canvasColor: Palette.night,
        dialogTheme: base.dialogTheme.copyWith(backgroundColor: const Color(0xFF0E1730)),
        bottomSheetTheme: const BottomSheetThemeData(backgroundColor: Color(0xFF0A1224)),
        sliderTheme: base.sliderTheme.copyWith(
          activeTrackColor: Palette.electric,
          thumbColor: Palette.cyan,
          inactiveTrackColor: Colors.white24,
        ),
        textTheme: base.textTheme.apply(
          bodyColor: Colors.white,
          displayColor: Colors.white,
        ),
      ),
      home: const HomeScreen(),
    );
  }
}
