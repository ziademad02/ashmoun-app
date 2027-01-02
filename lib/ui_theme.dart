import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

// Server-driven UI: السيرفر يبعت الثيم (عادي/كريسماس/رمضان/عيد) والبانر
// والألوان ورابط أنيميشن LottieFiles المجاني، مع زينة Flutter من عندنا، والتطبيق يعرضها من غير تحديث APK.
// الافتراضي دائمًا الثيم العادي البسيط لحد ما السيرفر يقول غير كده.
class ServerUiTheme {
  final String mode; // normal | auto | christmas | ramadan | eid (اختيار الأدمن)
  final String theme; // الثيم الفعلي المعروض
  final String name;
  final Color primary;
  final Color deep;
  final Color accent;
  final Color background;
  final Color surface;
  final Color soft;
  final String bannerBadge;
  final String bannerTitle;
  final String bannerSubtitle;
  final String bannerAction;
  final List<String> decorations;
  final String pattern;
  final String? animationUrl;
  final String? overlayAnimationUrl;

  const ServerUiTheme({
    required this.mode,
    required this.theme,
    required this.name,
    required this.primary,
    required this.deep,
    required this.accent,
    required this.background,
    required this.surface,
    required this.soft,
    required this.bannerBadge,
    required this.bannerTitle,
    required this.bannerSubtitle,
    required this.bannerAction,
    required this.decorations,
    this.pattern = 'none',
    this.animationUrl,
    this.overlayAnimationUrl,
  });

  bool get isSeasonal =>
      theme == 'christmas' || theme == 'ramadan' || theme == 'eid';

  static const normal = ServerUiTheme(
    mode: 'normal',
    theme: 'normal',
    name: 'العادي',
    primary: Color(0xFF0B6B45),
    deep: Color(0xFF06402B),
    accent: Color(0xFFC79A3B),
    background: Color(0xFFFBF6EA),
    surface: Colors.white,
    soft: Color(0xFFDFF0E4),
    bannerBadge: 'أشمون في جيبك',
    bannerTitle: 'محلات وخدمات أشمون في مكان واحد',
    bannerSubtitle: 'اطلب وتابع طلبك لحد باب البيت',
    bannerAction: 'اطلب دلوقتي',
    decorations: [],
  );

  static Color _color(dynamic value, Color fallback) {
    final raw = value?.toString().replaceAll('#', '').trim() ?? '';
    if (raw.length != 6) return fallback;
    final parsed = int.tryParse(raw, radix: 16);
    return parsed == null ? fallback : Color(0xFF000000 | parsed);
  }

  factory ServerUiTheme.fromJson(Map<String, dynamic> json) {
    final colors = (json['colors'] as Map?)?.cast<String, dynamic>() ?? {};
    final banner = (json['banner'] as Map?)?.cast<String, dynamic>() ?? {};
    final animation =
        (json['animation'] as Map?)?.cast<String, dynamic>() ?? {};
    String text(dynamic v, String fallback) =>
        (v?.toString().trim().isNotEmpty ?? false) ? v.toString().trim() : fallback;
    String? url(dynamic v) {
      final raw = v?.toString().trim() ?? '';
      return raw.startsWith('https://') ? raw : null;
    }
    return ServerUiTheme(
      mode: text(json['mode'], 'normal'),
      theme: text(json['theme'] ?? json['id'], 'normal'),
      name: text(json['name'], normal.name),
      primary: _color(colors['primary'], normal.primary),
      deep: _color(colors['deep'], normal.deep),
      accent: _color(colors['accent'], normal.accent),
      background: _color(colors['background'], normal.background),
      surface: _color(colors['surface'], normal.surface),
      soft: _color(colors['soft'], normal.soft),
      bannerBadge: text(banner['badge'], normal.bannerBadge),
      bannerTitle: text(banner['title'], normal.bannerTitle),
      bannerSubtitle: text(banner['subtitle'], normal.bannerSubtitle),
      bannerAction: text(banner['action'], normal.bannerAction),
      decorations: ((json['decorations'] ?? []) as List)
          .map((e) => e.toString())
          .toList(),
      pattern: text(json['pattern'], 'none'),
      animationUrl: url(animation['heroUrl']),
      overlayAnimationUrl: url(animation['overlayUrl']),
    );
  }
}


/// أنيميشن LottieFiles من رابط السيرفر، ولو النت وقع يرجع لأيقونة موسمية.
class SeasonalLottie extends StatelessWidget {
  final ServerUiTheme theme;
  final double size;
  final bool overlay;
  const SeasonalLottie({super.key, required this.theme, this.size = 118, this.overlay = false});

  IconData get _fallbackIcon => switch (theme.theme) {
        'ramadan' => Icons.lightbulb_outline_rounded,
        'eid' => Icons.nightlight_round,
        _ => Icons.park_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final url = overlay ? theme.overlayAnimationUrl : theme.animationUrl;
    final fallback = Center(child: Icon(_fallbackIcon, color: theme.accent, size: size * 0.52));
    if (url == null || url.isEmpty) return fallback;
    return Lottie.network(
      url,
      width: size,
      height: size,
      fit: BoxFit.contain,
      repeat: true,
      animate: !MediaQuery.disableAnimationsOf(context),
      errorBuilder: (_, __, ___) => fallback,
      frameBuilder: (context, child, composition) => composition == null ? fallback : child,
    );
  }
}

