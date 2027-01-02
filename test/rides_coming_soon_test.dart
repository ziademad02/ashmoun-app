import 'package:ashmoun_app/screens/rides_coming_soon_screen.dart';
import 'package:ashmoun_app/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('rides card opens coming soon explanation without booking',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: const Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: RidesComingSoonCard(),
            ),
          ),
        ),
      ),
    );

    expect(find.text('توصيل الناس'), findsOneWidget);
    expect(find.text('قريبًا'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byType(RidesComingSoonCard));
    await tester.pumpAndSettle();

    expect(find.text('مشوارك في أشمون هيبقى أسهل'), findsOneWidget);
    expect(find.text('هتشتغل إزاي؟'), findsOneWidget);
    expect(find.text('حدد مشوارك'), findsOneWidget);
    expect(find.text('السواق يقبل'), findsOneWidget);
    expect(find.textContaining('الحجز لسه مش شغال'), findsOneWidget);

    final button = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(button.onPressed, isNull);
    expect(find.text('الحجز هيفتح قريبًا'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
