import 'package:flutter/material.dart';

class TheyTalkTheme {
  static const background = Color(0xFF080B12);
  static const surface = Color(0xFF111824);
  static const panel = Color(0xFF192130);
  static const purple = Color(0xFFC080FF);
  static const cyan = Color(0xFF48E7EF);
  static const muted = Color(0xFF9FAABB);
  static const line = Color(0xFF344355);
  static const gradient = LinearGradient(colors: [
    Color(0xFF8B39DC), Color(0xFF4E4ED1), Color(0xFF037C94)
  ]);
  static const edge = LinearGradient(colors: [purple, Color(0xFF5164A7), cyan]);
  static ThemeData get dark {
    final scheme = ColorScheme.fromSeed(seedColor: purple, brightness: Brightness.dark,
      surface: surface).copyWith(primary: cyan, secondary: purple,
      onSurface: const Color(0xFFF3F5FB));
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: background,
      colorScheme: scheme,
      appBarTheme: const AppBarTheme(backgroundColor: background,
        foregroundColor: Colors.white, surfaceTintColor: Colors.transparent, centerTitle: false,
        titleTextStyle: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: Colors.white)),
      inputDecorationTheme: InputDecorationTheme(
        filled: true, fillColor: const Color(0xFF121A26),
        labelStyle: const TextStyle(color: muted), hintStyle: const TextStyle(color: muted),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: line)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: line)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: cyan, width: 1.3)),
      ),
      cardTheme: CardThemeData(
        margin: const EdgeInsets.only(bottom: 10),
        color: surface, surfaceTintColor: Colors.transparent, elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17), side: const BorderSide(color: line)),
      ),
      filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(
        foregroundColor: Colors.white, backgroundColor: const Color(0xFF6846CE),
        disabledBackgroundColor: panel, minimumSize: const Size(0, 44),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      )),
      outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(
        foregroundColor: cyan, side: const BorderSide(color: Color(0xFF347C92)),
        minimumSize: const Size(0, 44),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
      )),
      chipTheme: ChipThemeData(backgroundColor: panel, selectedColor: const Color(0xFF39316A),
        side: const BorderSide(color: line), labelStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
      dividerColor: line,
    );
    return base.copyWith(textTheme: base.textTheme.apply(
      bodyColor: const Color(0xFFF3F5FB), displayColor: const Color(0xFFF3F5FB)));
  }
}
