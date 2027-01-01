import 'package:flutter/material.dart';

// هوية أشمون في جيبك: أخضر دافي وكريمي، زي التصميم المتفق عليه.
const kGreen = Color(0xFF1E7A4C);
const kGreenDark = Color(0xFF14532D);
const kGreenSoft = Color(0xFFE3F2E7);
const kCream = Color(0xFFFFF7E8);
const kInk = Color(0xFF173B28);
const kMuted = Color(0xFF6B7D70);
const kGold = Color(0xFFF2B33D);
const kRed = Color(0xFFD64545);
const kLine = Color(0xFFF0E4CC);

ThemeData appTheme() => ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: kCream,
      colorScheme: ColorScheme.fromSeed(
        seedColor: kGreen,
        surface: kCream,
        primary: kGreen,
      ),
      textTheme: const TextTheme(
        headlineMedium:
            TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: kInk),
        titleLarge:
            TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: kInk),
        titleMedium:
            TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: kInk),
        bodyMedium: TextStyle(fontSize: 15, color: kInk, height: 1.45),
        bodySmall: TextStyle(fontSize: 13, color: kMuted, height: 1.4),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: kCream,
        foregroundColor: kInk,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle:
            TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: kInk),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: kLine),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: kGreen,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(58),
          textStyle:
              const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: kGreenDark,
          minimumSize: const Size.fromHeight(58),
          side: const BorderSide(color: kGreen, width: 1.4),
          textStyle:
              const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        labelStyle: const TextStyle(color: kMuted),
        hintStyle: const TextStyle(color: Color(0xFFA7B5AA)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: kLine),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: kLine),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: kGreen, width: 1.6),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: kGreenDark,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
