import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../theme.dart';
import '../widgets.dart';

// صفحة المطوّرين: بتتفتح من قسم «المطورون» تحت في شاشة تسجيل الدخول.
// أسماء وأفاتار مرسوم لكل واحد، وتحت شرح فكرة التطبيق وليه اتعمل،
// والدخول بأنيميشن متدرج (staggered) عنصر ورا التاني.
class DevelopersScreen extends StatefulWidget {
  const DevelopersScreen({super.key});

  @override
  State<DevelopersScreen> createState() => _DevelopersScreenState();
}

class _DevelopersScreenState extends State<DevelopersScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  static const _developers = [
    (
      name: 'زياد عماد',
      initial: 'ز',
      role: 'مطوّر تطبيق أشمون في جيبك',
      colors: [Color(0xFF12805C), Color(0xFF06402B)],
      accent: kGold,
    ),
    (
      name: 'محمد أشرف',
      initial: 'م',
      role: 'مطوّر تطبيق أشمون في جيبك',
      colors: [Color(0xFFC79A3B), Color(0xFF8A6A1F)],
      accent: kGreen,
    ),
  ];

  static const _features = [
    (
      icon: Icons.delivery_dining_rounded,
      title: 'طلب وتوصيل',
      text: 'سوبر ماركت وصيدليات ومطاعم توصلك لحد باب البيت.',
    ),
    (
      icon: Icons.map_rounded,
      title: 'تتبع على الخريطة',
      text: 'شوف طلبك وهو بيتحرك لحد ما يوصلك.',
    ),
    (
      icon: Icons.star_rounded,
      title: 'تقييمات وتعليقات',
      text: 'اعرف أحسن مكان من تجارب الناس قبلك.',
    ),
    (
      icon: Icons.storefront_rounded,
      title: 'كل الخدمات في مكان واحد',
      text: 'محلات وخدمات أشمون، مكالمة أو واتساب على طول.',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        _controller.value = 1;
      } else {
        _controller.forward();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // كل عنصر يدخل في وقته: يطلع من تحت ويظهر تدريجي.
  Widget _staggered(int index, Widget child) {
    final start = (index * 0.11).clamp(0.0, 0.75);
    final animation = CurvedAnimation(
      parent: _controller,
      curve: Interval(start, math.min(start + 0.45, 1.0),
          curve: Curves.easeOutCubic),
    );
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.12),
          end: Offset.zero,
        ).animate(animation),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kCream,
      appBar: AppBar(
        title: const Text('المطورون'),
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_forward_rounded),
          tooltip: 'رجوع',
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final narrow = constraints.maxWidth < 360;
            final sidePadding = narrow ? 14.0 : 20.0;
            var step = 0;
            return ListView(
              padding: EdgeInsets.fromLTRB(sidePadding, 12, sidePadding, 32),
              children: [
                _staggered(step++, _hero(narrow)),
                const SizedBox(height: 26),
                _staggered(
                  step++,
                  const _SectionTitle(
                    icon: Icons.groups_rounded,
                    title: 'فريق تطوير التطبيق',
                  ),
                ),
                const SizedBox(height: 14),
                for (final dev in _developers) ...[
                  _staggered(
                    step++,
                    _DeveloperCard(
                      name: dev.name,
                      initial: dev.initial,
                      role: dev.role,
                      colors: dev.colors,
                      accent: dev.accent,
                      narrow: narrow,
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                const SizedBox(height: 12),
                _staggered(
                  step++,
                  const _SectionTitle(
                    icon: Icons.lightbulb_rounded,
                    title: 'فكرة التطبيق.. وليه اتعمل؟',
                  ),
                ),
                const SizedBox(height: 14),
                _staggered(step++, const _IdeaCard()),
                const SizedBox(height: 26),
                _staggered(
                  step++,
                  const _SectionTitle(
                    icon: Icons.auto_awesome_rounded,
                    title: 'التطبيق بيقدم لك إيه؟',
                  ),
                ),
                const SizedBox(height: 14),
                _staggered(step++, _featuresGrid(narrow)),
                const SizedBox(height: 26),
                _staggered(step++, const _ClosingCard()),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _hero(bool narrow) {
    return Container(
      padding: EdgeInsets.fromLTRB(22, narrow ? 20 : 26, 22, 24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF12805C), Color(0xFF06402B)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(30),
        boxShadow: kShadow,
      ),
      child: Column(
        children: [
          // الشعار بيكبر بهدوء وهو داخل.
          ScaleTransition(
            scale: Tween<double>(begin: 0.7, end: 1).animate(
              CurvedAnimation(
                parent: _controller,
                curve: const Interval(0, 0.5, curve: Curves.easeOutBack),
              ),
            ),
            child: AppLogo(size: narrow ? 60 : 72),
          ),
          const SizedBox(height: 12),
          Text(
            'أشمون في جيبك',
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: narrow ? 23 : 27,
              fontWeight: FontWeight.w900,
              color: Colors.white,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'كل أشمون.. في مكان واحد',
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: kGoldSoft,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _featuresGrid(bool narrow) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _features.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: narrow ? 0.82 : 0.95,
      ),
      itemBuilder: (context, i) {
        final feature = _features[i];
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: kLine),
            boxShadow: kShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: const BoxDecoration(
                  color: kGreenSoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(feature.icon, color: kGreenDark, size: 23),
              ),
              const SizedBox(height: 10),
              Text(
                feature.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: kInk,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 4),
              Expanded(
                child: Text(
                  feature.text,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: kMuted,
                    height: 1.55,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final IconData icon;
  final String title;

  const _SectionTitle({required this.icon, required this.title});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: const BoxDecoration(
            color: kGoldSoft,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: Color(0xFF7A5A12), size: 21),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: kGreenDeep,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}

class _DeveloperCard extends StatelessWidget {
  final String name;
  final String initial;
  final String role;
  final List<Color> colors;
  final Color accent;
  final bool narrow;

  const _DeveloperCard({
    required this.name,
    required this.initial,
    required this.role,
    required this.colors,
    required this.accent,
    required this.narrow,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(narrow ? 14 : 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: kLine),
        boxShadow: kShadow,
      ),
      child: Row(
        children: [
          _DeveloperAvatar(
            initial: initial,
            colors: colors,
            accent: accent,
            size: narrow ? 62 : 72,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: narrow ? 18 : 20,
                    fontWeight: FontWeight.w900,
                    color: kInk,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  role,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: kMuted,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Icon(Icons.code_rounded, color: accent, size: 26),
        ],
      ),
    );
  }
}

// أفاتار مرسوم بالكود: دايرة بتدرج لوني فيها شخص، وشارة صغيرة بحرف الاسم.
class _DeveloperAvatar extends StatelessWidget {
  final String initial;
  final List<Color> colors;
  final Color accent;
  final double size;

  const _DeveloperAvatar({
    required this.initial,
    required this.colors,
    required this.accent,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: colors,
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              border: Border.all(color: kGoldSoft, width: 2.5),
              boxShadow: kShadow,
            ),
            child: ClipOval(
              child: CustomPaint(
                painter: _AvatarPainter(accent: accent),
                size: Size(size, size),
              ),
            ),
          ),
          PositionedDirectional(
            end: -2,
            bottom: -2,
            child: Container(
              width: size * 0.38,
              height: size * 0.38,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: kLine),
                boxShadow: kShadow,
              ),
              alignment: Alignment.center,
              child: Text(
                initial,
                maxLines: 1,
                style: TextStyle(
                  fontSize: size * 0.22,
                  fontWeight: FontWeight.w900,
                  color: kGreenDark,
                  height: 1,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AvatarPainter extends CustomPainter {
  final Color accent;

  const _AvatarPainter({required this.accent});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final skin = Paint()..color = const Color(0xFFF4E8CC);
    final shirt = Paint()..color = Colors.white.withValues(alpha: 0.92);
    final detail = Paint()..color = accent;

    // الرأس
    canvas.drawCircle(Offset(w * 0.5, h * 0.40), w * 0.185, skin);
    // الشعر
    canvas.drawArc(
      Rect.fromCircle(center: Offset(w * 0.5, h * 0.385), radius: w * 0.19),
      math.pi * 1.02,
      math.pi * 0.96,
      true,
      Paint()..color = const Color(0xFF1A2E25),
    );
    // الكتفين والقميص
    final body = Path()
      ..moveTo(w * 0.14, h)
      ..quadraticBezierTo(w * 0.18, h * 0.70, w * 0.5, h * 0.68)
      ..quadraticBezierTo(w * 0.82, h * 0.70, w * 0.86, h)
      ..close();
    canvas.drawPath(body, shirt);
    // ياقة بلون مميز
    final collar = Path()
      ..moveTo(w * 0.42, h * 0.685)
      ..lineTo(w * 0.5, h * 0.79)
      ..lineTo(w * 0.58, h * 0.685)
      ..lineTo(w * 0.54, h * 0.665)
      ..lineTo(w * 0.5, h * 0.73)
      ..lineTo(w * 0.46, h * 0.665)
      ..close();
    canvas.drawPath(collar, detail);
    // نقطتين زينة في الخلفية
    canvas.drawCircle(
        Offset(w * 0.20, h * 0.24), w * 0.035, Paint()..color = kGoldSoft);
    canvas.drawCircle(
        Offset(w * 0.82, h * 0.30), w * 0.028, Paint()..color = kGoldSoft);
  }

  @override
  bool shouldRepaint(_AvatarPainter oldDelegate) =>
      oldDelegate.accent != accent;
}

class _IdeaCard extends StatelessWidget {
  const _IdeaCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: kLine),
        boxShadow: kShadow,
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'أشمون مدينة فيها كل حاجة، بس الوصول ليها كان بياخد وقت ومجهود: تلف وتسأل وتتصل، ومش عارف مين الأحسن ولا الطلب وصل لفين.',
            style: TextStyle(fontSize: 15, color: kInk, height: 1.75),
          ),
          SizedBox(height: 12),
          Text(
            'عشان كده عملنا «أشمون في جيبك»: تطبيق واحد يجمع محلات وخدمات المدينة، تطلب من السوبر ماركت والصيدلية والمطعم ويوصلك لحد البيت، وتتابع طلبك على الخريطة، وتشوف تقييمات الناس قبل ما تختار. والخدمات اللي مفيهاش توصيل تقدر تكلمها مكالمة أو واتساب على طول.',
            style: TextStyle(fontSize: 15, color: kInk, height: 1.75),
          ),
          SizedBox(height: 12),
          Text(
            'الهدف بسيط: نوفر وقت أهل أشمون، ونساعد محلات وخدمات المدينة توصل لناس أكتر.',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: kGreenDark,
              height: 1.75,
            ),
          ),
        ],
      ),
    );
  }
}

class _ClosingCard extends StatelessWidget {
  const _ClosingCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        color: kGreenSoft,
        borderRadius: BorderRadius.circular(24),
      ),
      child: const Row(
        children: [
          Icon(Icons.favorite_rounded, color: kGreen, size: 26),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'اتعمل بحب لأهل أشمون، من زياد عماد ومحمد أشرف.',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: kGreenDeep,
                height: 1.6,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
