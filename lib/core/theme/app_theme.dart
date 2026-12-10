import 'package:flutter/material.dart';

class AppTheme {
  AppTheme._();
  static ThemeData dark() {
    const bg = Color(0xFF090D18);
    const surface = Color(0xFF151C2E);
    final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF8B7CFF), brightness: Brightness.dark,
      surface: surface, primary: const Color(0xFF9A8CFF), secondary: const Color(0xFF50D8C2));
    return ThemeData(useMaterial3: true, brightness: Brightness.dark, colorScheme: scheme,
      scaffoldBackgroundColor: bg, cardTheme: CardTheme(color: surface.withValues(alpha: .82),
        elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: Colors.white.withValues(alpha: .08)))),
      inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none)),
      appBarTheme: const AppBarTheme(backgroundColor: bg, centerTitle: false, elevation: 0));
  }
  static ThemeData light() => ThemeData(useMaterial3: true, colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF6558D3)));
}
