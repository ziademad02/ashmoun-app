import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:firebase_core/firebase_core.dart';
import 'theme.dart';
import 'screens/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp();
  } catch (_) {
    // لسه مفيش إعدادات Firebase - التطبيق يفتح للتجربة
  }
  runApp(const AshmounApp());
}

class AshmounApp extends StatelessWidget {
  const AshmounApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'أشمون في جيبك',
        debugShowCheckedModeBanner: false,
        theme: appTheme(),
        // عربي RTL بالكامل: الكتابة والحروف العربية تشتغل صح في كل الخانات.
        locale: const Locale('ar', 'EG'),
        supportedLocales: const [Locale('ar', 'EG'), Locale('en', 'US')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child!,
        ),
        home: const SplashScreen(),
      );
}
