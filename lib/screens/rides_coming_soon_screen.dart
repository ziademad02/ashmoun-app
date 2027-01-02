import 'package:flutter/material.dart';
import '../theme.dart';

// خدمة توصيل الناس لسه «قريبًا»: قسم تعريفي بس، من غير حجز أو أسعار
// أو سواقين لحد ما الخدمة تفتح رسميًا.
class RidesComingSoonCard extends StatelessWidget {
  const RidesComingSoonCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const RidesComingSoonScreen()),
        ),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: kLine),
          ),
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: const BoxDecoration(
                  color: kMintSoft,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.directions_car_filled_rounded,
                  color: kGreen,
                  size: 28,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            'توصيل الناس',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: kInk,
                            ),
                          ),
                        ),
                        SizedBox(width: 8),
                        _SoonBadge(),
                      ],
                    ),
                    SizedBox(height: 3),
                    Text(
                      'مشوارك جوه أشمون من مكانك لحد ما توصل',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: kMuted,
                        fontSize: 12.5,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              const Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 17,
                color: kMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SoonBadge extends StatelessWidget {
  const _SoonBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: kGoldSoft,
        borderRadius: BorderRadius.circular(999),
      ),
      child: const Text(
        'قريبًا',
        maxLines: 1,
        style: TextStyle(
          color: kInk,
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class RidesComingSoonScreen extends StatelessWidget {
  const RidesComingSoonScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('توصيل الناس')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
        children: [
          Container(
            decoration: BoxDecoration(
              color: kGreenDeep,
              borderRadius: BorderRadius.circular(20),
            ),
            padding: const EdgeInsets.all(18),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 27,
                      backgroundColor: kMintSoft,
                      child: Icon(
                        Icons.directions_car_filled_rounded,
                        color: kGreen,
                        size: 30,
                      ),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'مشوارك في أشمون هيبقى أسهل',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          height: 1.35,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 14),
                _SoonBadge(),
                SizedBox(height: 10),
                Text(
                  'بنجهز خدمة توصيل الناس جوه أشمون، عشان تطلب مشوارك من التطبيق وتتابع السواق لحد ما يوصلك.',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 14.5,
                    height: 1.55,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'هتشتغل إزاي؟',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: kInk,
            ),
          ),
          const SizedBox(height: 10),
          const _RideStep(
            icon: Icons.location_on_rounded,
            title: 'حدد مشوارك',
            subtitle: 'اختار هتركب منين وعايز تروح فين جوه أشمون.',
          ),
          const SizedBox(height: 10),
          const _RideStep(
            icon: Icons.person_search_rounded,
            title: 'السواق يقبل',
            subtitle: 'أول سواق متاح يقبل المشوار ويظهر لك اسمه ورقمه.',
          ),
          const SizedBox(height: 10),
          const _RideStep(
            icon: Icons.map_rounded,
            title: 'تابع لحد ما توصل',
            subtitle: 'شوف السواق على الخريطة وهو جاي لك وبعد ما تركب.',
          ),
          const SizedBox(height: 18),
          Container(
            decoration: BoxDecoration(
              color: kGoldSoft,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: kLine),
            ),
            padding: const EdgeInsets.all(14),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline_rounded, color: kGold, size: 22),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'الحجز لسه مش شغال. الخدمة دي «قريبًا»، وأول ما تفتح هتلاقي الحجز هنا على طول.',
                    style: TextStyle(
                      color: kInk,
                      fontSize: 13.5,
                      height: 1.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const FilledButton(
            onPressed: null,
            child: Text('الحجز هيفتح قريبًا'),
          ),
        ],
      ),
    );
  }
}

class _RideStep extends StatelessWidget {
  const _RideStep({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kLine),
      ),
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
              color: kMintSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: kGreen, size: 23),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: kInk,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: kMuted,
                    fontSize: 13,
                    height: 1.45,
                    fontWeight: FontWeight.w600,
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
