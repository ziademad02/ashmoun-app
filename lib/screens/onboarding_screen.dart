import 'package:flutter/material.dart';
import '../theme.dart';
import '../widgets.dart';
import 'login_screen.dart';

// صفحتان تعريفيتان بعد شاشة البداية وقبل تسجيل الدخول:
// الأولى عن الطلب والتوصيل والتتبع، والتانية عن المحلات والخدمات والتقييمات.
// التنقل بالسحب أو زرار «التالي»، و«تخطي» يدخل على تسجيل الدخول على طول.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;

  static const _pages = [
    _OnboardingData(
      title: 'اطلب.. وتابع طلبك لحد باب البيت',
      subtitle:
          'اختار من السوبر ماركت والصيدليات والمطاعم، أكد طلبك، وشوف حالته خطوة بخطوة لحد ما يوصلك.',
      features: [
        (Icons.shopping_basket_outlined, 'طلب سهل وسريع'),
        (Icons.delivery_dining_rounded, 'توصيل لحد عندك'),
        (Icons.route_outlined, 'تتبع على الخريطة'),
      ],
    ),
    _OnboardingData(
      title: 'كل محلات وخدمات أشمون في مكان واحد',
      subtitle:
          'دور على اللي محتاجه، قارن بين الأماكن بالتقييمات والتعليقات، وكلم أي خدمة مكالمة أو واتساب.',
      features: [
        (Icons.storefront_outlined, 'محلات وخدمات'),
        (Icons.star_rounded, 'تقييمات وتعليقات'),
        (Icons.call_outlined, 'مكالمة وواتساب'),
      ],
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _goLogin() {
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (_, __, ___) => const LoginScreen(),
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
  }

  void _next() {
    if (_page == _pages.length - 1) {
      _goLogin();
      return;
    }
    _controller.nextPage(
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final last = _page == _pages.length - 1;
    return Scaffold(
      backgroundColor: kCream,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  const AppLogo(size: 38, onGreen: false),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'أشمون في جيبك',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: kGreenDeep,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _goLogin,
                    child: const Text(
                      'تخطي',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: kGreenDark,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _pages.length,
                onPageChanged: (index) => setState(() => _page = index),
                itemBuilder: (context, index) => _OnboardingPage(
                  data: _pages[index],
                  illustration: index == 0
                      ? const _DeliveryIllustration()
                      : const _ShopsIllustration(),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < _pages.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOut,
                          width: i == _page ? 28 : 9,
                          height: 9,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            color: i == _page ? kGreen : kMint,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: _next,
                    icon: Icon(
                      last
                          ? Icons.login_rounded
                          : Icons.arrow_back_rounded,
                      size: 22,
                    ),
                    label: Text(
                      last ? 'ابدأ دلوقتي' : 'التالي',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingData {
  final String title;
  final String subtitle;
  final List<(IconData, String)> features;

  const _OnboardingData({
    required this.title,
    required this.subtitle,
    required this.features,
  });
}

class _OnboardingPage extends StatelessWidget {
  final _OnboardingData data;
  final Widget illustration;

  const _OnboardingPage({required this.data, required this.illustration});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxHeight < 560;
        final narrow = constraints.maxWidth < 360;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, compact ? 8 : 18, 20, 12),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: constraints.maxHeight - (compact ? 20 : 30),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  height: compact ? 218 : 300,
                  width: double.infinity,
                  child: illustration,
                ),
                SizedBox(height: compact ? 16 : 26),
                Text(
                  data.title,
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: narrow ? 25 : 29,
                    fontWeight: FontWeight.w900,
                    color: kGreenDeep,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  data.subtitle,
                  textAlign: TextAlign.center,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15.5,
                    color: kMuted,
                    height: 1.65,
                  ),
                ),
                SizedBox(height: compact ? 16 : 22),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (icon, label) in data.features)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: kLine),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(icon, size: 19, color: kGreen),
                            const SizedBox(width: 6),
                            Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: kInk,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// رسمة الصفحة الأولى: خريطة وطريق من المحل للبيت واسكوتر توصيل.
class _DeliveryIllustration extends StatelessWidget {
  const _DeliveryIllustration();

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 18 * (1 - value)),
          child: child,
        ),
      ),
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF12805C), Color(0xFF06402B)],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(34),
          boxShadow: kShadow,
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const CustomPaint(painter: _RoutePainter()),
            const Positioned(
              top: 24,
              right: 24,
              child: _PinBadge(
                icon: Icons.storefront_rounded,
                label: 'المحل',
              ),
            ),
            const Positioned(
              bottom: 24,
              left: 24,
              child: _PinBadge(
                icon: Icons.home_rounded,
                label: 'بيتك',
                gold: true,
              ),
            ),
            const Center(
              child: CircleAvatar(
                radius: 43,
                backgroundColor: Colors.white,
                child: Icon(
                  Icons.delivery_dining_rounded,
                  size: 52,
                  color: kGreen,
                ),
              ),
            ),
            const Positioned(
              top: 24,
              left: 24,
              child: _StatusPill(
                icon: Icons.route_outlined,
                text: 'طلبك في الطريق',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// رسمة الصفحة التانية: كروت محلات وخدمات مع نجوم التقييم.
class _ShopsIllustration extends StatelessWidget {
  const _ShopsIllustration();

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 18 * (1 - value)),
          child: child,
        ),
      ),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFF4E8CC), Color(0xFFDFF0E4)],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(34),
          border: Border.all(color: kLine),
          boxShadow: kShadow,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxHeight < 265;
            return Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _ShopPreviewCard(
                  compact: compact,
                  icon: Icons.shopping_basket_rounded,
                  title: 'سوبر ماركت',
                  subtitle: 'طلبات البيت والتوصيل',
                  rating: '4.9',
                ),
                SizedBox(height: compact ? 10 : 14),
                _ShopPreviewCard(
                  compact: compact,
                  icon: Icons.medical_services_rounded,
                  title: 'صيدلية',
                  subtitle: 'دواء واحتياجات يومية',
                  rating: '4.8',
                ),
                SizedBox(height: compact ? 10 : 14),
                _ShopPreviewCard(
                  compact: compact,
                  icon: Icons.handyman_rounded,
                  title: 'خدمات وصيانة',
                  subtitle: 'مكالمة أو واتساب على طول',
                  rating: '5.0',
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ShopPreviewCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String rating;
  final bool compact;

  const _ShopPreviewCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.rating,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 14, vertical: compact ? 7 : 11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: kLine),
      ),
      child: Row(
        children: [
          Container(
            width: compact ? 36 : 46,
            height: compact ? 36 : 46,
            decoration: BoxDecoration(
              color: kGreenSoft,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(icon, color: kGreenDark, size: compact ? 22 : 26),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w900,
                    color: kInk,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5, color: kMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(
              color: kGoldSoft,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.star_rounded, size: 17, color: kGold),
                const SizedBox(width: 3),
                Text(
                  rating,
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: kInk,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PinBadge extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool gold;

  const _PinBadge({
    required this.icon,
    required this.label,
    this.gold = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(
          radius: 25,
          backgroundColor: gold ? kGoldSoft : Colors.white,
          child: Icon(icon, color: kGreenDark, size: 27),
        ),
        const SizedBox(height: 5),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w900,
              color: kGreenDeep,
            ),
          ),
        ),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  final IconData icon;
  final String text;

  const _StatusPill({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: kGreen),
          const SizedBox(width: 6),
          Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w900,
              color: kGreenDeep,
            ),
          ),
        ],
      ),
    );
  }
}

class _RoutePainter extends CustomPainter {
  const _RoutePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = Colors.white.withValues(alpha: 0.09)
      ..strokeWidth = 1;
    for (var x = 28.0; x < size.width; x += 42) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var y = 28.0; y < size.height; y += 42) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    final route = Path()
      ..moveTo(size.width - 52, 58)
      ..cubicTo(
        size.width * 0.72,
        size.height * 0.18,
        size.width * 0.68,
        size.height * 0.72,
        size.width * 0.5,
        size.height * 0.5,
      )
      ..cubicTo(
        size.width * 0.34,
        size.height * 0.3,
        size.width * 0.3,
        size.height * 0.78,
        52,
        size.height - 58,
      );
    final routePaint = Paint()
      ..color = kGoldSoft
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(route, routePaint);

    final dotPaint = Paint()..color = Colors.white;
    for (final point in [
      Offset(size.width * 0.76, size.height * 0.34),
      Offset(size.width * 0.5, size.height * 0.5),
      Offset(size.width * 0.27, size.height * 0.68),
    ]) {
      canvas.drawCircle(point, 5, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
