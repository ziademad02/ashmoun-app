import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme.dart';
import '../api_service.dart';
import '../widgets.dart';
import 'app_shell.dart';
import 'onboarding_screen.dart';

// شاشة البداية زي الصورة بالظبط: أخضر، دبوس الشعار، «أشمون في جيبك»،
// مدينة ونخيل وكوبري واسكوتر توصيل، وتحت كريمي «كل أشمون.. في مكان واحد».
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  Timer? _timer;
  late final AnimationController _intro;
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _intro = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..forward();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _timer = Timer(const Duration(milliseconds: 3000), () async {
      final user = await Api.restoreSession();
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 550),
          pageBuilder: (_, __, ___) =>
              user == null
                  ? const OnboardingScreen()
                  : AppShell(key: ValueKey('shell-${user.role}-${user.id}-${user.shopId}'), user: user),
          transitionsBuilder: (_, anim, __, child) => FadeTransition(
            opacity: anim,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.04),
                end: Offset.zero,
              ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOut)),
              child: child,
            ),
          ),
        ),
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _intro.dispose();
    _pulse.dispose();
    super.dispose();
  }

  Animation<double> _part(double begin, double end, [Curve curve = Curves.easeOutCubic]) {
    return CurvedAnimation(
      parent: _intro,
      curve: Interval(begin, end, curve: curve),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final compact = size.height < 680;
    final narrow = size.width < 360;
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF0E8A5A), Color(0xFF0B6B45), Color(0xFF06402B)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // نخيل خفيف على الجوانب زي المرجع
            const Positioned.fill(child: CustomPaint(painter: _PalmsPainter())),
            SafeArea(
              bottom: false,
              child: Column(
                children: [
                  SizedBox(height: compact ? 18 : 42),
                  FadeTransition(
                    opacity: _part(0, 0.45),
                    child: ScaleTransition(
                      scale: Tween<double>(begin: 0.72, end: 1).animate(
                          _part(0, 0.55, Curves.easeOutBack)),
                      child: AppLogo(size: narrow ? 96 : 112),
                    ),
                  ),
                  const SizedBox(height: 14),
                  FadeTransition(
                    opacity: _part(0.18, 0.65),
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.25),
                        end: Offset.zero,
                      ).animate(_part(0.18, 0.7)),
                      child: Column(
                        children: [
                          Text(
                            'أشمون',
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: narrow ? 46 : 54,
                              fontWeight: FontWeight.w900,
                              height: 1.05,
                            ),
                          ),
                          Text(
                            'في جيبك',
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: const Color(0xFFF3E3B3),
                              fontSize: narrow ? 36 : 42,
                              fontWeight: FontWeight.w900,
                              height: 1.12,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'ASHMOUN IN YOUR POCKET',
                            textDirection: TextDirection.ltr,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 2.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(),
                  // المدينة والكوبري والنهر
                  FadeTransition(
                    opacity: _part(0.35, 0.85),
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.18),
                        end: Offset.zero,
                      ).animate(_part(0.35, 0.9)),
                      child: SizedBox(
                        height: compact ? 132 : 176,
                        width: double.infinity,
                        child: const CustomPaint(painter: _CityPainter()),
                      ),
                    ),
                  ),
                  // موجة كريمي تحت + اسكوتر + عبارة + نقاط
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: double.infinity,
                        padding: EdgeInsets.fromLTRB(
                            24, compact ? 34 : 44, 24, 26),
                        decoration: const BoxDecoration(
                          color: kCream,
                          borderRadius:
                              BorderRadius.vertical(top: Radius.elliptical(220, 44)),
                        ),
                        child: Column(
                          children: [
                            const Text(
                              'كل أشمون .. في مكان واحد',
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                color: kGreenDeep,
                              ),
                            ),
                            const SizedBox(height: 16),
                            AnimatedBuilder(
                              animation: _pulse,
                              builder: (context, _) => Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  _dot(true, _pulse.value),
                                  _dot(false, 1 - _pulse.value),
                                  _dot(false, 0.35),
                                  _dot(false, 0.2),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Positioned(
                        top: compact ? -52 : -66,
                        left: 0,
                        right: 0,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(-0.7, 0),
                            end: Offset.zero,
                          ).animate(_part(0.45, 1, Curves.easeOutCubic)),
                          child: FadeTransition(
                            opacity: _part(0.45, 0.8),
                            child: const Center(child: _Scooter()),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dot(bool active, double pulse) {
    final w = active ? 10 + 8 * pulse : 8.0;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      width: w,
      height: 8,
      margin: const EdgeInsets.symmetric(horizontal: 3),
      decoration: BoxDecoration(
        color: active ? kGreen : kMint,
        borderRadius: BorderRadius.circular(999),
      ),
    );
  }
}

// اسكوتر توصيل مرسوم: صندوق أخضر + جسم + عجلتين.
class _Scooter extends StatelessWidget {
  const _Scooter();
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 150,
      height: 92,
      child: CustomPaint(painter: _ScooterPainter()),
    );
  }
}

class _ScooterPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final green = Paint()..color = const Color(0xFF0B6B45);
    final dark = Paint()..color = const Color(0xFF06402B);
    final light = Paint()..color = const Color(0xFF7FB069);
    final cream = Paint()..color = const Color(0xFFF3E3B3);
    // صندوق التوصيل
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          const Rect.fromLTWH(8, 8, 52, 44), const Radius.circular(8)),
      green,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          const Rect.fromLTWH(8, 8, 52, 12), const Radius.circular(6)),
      dark,
    );
    // شعار صغير على الصندوق
    canvas.drawCircle(const Offset(34, 34), 9, cream);
    canvas.drawCircle(const Offset(34, 32), 4.5, green);
    // جسم الاسكوتر
    final body = Path()
      ..moveTo(48, 62)
      ..quadraticBezierTo(78, 38, 104, 44)
      ..quadraticBezierTo(126, 48, 128, 66)
      ..quadraticBezierTo(104, 76, 70, 74)
      ..quadraticBezierTo(50, 73, 48, 62)
      ..close();
    canvas.drawPath(body, light);
    // كرسي ومقود
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          const Rect.fromLTWH(58, 40, 38, 10), const Radius.circular(6)),
      dark,
    );
    final stem = Paint()
      ..color = dark.color
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(122, 66), const Offset(132, 30), stem);
    canvas.drawLine(const Offset(124, 30), const Offset(140, 28), stem);
    canvas.drawCircle(const Offset(134, 42), 7, cream); // كشاف
    // عجل
    for (final cx in [42.0, 122.0]) {
      canvas.drawCircle(Offset(cx, 78), 14, dark);
      canvas.drawCircle(Offset(cx, 78), 6.5, cream);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// نخيل شفاف على الجوانب.
class _PalmsPainter extends CustomPainter {
  const _PalmsPainter();
  @override
  void paint(Canvas canvas, Size size) {
    void palm(double x, double y, double scale, bool flip) {
      final paint = Paint()
        ..color = Colors.white.withValues(alpha: 0.13)
        ..strokeWidth = 5 * scale
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      final dir = flip ? -1.0 : 1.0;
      canvas.drawLine(Offset(x, y), Offset(x + 14 * dir * scale, y - 120 * scale), paint);
      final top = Offset(x + 14 * dir * scale, y - 120 * scale);
      for (final a in [-2.6, -2.1, -1.55, -1.0, -0.45]) {
        final end = Offset(
          top.dx + math.cos(a) * 72 * scale * dir,
          top.dy + math.sin(a) * 52 * scale + 26 * scale,
        );
        final path = Path()
          ..moveTo(top.dx, top.dy)
          ..quadraticBezierTo(
            top.dx + math.cos(a) * 42 * scale * dir,
            top.dy + math.sin(a) * 44 * scale - 12 * scale,
            end.dx,
            end.dy,
          );
        canvas.drawPath(path, paint);
      }
    }

    palm(size.width * 0.97, size.height * 0.34, 1.15, true);
    palm(size.width * 0.03, size.height * 0.72, 1.0, false);
    palm(size.width * 0.99, size.height * 0.78, 0.8, true);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// مدينة أشمون: مباني كريمي ومآذن وقبة وكوبري فوق نهر ونخيل.
class _CityPainter extends CustomPainter {
  const _CityPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final base = h * 0.86;
    final cream = Paint()..color = const Color(0xFFF3E9D2);
    final sand = Paint()..color = const Color(0xFFE3D2A8);
    final soft = Paint()..color = Colors.white.withValues(alpha: 0.35);
    final gold = Paint()..color = const Color(0xFFC79A3B);

    void building(double x, double bw, double bh, Paint p) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(x, base - bh, bw, bh), const Radius.circular(4)),
        p,
      );
      // شبابيك
      final win = Paint()..color = const Color(0xFF0B6B45).withValues(alpha: 0.35);
      for (var wy = base - bh + 10; wy < base - 12; wy += 16) {
        for (var wx = x + 6; wx < x + bw - 6; wx += 13) {
          canvas.drawRect(Rect.fromLTWH(wx, wy, 5, 7), win);
        }
      }
    }

    void minaret(double cx, double bh) {
      building(cx - 6, 12, bh, cream);
      canvas.drawRect(Rect.fromLTWH(cx - 11, base - bh * 0.74, 22, 6), sand);
      canvas.drawRect(Rect.fromLTWH(cx - 11, base - bh * 0.45, 22, 6), sand);
      final spire = Path()
        ..moveTo(cx - 10, base - bh)
        ..lineTo(cx, base - bh - 34)
        ..lineTo(cx + 10, base - bh)
        ..close();
      canvas.drawPath(spire, cream);
      canvas.drawCircle(Offset(cx, base - bh - 39), 3.5, gold);
    }

    void dome(double cx, double bw, double bh) {
      building(cx - bw / 2, bw, bh, cream);
      final path = Path()
        ..moveTo(cx - bw * 0.44, base - bh)
        ..quadraticBezierTo(cx, base - bh - bw * 0.95, cx + bw * 0.44, base - bh)
        ..close();
      canvas.drawPath(path, sand);
      canvas.drawRect(Rect.fromLTWH(cx - 1.5, base - bh - bw * 0.62, 3, 16), gold);
      canvas.drawCircle(Offset(cx, base - bh - bw * 0.62 - 4), 4, gold);
    }

    void palm(double cx, double bh) {
      final trunk = Paint()
        ..color = const Color(0xFF2E7D5B)
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(cx, base), Offset(cx + 8, base - bh), trunk);
      final leaf = Paint()
        ..color = const Color(0xFF2E7D5B)
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      for (final dx in [-38.0, -22.0, 0.0, 22.0, 38.0]) {
        final path = Path()
          ..moveTo(cx + 8, base - bh)
          ..quadraticBezierTo(cx + 8 + dx * 0.7, base - bh - 22,
              cx + 8 + dx, base - bh + 10);
        canvas.drawPath(path, leaf);
      }
    }

    building(w * 0.03, w * 0.1, h * 0.42, soft);
    building(w * 0.78, w * 0.09, h * 0.52, soft);
    palm(w * 0.07, h * 0.58);
    building(w * 0.13, w * 0.1, h * 0.4, cream);
    minaret(w * 0.29, h * 0.74);
    dome(w * 0.45, w * 0.2, h * 0.34);
    building(w * 0.58, w * 0.09, h * 0.5, cream);
    building(w * 0.69, w * 0.07, h * 0.38, sand);
    minaret(w * 0.81, h * 0.64);
    building(w * 0.87, w * 0.1, h * 0.44, cream);
    palm(w * 0.96, h * 0.54);

    // نهر
    final river = Paint()..color = const Color(0xFF7FB3A3).withValues(alpha: 0.85);
    canvas.drawRect(Rect.fromLTWH(0, base, w, h - base), river);
    // كوبري بقوس
    final bridge = Paint()
      ..color = const Color(0xFFF3E9D2)
      ..strokeWidth = 7
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final arch = Path()
      ..moveTo(w * 0.16, base + 4)
      ..quadraticBezierTo(w * 0.5, base - h * 0.16, w * 0.84, base + 4);
    canvas.drawPath(arch, bridge);
    for (var i = 0; i <= 6; i++) {
      final x = w * (0.2 + i * 0.1);
      canvas.drawLine(Offset(x, base - h * 0.05), Offset(x, base + 8),
          Paint()..color = const Color(0xFFF3E9D2)..strokeWidth = 3);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
