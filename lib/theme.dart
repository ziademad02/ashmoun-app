import 'package:flutter/material.dart';
const kGreen = Color(0xFF1E7A4C);
const kCream = Color(0xFFFFF7E8);
ThemeData appTheme() => ThemeData(
  useMaterial3: true,
  scaffoldBackgroundColor: kCream,
  colorScheme: ColorScheme.fromSeed(seedColor: kGreen, surface: kCream),
  appBarTheme: const AppBarTheme(backgroundColor: kCream, foregroundColor: Color(0xFF173B28), elevation: 0, centerTitle: true),
  cardTheme: CardThemeData(color: Colors.white, elevation: 1, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
  filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(backgroundColor: kGreen, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(56), textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)))),
  inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none)),
);
