import 'package:flutter/material.dart';
import 'ui_theme.dart';

// هوية «أشمون في جيبك»: أخضر غابات عميق + كريمي دافئ + ذهبي هادئ.
// تصميم راقٍ للكبار: مساحات سخية، حدود رفيعة، ظلال خفيفة، من غير إيموجي
// ولا ألوان صاخبة.
const kGreen = Color(0xFF0B6B45); // الأساسي
const kGreenDeep = Color(0xFF06402B); // الهيرو والعناوين الكبيرة
const kGreenDark = Color(0xFF075236);
const kGreenSoft = Color(0xFFDFF0E4);
const kCream = Color(0xFFFBF6EA); // خلفية الصفحات
const kSand = Color(0xFFF1E7D2);
const kCard = Color(0xFFFFFFFF);
const kInk = Color(0xFF1A2E25);
const kMuted = Color(0xFF6E7A70);
const kGold = Color(0xFFC79A3B);
const kGoldSoft = Color(0xFFF4E8CC);
const kRed = Color(0xFFB3261E);
const kLine = Color(0xFFE7DFC9);

const kEmerald = Color(0xFF12805C);
const kMint = Color(0xFFCDE8D6);
const kMintSoft = Color(0xFFEAF5EC);

const kShadow = [
  BoxShadow(color: Color(0x140C3B2E), blurRadius: 18, offset: Offset(0, 6)),
];

ThemeData appTheme([ServerUiTheme server = ServerUiTheme.normal]) => ThemeData(
      useMaterial3: true,
      fontFamily: 'Cairo',
      fontFamilyFallback: const ['Tajawal', 'Noto Sans Arabic', 'Roboto', 'sans-serif'],
      scaffoldBackgroundColor: server.background,
      colorScheme: ColorScheme.fromSeed(
        seedColor: server.primary,
        surface: server.background,
        primary: server.primary,
        onPrimary: Colors.white,
        secondary: server.accent,
      ),
      textTheme: const TextTheme(
        displaySmall: TextStyle(
            fontSize: 30, fontWeight: FontWeight.w800, color: kInk, height: 1.25),
        headlineMedium: TextStyle(
            fontSize: 26, fontWeight: FontWeight.w800, color: kInk, height: 1.3),
        titleLarge: TextStyle(
            fontSize: 20, fontWeight: FontWeight.w800, color: kInk, height: 1.35),
        titleMedium: TextStyle(
            fontSize: 16.5, fontWeight: FontWeight.w700, color: kInk, height: 1.4),
        bodyMedium: TextStyle(fontSize: 15, color: kInk, height: 1.55),
        bodySmall: TextStyle(fontSize: 13, color: kMuted, height: 1.5),
        labelSmall: TextStyle(
            fontSize: 11.5, fontWeight: FontWeight.w700, color: kMuted),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: server.background,
        foregroundColor: kInk,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: const TextStyle(
            fontSize: 18, fontWeight: FontWeight.w800, color: kInk),
      ),
      cardTheme: CardThemeData(
        color: kCard,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: kLine),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: server.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size.fromHeight(56),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          textStyle:
              const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: server.primary,
          backgroundColor: Colors.white,
          minimumSize: const Size.fromHeight(56),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          side: const BorderSide(color: kLine, width: 1.2),
          textStyle:
              const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        labelStyle: const TextStyle(color: kMuted),
        hintStyle: const TextStyle(color: Color(0xFFA9B2A6)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: kLine),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: kLine),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: server.primary, width: 1.6),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.white,
        selectedColor: server.soft,
        side: const BorderSide(color: kLine),
        labelStyle: const TextStyle(fontWeight: FontWeight.w700, color: kInk),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        elevation: 0,
        height: 68,
        indicatorColor: server.soft,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 12.5,
            fontWeight:
                states.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w600,
            color: states.contains(WidgetState.selected) ? server.primary : kMuted,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 24,
            color: states.contains(WidgetState.selected) ? server.primary : kMuted,
          ),
        ),
      ),
      dividerTheme: const DividerThemeData(color: kLine, thickness: 1),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: server.deep,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
