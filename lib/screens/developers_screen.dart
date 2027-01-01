import 'package:flutter/material.dart';
import '../theme.dart';
import '../widgets.dart';

// صفحة المطوّرين: بتتفتح من قسم «المطورون» تحت في شاشة تسجيل الدخول.
class DevelopersScreen extends StatelessWidget {
  const DevelopersScreen({super.key});

  static const developers = [
    ('زياد عماد', 'ز'),
    ('محمد أشرف', 'م'),
  ];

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
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(22, 26, 22, 24),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF12805C), Color(0xFF06402B)],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                borderRadius: BorderRadius.circular(30),
                boxShadow: kShadow,
              ),
              child: const Column(
                children: [
                  AppLogo(size: 72),
                  SizedBox(height: 12),
                  Text(
                    'أشمون في جيبك',
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 27,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      height: 1.3,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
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
            ),
            const SizedBox(height: 24),
            const Text(
              'فريق تطوير التطبيق',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w900,
                color: kGreenDeep,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'الناس اللي عملوا تطبيق «أشمون في جيبك» عشان يسهلوا الطلب والتوصيل والوصول لخدمات المدينة.',
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 14.5, color: kMuted, height: 1.65),
            ),
            const SizedBox(height: 18),
            for (final (name, initial) in developers) ...[
              _DeveloperCard(name: name, initial: initial),
              const SizedBox(height: 14),
            ],
          ],
        ),
      ),
    );
  }
}

class _DeveloperCard extends StatelessWidget {
  final String name;
  final String initial;

  const _DeveloperCard({required this.name, required this.initial});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: kLine),
        boxShadow: kShadow,
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 32,
            backgroundColor: kGreen,
            child: Text(
              initial,
              style: const TextStyle(
                fontSize: 27,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                height: 1,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: kInk,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 3),
                const Text(
                  'مطوّر تطبيق أشمون في جيبك',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13.5, color: kMuted, height: 1.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.code_rounded, color: kGold, size: 27),
        ],
      ),
    );
  }
}
