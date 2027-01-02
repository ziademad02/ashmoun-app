import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'api_service.dart';
import 'theme.dart';
import 'ui_theme.dart';
import 'screens/splash_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // حد لكاش الصور عشان الذاكرة ما تتمليش بصور المحلات والمنتجات.
  PaintingBinding.instance.imageCache.maximumSize = 120;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 40 << 20;
  runApp(const AshmounApp());
}

class AshmounApp extends StatefulWidget {
  const AshmounApp({super.key});
  @override
  State<AshmounApp> createState() => _AshmounAppState();
}

class _AshmounAppState extends State<AshmounApp> {
  @override
  void initState() {
    super.initState();
    // Server-driven UI: نجيب ثيم السيرفر في الخلفية. لحد ما يوصل
    // (أو لو النت وقع) التطبيق على العادي البسيط.
    Api.fetchUiTheme();
  }

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<ServerUiTheme>(
        valueListenable: Api.uiTheme,
        builder: (context, serverTheme, _) => MaterialApp(
          title: 'أشمون في جيبك',
          debugShowCheckedModeBanner: false,
          theme: appTheme(serverTheme),
          // عربي RTL بالكامل: الكتابة والحروف العربية تشتغل صح في كل الخانات.
          locale: const Locale('ar', 'EG'),
          supportedLocales: const [Locale('ar', 'EG'), Locale('en', 'US')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            // منع تضخم الخط من كسر التخطيط على الشاشات الصغيرة.
            final scaler =
                mq.textScaler.clamp(minScaleFactor: 0.9, maxScaleFactor: 1.15);
            return MediaQuery(
              data: mq.copyWith(textScaler: scaler),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: DefaultTextStyle(
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontFamilyFallback: [
                      'Tajawal',
                      'Noto Sans Arabic',
                      'Roboto'
                    ],
                    fontSize: 15,
                    height: 1.6,
                    color: kInk,
                    decoration: TextDecoration.none,
                  ),
                  child: ColoredBox(
                    color: serverTheme.background,
                    child: Stack(
                      children: [
                        Positioned.fill(child: child!),
                        Positioned.fill(
                            child: SeasonalDecorations(theme: serverTheme)),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
          home: const SplashScreen(),
        ),
      );
}
