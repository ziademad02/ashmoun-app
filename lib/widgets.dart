import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'theme.dart';

String money(double v) =>
    v == v.roundToDouble() ? '${v.toInt()} ج' : '${v.toStringAsFixed(2)} ج';

const statusLabels = {
  'pending': 'مستني المحل يقبل',
  'accepted': 'المحل قبل الطلب',
  'preparing': 'بيتحضر',
  'out_for_delivery': 'خرج للتوصيل',
  'delivered': 'وصل',
  'rejected': 'المحل رفض الطلب',
};

const rejectReasonLabels = {
  'not_available': 'الحاجة مش متوفرة عند المحل',
  'closed': 'المحل قافل دلوقتي',
  'other': 'المحل رفض الطلب',
};

// مكالمة عادية من موبايل العميل لرقم المحل (tel:)، بعد ما الطلب اتسجل عندنا.
Future<void> launchCall(BuildContext context, String phone) async {
  final clean = phone.replaceAll(RegExp(r'[^0-9+]'), '');
  final ok = clean.isNotEmpty &&
      await launchUrl(Uri(scheme: 'tel', path: clean),
          mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('مش قادر أفتح الاتصال، الرقم: $phone')));
  }
}

// زرار اتصال كبير وواضح، بيظهر بعد تسجيل الطلب على طول.
class CallButton extends StatelessWidget {
  final String label;
  final String phone;
  const CallButton({super.key, required this.label, required this.phone});

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: phone.isEmpty ? null : () => launchCall(context, phone),
      icon: const Icon(Icons.call_rounded, size: 26),
      label: Text(label),
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(64),
        textStyle: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    );
  }
}

class RatingStars extends StatelessWidget {
  final double rating;
  final int count;
  const RatingStars({super.key, required this.rating, required this.count});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.star_rounded, color: kGold, size: 19),
        const SizedBox(width: 3),
        Text(
          rating == 0 ? 'جديد' : rating.toStringAsFixed(1),
          style: const TextStyle(fontWeight: FontWeight.w800, color: kInk),
        ),
        if (count > 0)
          Text(' ($count)', style: const TextStyle(color: kMuted, fontSize: 13)),
      ],
    );
  }
}

class Pill extends StatelessWidget {
  final String text;
  final IconData? icon;
  final Color bg;
  final Color fg;
  const Pill({
    super.key,
    required this.text,
    this.icon,
    this.bg = kGreenSoft,
    this.fg = kGreenDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: fg),
            const SizedBox(width: 4),
          ],
          Text(text,
              style: TextStyle(
                  color: fg, fontSize: 12.5, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class StatusPill extends StatelessWidget {
  final String status;
  const StatusPill({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final rejected = status == 'rejected';
    final done = status == 'delivered';
    return Pill(
      text: statusLabels[status] ?? status,
      icon: done
          ? Icons.check_circle_rounded
          : rejected
              ? Icons.cancel_rounded
              : Icons.schedule_rounded,
      bg: rejected
          ? const Color(0xFFFDE8E8)
          : done
              ? kGreenSoft
              : const Color(0xFFFFF1D6),
      fg: rejected ? kRed : kGreenDark,
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String title;
  final String? subtitle;
  const SectionTitle({super.key, required this.title, this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          if (subtitle != null)
            Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  final String emoji;
  final String title;
  final String? subtitle;
  const EmptyState(
      {super.key, required this.emoji, required this.title, this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 54)),
            const SizedBox(height: 14),
            Text(title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium),
            if (subtitle != null) ...[
              const SizedBox(height: 6),
              Text(subtitle!,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall),
            ],
          ],
        ),
      ),
    );
  }
}

// صورة منتج/محل: لو مفيش صورة نعرض أيقونة على خلفية خضرا ناعمة.
class ShopThumb extends StatelessWidget {
  final String? imageUrl;
  final String emoji;
  final double size;
  final double radius;
  const ShopThumb({
    super.key,
    this.imageUrl,
    this.emoji = '🛍️',
    this.size = 64,
    this.radius = 18,
  });

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFDFF3E4), Color(0xFFFFF1D6)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(radius),
      ),
      alignment: Alignment.center,
      child: Text(emoji, style: TextStyle(fontSize: size * 0.42)),
    );
    if (imageUrl == null || !imageUrl!.startsWith('http')) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.network(
        imageUrl!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback,
      ),
    );
  }
}

// زرارين +/- كبار وسهلين للكمية.
class QtyStepper extends StatelessWidget {
  final int quantity;
  final VoidCallback onAdd;
  final VoidCallback onRemove;
  const QtyStepper({
    super.key,
    required this.quantity,
    required this.onAdd,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    if (quantity == 0) {
      return FilledButton.icon(
        onPressed: onAdd,
        icon: const Icon(Icons.add_rounded, size: 20),
        label: const Text('ضيف'),
        style: FilledButton.styleFrom(
          minimumSize: const Size(96, 46),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          textStyle:
              const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: kGreen,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _btn(Icons.add_rounded, onAdd),
          SizedBox(
            width: 34,
            child: Text(
              '$quantity',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800),
            ),
          ),
          _btn(quantity == 1 ? Icons.delete_outline_rounded : Icons.remove_rounded,
              onRemove),
        ],
      ),
    );
  }

  Widget _btn(IconData icon, VoidCallback onTap) => IconButton(
        onPressed: onTap,
        icon: Icon(icon, color: Colors.white),
        constraints: const BoxConstraints(minWidth: 44, minHeight: 46),
        padding: EdgeInsets.zero,
      );
}

// رسمة شارع أشمون: محلات ودليفري، من غير صور خارجية.
class StreetIllustration extends StatelessWidget {
  final double height;
  const StreetIllustration({super.key, this.height = 240});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF2FA36B), Color(0xFF1E7A4C), Color(0xFF14532D)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Stack(
        children: [
          const Positioned(
            top: 26,
            left: 28,
            child: Icon(Icons.wb_sunny_rounded, color: kGold, size: 44),
          ),
          const Positioned(
            top: 44,
            right: 34,
            child: Icon(Icons.cloud_rounded, color: Colors.white24, size: 52),
          ),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _shop('🛒', 92),
                _shop('💊', 116),
                _shop('🍔', 92),
                _shop('🏋️', 104),
              ],
            ),
          ),
          const Positioned(
            bottom: 18,
            left: 0,
            right: 0,
            child: Center(
              child: Text('🛵', style: TextStyle(fontSize: 58)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _shop(String emoji, double h) => Container(
        width: 68,
        height: h,
        decoration: const BoxDecoration(
          color: Color(0xFFFFF7E8),
          borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
        ),
        alignment: Alignment.topCenter,
        padding: const EdgeInsets.only(top: 14),
        child: Text(emoji, style: const TextStyle(fontSize: 30)),
      );
}