/// زينة Flutter من عندنا: ثلج وأسلاك نور للكريسماس، فوانيس بتتهز
/// ونجوم لرمضان، وكونفيتي ونجوم للعيد. ما تعطلش اللمس.
class SeasonalDecorations extends StatefulWidget {
  final ServerUiTheme theme;
  const SeasonalDecorations({super.key, required this.theme});
  @override
  State<SeasonalDecorations> createState() => _SeasonalDecorationsState();
}

class _SeasonalDecorationsState extends State<SeasonalDecorations>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: const Duration(seconds: 9));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(SeasonalDecorations oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final animate = widget.theme.isSeasonal &&
        !MediaQuery.disableAnimationsOf(context);
    if (animate && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!animate) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.theme.isSeasonal) return const SizedBox.shrink();
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => CustomPaint(
          painter: _SeasonalPainter(theme: widget.theme, progress: _controller.value),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _SeasonalPainter extends CustomPainter {
  final ServerUiTheme theme;
  final double progress;
  const _SeasonalPainter({required this.theme, required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    switch (theme.theme) {
      case 'christmas':
        _snow(canvas, size);
        _stringLights(canvas, size);
      case 'ramadan':
        _hangingLanterns(canvas, size);
        _stars(canvas, size, 16);
      case 'eid':
        _confetti(canvas, size);
        _stars(canvas, size, 20);
    }
  }

  void _snow(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white.withValues(alpha: 0.82);
    for (var i = 0; i < 34; i++) {
      final seed = i * 37.17;
      final x = ((seed * 13.7) % 100) / 100 * size.width +
          math.sin(progress * math.pi * 2 + seed) * 10;
      final y = ((seed % 100) / 100 + progress * (0.35 + (i % 5) * 0.08)) % 1.08 * size.height - 18;
      canvas.drawCircle(Offset(x, y), 1.6 + (i % 4) * 0.75, paint);
    }
  }

  void _stringLights(Canvas canvas, Size size) {
    final wire = Paint()
      ..color = theme.deep.withValues(alpha: 0.35)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    final colors = [theme.primary, theme.accent, const Color(0xFF2E7D32)];
    for (var row = 0; row < 2; row++) {
      final top = 4.0 + row * 18;
      final path = Path()..moveTo(-8, top);
      for (var x = 0.0; x <= size.width + 40; x += 40) {
        path.quadraticBezierTo(x + 20, top + 18, x + 40, top);
      }
      canvas.drawPath(path, wire);
      for (var i = 0; i < 12; i++) {
        final x = (i + 0.5) * size.width / 12;
        final sway = math.sin(progress * math.pi * 2 + i) * 2;
        final glow = (0.55 + 0.45 * math.sin(progress * math.pi * 4 + i * 1.7)).clamp(0.25, 1.0);
        canvas.drawCircle(Offset(x + sway, top + 15), 3.4,
            Paint()..color = colors[i % colors.length].withValues(alpha: glow));
      }
    }
  }

  void _hangingLanterns(Canvas canvas, Size size) {
    for (var i = 0; i < 5; i++) {
      final x = (i + 0.5) * size.width / 5;
      final length = 34.0 + (i % 3) * 18;
      final sway = math.sin(progress * math.pi * 2 + i * 1.3) * 7;
      final center = Offset(x + sway, length + 16);
      canvas.drawLine(Offset(x, 0), center + const Offset(0, -14),
          Paint()..color = theme.accent.withValues(alpha: 0.65)..strokeWidth = 1.3);
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: center, width: 20, height: 30), const Radius.circular(9)),
          Paint()..color = theme.accent.withValues(alpha: 0.92));
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: center, width: 11, height: 20), const Radius.circular(6)),
          Paint()..color = const Color(0xFFFFE9A8).withValues(alpha: 0.95));
      canvas.drawCircle(center + const Offset(0, -18), 3,
          Paint()..color = theme.deep.withValues(alpha: 0.8));
    }
  }

  void _confetti(Canvas canvas, Size size) {
    final colors = [theme.primary, theme.accent, const Color(0xFFD96C4A), const Color(0xFF3E7CB1)];
    for (var i = 0; i < 38; i++) {
      final seed = i * 29.31;
      final x = ((seed * 11.3) % 100) / 100 * size.width +
          math.sin(progress * math.pi * 2 + seed) * 14;
      final y = ((seed % 100) / 100 + progress * (0.45 + (i % 4) * 0.1)) % 1.1 * size.height - 20;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(progress * math.pi * 4 + seed);
      canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(-4, -2, 8, 4), const Radius.circular(2)),
          Paint()..color = colors[i % colors.length].withValues(alpha: 0.78));
      canvas.restore();
    }
  }

  void _stars(Canvas canvas, Size size, int count) {
    for (var i = 0; i < count; i++) {
      final seed = i * 43.7;
      final x = ((seed * 7.9) % 100) / 100 * size.width;
      final y = 18 + ((seed % 100) / 100) * size.height * 0.34;
      final twinkle = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(progress * math.pi * 4 + seed));
      final center = Offset(x, y);
      final radius = 3.2 + (i % 3);
      final path = Path();
      for (var j = 0; j < 8; j++) {
        final r = j.isEven ? radius : radius * 0.42;
        final angle = j * math.pi / 4 - math.pi / 2;
        final point = center + Offset(math.cos(angle) * r, math.sin(angle) * r);
        j == 0 ? path.moveTo(point.dx, point.dy) : path.lineTo(point.dx, point.dy);
      }
      canvas.drawPath(path..close(), Paint()..color = theme.accent.withValues(alpha: twinkle));
    }
  }

  @override
  bool shouldRepaint(_SeasonalPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.theme != theme;
}
