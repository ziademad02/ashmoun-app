import 'package:ashmoun_app/theme.dart';
import 'package:ashmoun_app/ui_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('default server theme is simple normal', () {
    expect(ServerUiTheme.normal.theme, 'normal');
    expect(ServerUiTheme.normal.isSeasonal, isFalse);
    expect(ServerUiTheme.normal.decorations, isEmpty);
    expect(appTheme().scaffoldBackgroundColor, ServerUiTheme.normal.background);
  });

  test('parses christmas, ramadan and eid server payloads', () {
    final christmas = ServerUiTheme.fromJson({
      'mode': 'auto',
      'theme': 'christmas',
      'name': 'الكريسماس',
      'colors': {'primary': '#A61C1C', 'deep': '#14532D', 'accent': '#D4AF37', 'background': '#FFF8EE', 'soft': '#FDE8E8'},
      'banner': {'badge': 'موسم الأعياد', 'title': 'عيد ميلاد مجيد', 'subtitle': '...', 'action': 'اطلب دلوقتي'},
      'decorations': ['snow', 'tree', 'star'],
    });
    expect(christmas.isSeasonal, isTrue);
    expect(christmas.primary, const Color(0xFFA61C1C));
    expect(christmas.bannerTitle, 'عيد ميلاد مجيد');
    expect(appTheme(christmas).scaffoldBackgroundColor, const Color(0xFFFFF8EE));

    final ramadan = ServerUiTheme.fromJson({
      'mode': 'ramadan',
      'theme': 'ramadan',
      'colors': {'primary': 'bad'},
      'banner': {},
      'decorations': ['crescent', 'lantern'],
    });
    expect(ramadan.isSeasonal, isTrue);
    // لون غلط أو بانر ناقص يرجع للعادي بدل ما يكسر التطبيق.
    expect(ramadan.primary, ServerUiTheme.normal.primary);
    expect(ramadan.bannerTitle, ServerUiTheme.normal.bannerTitle);

    final eid = ServerUiTheme.fromJson({
      'mode': 'eid',
      'theme': 'eid',
      'name': 'العيد',
      'pattern': 'confetti',
      'animation': {
        'heroUrl': 'https://assets-v2.lottiefiles.com/a/x/eid.json',
        'overlayUrl': 'http://insecure.example/eid.json',
      },
      'decorations': ['confetti', 'fireworks'],
    });
    expect(eid.isSeasonal, isTrue);
    expect(eid.pattern, 'confetti');
    expect(eid.animationUrl, contains('lottiefiles.com'));
    expect(eid.overlayAnimationUrl, isNull);
  });

  testWidgets('seasonal decorations render, normal renders nothing',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: SeasonalDecorations(theme: ServerUiTheme.normal)),
    ));
    expect(find.byType(CustomPaint), findsNothing);

    final ramadan = ServerUiTheme.fromJson({
      'mode': 'ramadan',
      'theme': 'ramadan',
      'decorations': ['crescent', 'lantern', 'star'],
    });
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SeasonalDecorations(theme: ramadan)),
    ));
    expect(find.byType(CustomPaint), findsOneWidget);
  });
}
