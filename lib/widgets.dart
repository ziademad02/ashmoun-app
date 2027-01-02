import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'models.dart';
import 'theme.dart';

String money(double v) =>
    v == v.roundToDouble() ? '${v.toInt()} ج' : '${v.toStringAsFixed(2)} ج';

// حالات طلبات التوصيل فقط. أماكن الدليل بلا طلبات ولا حالات.
const deliveryStatusLabels = {
  'pending': 'مستني دليفري',
  'accepted': 'الدليفري رايح المحل',
  'preparing': 'الدليفري بيستلم',
  'out_for_delivery': 'طالع ليك',
  'delivered': 'تم التسليم',
  'rejected': 'اترفض أو غير متوفر',
};
String statusLabel(String status, {required bool delivery}) =>
    delivery ? (deliveryStatusLabels[status] ?? status) : 'دليل فقط';

const rejectReasonLabels = {
  'not_available': 'الحاجة مش متوفرة عند المحل',
  'closed': 'المحل قافل دلوقتي',
  'other': 'المحل رفض الطلب',
};

// أيقونة كل قسم (الباك إند بيبعت مفتاح نصي، مش إيموجي).
IconData categoryIcon(String key) {
  switch (key) {
    case 'cart':
      return Icons.shopping_cart_outlined;
    case 'pharmacy':
      return Icons.local_pharmacy_outlined;
    case 'restaurant':
      return Icons.restaurant_outlined;
    case 'gym':
      return Icons.fitness_center_outlined;
    case 'barber':
      return Icons.content_cut_outlined;
    case 'plumber':
      return Icons.plumbing_outlined;
    case 'electrician':
      return Icons.electrical_services_outlined;
    case 'training':
      return Icons.school_outlined;
    default:
      return Icons.storefront_outlined;
  }
}

// مكالمة عادية من موبايل العميل لرقم المحل (tel:).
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

class CallButton extends StatelessWidget {
  final String label;
  final String phone;
  final bool filled;
  const CallButton({
    super.key,
    required this.label,
    required this.phone,
    this.filled = true,
  });

  @override
  Widget build(BuildContext context) {
    final onPressed = phone.isEmpty ? null : () => launchCall(context, phone);
    if (!filled) {
      return OutlinedButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.call_outlined, size: 21),
        label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      );
    }
    return FilledButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.call_outlined, size: 22),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }
}

// واتساب برقم المكان: أساسي لأماكن الدليل (مكالمة/واتساب فقط).
Future<void> launchWhatsApp(BuildContext context, String phone) async {
  var clean = phone.replaceAll(RegExp(r'[^0-9]'), '');
  if (clean.startsWith('0')) clean = '20${clean.substring(1)}';
  final ok = clean.isNotEmpty &&
      await launchUrl(Uri.parse('https://wa.me/$clean'),
          mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('مش قادر أفتح واتساب، الرقم: $phone')));
  }
}

class WhatsAppButton extends StatelessWidget {
  final String phone;
  final String label;
  const WhatsAppButton({super.key, required this.phone, this.label = 'واتساب'});
  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: phone.isEmpty ? null : () => launchWhatsApp(context, phone),
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xFF25D366),
        foregroundColor: Colors.white,
      ),
      icon: const Icon(Icons.chat_outlined, size: 21),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }
}

class RatingStars extends StatelessWidget {
  final double rating;
  final int count;
  final bool light;
  const RatingStars({
    super.key,
    required this.rating,
    required this.count,
    this.light = false,
  });

  @override
  Widget build(BuildContext context) {
    final fg = light ? Colors.white : kInk;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.star_rounded, color: kGold, size: 18),
        const SizedBox(width: 3),
        Flexible(
          child: Text(
          rating == 0 ? 'جديد' : rating.toStringAsFixed(1),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontWeight: FontWeight.w800, color: fg, fontSize: 14),
          ),
        ),
        if (count > 0)
          Flexible(
            child: Text(' ($count)',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: light ? Colors.white70 : kMuted, fontSize: 12.5)),
          ),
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
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: fg, fontSize: 12, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}

// شارة نوع المكان: توصيل (ثلاثة أقسام فقط) أو دليل فقط.
class ServiceTypePill extends StatelessWidget {
  final bool delivery;
  const ServiceTypePill({super.key, required this.delivery});

  @override
  Widget build(BuildContext context) {
    return Pill(
      text: delivery ? 'توصيل' : 'دليل فقط',
      icon: delivery
          ? Icons.delivery_dining_outlined
          : Icons.storefront_outlined,
      bg: delivery ? kGreenSoft : kGoldSoft,
      fg: delivery ? kGreenDark : const Color(0xFF7A5A12),
    );
  }
}

class OpenPill extends StatelessWidget {
  final bool isOpen;
  final String? hoursLabel;
  const OpenPill({super.key, required this.isOpen, this.hoursLabel});

  @override
  Widget build(BuildContext context) {
    return Pill(
      text: isOpen
          ? 'مفتوح الآن${hoursLabel == null || hoursLabel!.isEmpty ? '' : ' • $hoursLabel'}'
          : 'مغلق حاليًا${hoursLabel == null || hoursLabel!.isEmpty ? '' : ' • $hoursLabel'}',
      icon: Icons.circle,
      bg: isOpen ? kGreenSoft : const Color(0xFFF7E3E1),
      fg: isOpen ? kGreenDark : kRed,
    );
  }
}

class StatusPill extends StatelessWidget {
  final String status;
  final bool delivery;
  const StatusPill({super.key, required this.status, this.delivery = false});

  @override
  Widget build(BuildContext context) {
    final rejected = status == 'rejected';
    final done = status == 'delivered';
    return Pill(
      text: statusLabel(status, delivery: delivery),
      icon: done
          ? Icons.check_circle_outlined
          : rejected
              ? Icons.cancel_outlined
              : Icons.schedule_outlined,
      bg: rejected
          ? const Color(0xFFF7E3E1)
          : done
              ? kGreenSoft
              : kGoldSoft,
      fg: rejected ? kRed : kGreenDark,
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  const SectionTitle({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleLarge),
                if (subtitle != null) ...[
                  const SizedBox(height: 3),
                  Text(subtitle!,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall),
                ],
              ],
            ),
          ),
          if (trailing != null)
            Flexible(
                child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 160),
                        child: trailing!))),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: const BoxDecoration(
                color: kGreenSoft,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 34, color: kGreenDark),
            ),
            const SizedBox(height: 18),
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

// صورة منتج/محل: لو مفيش صورة نعرض أيقونة على خلفية هادئة.
class ShopThumb extends StatelessWidget {
  final String? imageUrl;
  final IconData icon;
  final double size;
  final double radius;
  const ShopThumb({
    super.key,
    this.imageUrl,
    this.icon = Icons.storefront_outlined,
    this.size = 64,
    this.radius = 16,
  });

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFE9F0E7), Color(0xFFF3E9D2)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(radius),
      ),
      alignment: Alignment.center,
      child: Icon(icon, size: size * 0.42, color: kGreenDark),
    );
    if (imageUrl == null ||
        (!imageUrl!.startsWith('http') &&
            !imageUrl!.startsWith('data:image/'))) {
      return fallback;
    }
    final image = imageUrl!.startsWith('data:image/')
        ? Image.memory(
            base64Decode(imageUrl!.split(',').last),
            width: size,
            height: size,
            fit: BoxFit.cover,
            cacheWidth: (size * 3).round(),
            errorBuilder: (_, __, ___) => fallback,
          )
        : Image.network(
            imageUrl!,
            width: size,
            height: size,
            fit: BoxFit.cover,
            cacheWidth: (size * 3).round(),
            errorBuilder: (_, __, ___) => fallback,
          );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: image,
    );
  }
}

// غلاف كارت المحل: صورة حقيقية لو موجودة، أو تدرج أخضر عميق بأيقونة القسم
// ونقش دوائر خفيف. شكله راقٍ حتى من غير صور محلات حقيقية.
class ShopCover extends StatelessWidget {
  final Shop shop;
  final String categoryIconKey;
  final double height;
  const ShopCover({
    super.key,
    required this.shop,
    this.categoryIconKey = 'shop',
    this.height = 112,
  });

  @override
  Widget build(BuildContext context) {
    final hasImage = shop.imageUrl != null && shop.imageUrl!.startsWith('http');
    return SizedBox(
      height: height,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (hasImage)
            Image.network(
              shop.imageUrl!,
              fit: BoxFit.cover,
              cacheWidth: 900,
              errorBuilder: (_, __, ___) => _fallback(),
            )
          else
            _fallback(),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.transparent, Color(0x590C3B2E)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
          Positioned(
            top: 12,
            right: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xE6FFFFFF),
                borderRadius: BorderRadius.circular(999),
              ),
              child: RatingStars(rating: shop.rating, count: shop.ratingCount),
            ),
          ),
          Positioned(
            bottom: 12,
            right: 14,
            child: ServiceTypePill(delivery: shop.delivery),
          ),
          if (!shop.isOpen)
            Positioned(
              bottom: 12,
              left: 14,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xE6B3261E),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text('مغلق حاليًا',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _fallback() {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [kGreenDeep, kGreen, Color(0xFF2E7D5B)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -36,
            left: -20,
            child: Container(
              width: 130,
              height: 130,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white12, width: 22),
              ),
            ),
          ),
          Positioned(
            bottom: -52,
            right: 64,
            child: Container(
              width: 120,
              height: 120,
              decoration: const BoxDecoration(
                color: Colors.white10,
                shape: BoxShape.circle,
              ),
            ),
          ),
          Center(
            child: Icon(
              categoryIcon(categoryIconKey),
              size: 54,
              color: Colors.white.withValues(alpha: 0.92),
            ),
          ),
        ],
      ),
    );
  }
}

// زرارين +/- واضحين للكمية.
class QtyStepper extends StatelessWidget {
  final int quantity;
  final String addLabel;
  final VoidCallback onAdd;
  final VoidCallback onRemove;
  const QtyStepper({
    super.key,
    required this.quantity,
    this.addLabel = 'إضافة',
    required this.onAdd,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    if (quantity == 0) {
      return FilledButton.icon(
        onPressed: onAdd,
        icon: const Icon(Icons.add_rounded, size: 19),
        label: Text(addLabel, maxLines: 1, overflow: TextOverflow.ellipsis),
        style: FilledButton.styleFrom(
          minimumSize: const Size(92, 44),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          textStyle:
              const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: kGreen,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _btn(Icons.add_rounded, onAdd),
          SizedBox(
            width: 28,
            child: Text(
              '$quantity',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w800),
            ),
          ),
          _btn(
              quantity == 1
                  ? Icons.delete_outline_rounded
                  : Icons.remove_rounded,
              onRemove),
        ],
      ),
    );
  }

  Widget _btn(IconData icon, VoidCallback onTap) => IconButton(
        onPressed: onTap,
        icon: Icon(icon, color: Colors.white, size: 21),
        constraints: const BoxConstraints(minWidth: 38, minHeight: 44),
        padding: EdgeInsets.zero,
      );
}

// خلفية الهيرو: أخضر عميق مع دوائر ذهبية/بيضاء خفيفة، من غير رسومات طفولية.
class HeroBackdrop extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const HeroBackdrop({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(22, 24, 22, 26),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          colors: [kGreenDeep, kGreenDark, kGreen],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        boxShadow: kShadow,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(
          children: [
            Positioned(
              top: -58,
              left: -34,
              child: Container(
                width: 168,
                height: 168,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white10, width: 30),
                ),
              ),
            ),
            Positioned(
              bottom: -72,
              right: -18,
              child: Container(
                width: 180,
                height: 180,
                decoration: const BoxDecoration(
                  color: Color(0x1AC79A3B),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Padding(padding: padding, child: child),
          ],
        ),
      ),
    );
  }
}

// البيانات الاحتياطية تعمل بصمت عند تعذر الاتصال، بلا أي شريط أو وصف.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});
  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

// شعار التطبيق: دبوس موقع أبيض جواه بيت، زي الصورة المرجعية.
class AppLogo extends StatelessWidget {
  final double size;
  final bool onGreen;
  const AppLogo({super.key, this.size = 84, this.onGreen = true});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(Icons.location_on_rounded,
              size: size, color: onGreen ? Colors.white : kGreen),
          Padding(
            padding: EdgeInsets.only(bottom: size * 0.22),
            child: Icon(Icons.home_rounded,
                size: size * 0.38, color: onGreen ? kGreen : Colors.white),
          ),
        ],
      ),
    );
  }
}

// علامة جوجل الملوّنة (حرف G بألوان جوجل) لزرار تسجيل الدخول.
class GoogleMark extends StatelessWidget {
  final double size;
  const GoogleMark({super.key, this.size = 22});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _GooglePainter()),
    );
  }
}

class _GooglePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.22;
    final rect = Offset(stroke / 2, stroke / 2) &
        Size(size.width - stroke, size.height - stroke);
    void arc(Color color, double start, double sweep) {
      canvas.drawArc(
        rect,
        start,
        sweep,
        false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke,
      );
    }

    arc(const Color(0xFFEA4335), -2.35, 1.55); // أحمر فوق
    arc(const Color(0xFFFBBC05), 2.45, 1.15); // أصفر شمال
    arc(const Color(0xFF34A853), 1.15, 1.35); // أخضر تحت
    arc(const Color(0xFF4285F4), -0.55, 1.15); // أزرق يمين
    // شريط الـ G الأفقي
    canvas.drawRect(
      Rect.fromLTWH(size.width * 0.48, size.height * 0.43,
          size.width * 0.52, stroke * 0.92),
      Paint()..color = const Color(0xFF4285F4),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// أفق مدينة أشمون: مباني ومآذن ونخيل وكوبري، مرسومة بالكود
// عشان تشتغل من غير صور خارجية، زي شاشة البداية في المرجع.
class CitySkyline extends StatelessWidget {
  final double height;
  final Color color;
  final Color accent;
  const CitySkyline({
    super.key,
    this.height = 150,
    this.color = Colors.white,
    this.accent = kGoldSoft,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _SkylinePainter(color: color, accent: accent),
      ),
    );
  }
}

class _SkylinePainter extends CustomPainter {
  final Color color;
  final Color accent;
  const _SkylinePainter({required this.color, required this.accent});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final base = h * 0.98;
    final fill = Paint()..color = color.withValues(alpha: 0.92);
    final soft = Paint()..color = color.withValues(alpha: 0.45);
    final gold = Paint()..color = accent;

    void building(double x, double bw, double bh, Paint p) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, base - bh, bw, bh),
          const Radius.circular(3),
        ),
        p,
      );
    }

    void dome(double cx, double bw, double bh) {
      building(cx - bw / 2, bw, bh, fill);
      final path = Path()
        ..moveTo(cx - bw * 0.42, base - bh)
        ..quadraticBezierTo(cx, base - bh - bw * 0.85, cx + bw * 0.42, base - bh)
        ..close();
      canvas.drawPath(path, fill);
      canvas.drawCircle(Offset(cx, base - bh - bw * 0.52), 3, gold);
      canvas.drawRect(
          Rect.fromLTWH(cx - 1, base - bh - bw * 0.52, 2, bw * 0.3), gold);
    }

    void minaret(double cx, double bh) {
      building(cx - 4, 8, bh, fill);
      canvas.drawRect(Rect.fromLTWH(cx - 8, base - bh * 0.72, 16, 5), fill);
      final spire = Path()
        ..moveTo(cx - 7, base - bh)
        ..lineTo(cx, base - bh - 26)
        ..lineTo(cx + 7, base - bh)
        ..close();
      canvas.drawPath(spire, fill);
      canvas.drawCircle(Offset(cx, base - bh - 30), 3, gold);
    }

    void palm(double cx, double bh) {
      final trunk = Paint()
        ..color = color.withValues(alpha: 0.92)
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(cx, base), Offset(cx + 6, base - bh), trunk);
      final leaf = Paint()
        ..color = color.withValues(alpha: 0.92)
        ..strokeWidth = 3.4
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      for (final dx in [-30.0, -18.0, 0.0, 18.0, 30.0]) {
        final path = Path()
          ..moveTo(cx + 6, base - bh)
          ..quadraticBezierTo(
              cx + 6 + dx * 0.7, base - bh - 18, cx + 6 + dx, base - bh + 8);
        canvas.drawPath(path, leaf);
      }
    }

    // صف خلفي خفيف
    building(w * 0.02, w * 0.09, h * 0.42, soft);
    building(w * 0.14, w * 0.07, h * 0.55, soft);
    building(w * 0.72, w * 0.08, h * 0.5, soft);
    building(w * 0.88, w * 0.1, h * 0.38, soft);

    // الصف الرئيسي
    palm(w * 0.06, h * 0.52);
    building(w * 0.12, w * 0.1, h * 0.4, fill);
    minaret(w * 0.27, h * 0.72);
    dome(w * 0.42, w * 0.2, h * 0.34);
    building(w * 0.55, w * 0.09, h * 0.48, fill);
    building(w * 0.66, w * 0.07, h * 0.36, fill);
    minaret(w * 0.78, h * 0.62);
    building(w * 0.84, w * 0.1, h * 0.42, fill);
    palm(w * 0.96, h * 0.5);

    // كوبري/أرضية
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, base - 4, w, 5),
        const Radius.circular(3),
      ),
      gold,
    );
  }

  @override
  bool shouldRepaint(covariant _SkylinePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.accent != accent;
}

// كارت متجر أفقي زي قائمة المتاجر في المرجع: صورة بشارة تقييم خضراء،
// اسم ووصف ومنطقة ووقت ورسوم توصيل أو «مكالمة / واتساب» للدليل.
class ShopListCard extends StatelessWidget {
  final Shop shop;
  final String categoryIconKey;
  final VoidCallback onTap;
  const ShopListCard({
    super.key,
    required this.shop,
    this.categoryIconKey = 'shop',
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 360;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kLine),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(11),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  ShopThumb(
                    imageUrl: shop.imageUrl,
                    icon: categoryIcon(categoryIconKey),
                    size: narrow ? 72 : 84,
                    radius: 13,
                  ),
                  Positioned(
                    bottom: 7,
                    right: 7,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: kGreen,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.star_rounded,
                              size: 13, color: Colors.white),
                          const SizedBox(width: 3),
                          Text(
                            shop.rating == 0
                                ? 'جديد'
                                : shop.rating.toStringAsFixed(1),
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(shop.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleMedium),
                        ),
                        const SizedBox(width: 8),
                        ServiceTypePill(delivery: shop.delivery),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(shop.description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 7),
                    Wrap(
                      spacing: 10,
                      runSpacing: 5,
                      children: [
                        if (shop.area.isNotEmpty)
                          _meta(Icons.location_on_outlined, shop.area),
                        if (shop.delivery && shop.etaMinutes != null)
                          _meta(Icons.schedule_outlined,
                              '${shop.etaMinutes} دقيقة'),
                        if (shop.delivery && shop.deliveryFee != null)
                          _meta(Icons.delivery_dining_outlined,
                              'توصيل ${money(shop.deliveryFee!)}'),
                        if (!shop.delivery)
                          _meta(Icons.call_outlined, 'مكالمة / واتساب'),
                        _meta(
                          Icons.circle,
                          shop.isOpen ? 'مفتوح' : 'مغلق',
                          color: shop.isOpen ? kEmerald : kRed,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _meta(IconData icon, String text, {Color color = kMuted}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 4),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 130),
          child: Text(text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: color, fontSize: 12.5, fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }
}

// كل منتج في الطلب صف لوحده: صورة + اسم + سعر الوحدة × الكمية + إجمالي الصف.
class OrderItemsList extends StatelessWidget {
  final Order order;
  final bool compact;
  const OrderItemsList({super.key, required this.order, this.compact = false});
  @override
  Widget build(BuildContext context) {
    if (order.items.isEmpty) {
      // طلبات قديمة اتحفظت كنص بس: نفك النص لصفوف منتجات بدل سطر واحد.
      final raw = (order.text.isEmpty ? order.summary : order.text).trim();
      if (raw.isEmpty) return const SizedBox.shrink();
      final parts = raw
          .split(RegExp(r'[،,;؛\n]+'))
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      return Column(
        children: [
          for (var i = 0; i < parts.length; i++) ...[
            if (i > 0) const Divider(height: 18),
            _textRow(parts[i]),
          ],
        ],
      );
    }
    return Column(
      children: [
        for (var i = 0; i < order.items.length; i++) ...[
          if (i > 0) const Divider(height: 18),
          _row(order.items[i]),
        ],
      ],
    );
  }
  Widget _textRow(String text) {
    final match = RegExp(r'^(.*?)\s*[×xX]\s*(\d+)\s*$').firstMatch(text);
    final name = (match?.group(1) ?? text).trim();
    final quantity = match?.group(2) ?? '1';
    final size = compact ? 44.0 : 54.0;
    return Row(
      children: [
        ShopThumb(
            icon: Icons.shopping_bag_outlined, size: size, radius: 13),
        const SizedBox(width: 11),
        Expanded(
          child: Text(name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontWeight: FontWeight.w800, fontSize: 15)),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
              color: kGreenSoft, borderRadius: BorderRadius.circular(999)),
          child: Text('×$quantity',
              style: const TextStyle(
                  color: kGreenDark,
                  fontWeight: FontWeight.w800,
                  fontSize: 12.5)),
        ),
      ],
    );
  }

  Widget _row(OrderItem item) {
    final size = compact ? 44.0 : 54.0;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        ShopThumb(imageUrl: item.imageUrl,
            icon: Icons.shopping_bag_outlined, size: size, radius: 13),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 3),
              Text('${money(item.price)} × ${item.quantity}',
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: kMuted, fontSize: 13)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 82),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: kGreenSoft,
                    borderRadius: BorderRadius.circular(999)),
                child: Text('×${item.quantity}',
                    style: const TextStyle(color: kGreenDark,
                        fontWeight: FontWeight.w800, fontSize: 12.5)),
              ),
              const SizedBox(height: 5),
              Text(money(item.lineTotal), maxLines: 1,
                  overflow: TextOverflow.ellipsis, textAlign: TextAlign.end,
                  style: const TextStyle(fontWeight: FontWeight.w800, color: kGreen)),
            ],
          ),
        ),
      ],
    );
  }
}

// لودر أشمون: دبوس بيتنطط واسكوتر بيتحرك ونقط، بدل سبينر عادي.
// بيقف لو الأنيميشن مقفولة في إعدادات الموبايل (reduce motion).
class AshmounLoader extends StatefulWidget {
  final String message;
  final bool compact;
  const AshmounLoader({super.key, this.message = 'ثواني وبنجيب لك كل حاجة...', this.compact = false});
  @override
  State<AshmounLoader> createState() => _AshmounLoaderState();
}
class _AshmounLoaderState extends State<AshmounLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this,
        duration: const Duration(milliseconds: 1400))..repeat();
  }
  @override
  void dispose() { _c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    // Material + ستايل نص صريح: من غيرهم، لو اللودر اتعرض بره Scaffold
    // النص بيطلع ضخم ومسطر أصفر والخلفية سودا (الستايل الافتراضي).
    return Material(
      type: MaterialType.transparency,
      child: DefaultTextStyle(
        style: const TextStyle(
          fontFamily: 'Cairo',
          fontFamilyFallback: ['Tajawal', 'Noto Sans Arabic', 'Roboto'],
          fontSize: 15.5,
          height: 1.7,
          color: kGreenDark,
          decoration: TextDecoration.none,
        ),
        child: RepaintBoundary(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: widget.compact ? 120 : 170,
            height: widget.compact ? 62 : 86,
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, __) {
                final t = reduce ? 0.25 : _c.value;
                final bounce = (t < 0.5 ? t * 2 : (1 - t) * 2);
                final slide = Curves.easeInOut.transform(t);
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned(
                      bottom: 8, left: 8, right: 8,
                      child: Container(height: 4,
                        decoration: BoxDecoration(color: kMint,
                            borderRadius: BorderRadius.circular(999))),
                    ),
                    Positioned(
                      bottom: 16 + bounce * 12,
                      right: 18 + slide * (widget.compact ? 52 : 82),
                      child: const Icon(Icons.delivery_dining_rounded,
                          size: 38, color: kGreen),
                    ),
                    Positioned(
                      top: 2 + (1 - bounce) * 8, left: 12,
                      child: const Icon(Icons.location_on_rounded,
                          size: 30, color: kGold),
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(widget.message, textAlign: TextAlign.center,
                softWrap: true, maxLines: 3,
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontFamilyFallback: ['Tajawal', 'Noto Sans Arabic', 'Roboto'],
                  color: kGreenDark,
                  fontSize: 15.5,
                  height: 1.7,
                  fontWeight: FontWeight.w700,
                  decoration: TextDecoration.none,
                )),
          ),
          const SizedBox(height: 10),
          _Dots(controller: _c, reduce: reduce),
        ],
      ),
        ),
      ),
    );
  }
}
class _Dots extends StatelessWidget {
  final Animation<double> controller;
  final bool reduce;
  const _Dots({required this.controller, required this.reduce});
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: controller,
        builder: (_, __) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++)
              Container(
                width: 8, height: 8,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: (!reduce && ((controller.value * 3).floor() % 3) == i)
                      ? kGreen : kMint,
                ),
              ),
          ],
        ),
      );
}

// لودر صغير جوه زرار: نقط بتتحرك.
class InlineLoader extends StatefulWidget {
  final Color color;
  final double size;
  const InlineLoader({super.key, this.color = Colors.white, this.size = 20});
  @override
  State<InlineLoader> createState() => _InlineLoaderState();
}
class _InlineLoaderState extends State<InlineLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this,
        duration: const Duration(milliseconds: 900))..repeat();
  }
  @override
  void dispose() { _c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return SizedBox(
      width: widget.size + 10, height: widget.size,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) => Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < 3; i++)
              Transform.translate(
                offset: Offset(0, reduce ? 0 :
                    -3 * (((_c.value * 3 - i) % 1).clamp(0.0, 1.0))),
                child: Container(
                  width: 6, height: 6,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(shape: BoxShape.circle, color: widget.color),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// هيكل تحميل شيمر: شكل الكروت قبل ما البيانات توصل.
class ShimmerBox extends StatefulWidget {
  final double height;
  final double? width;
  final double radius;
  const ShimmerBox({super.key, this.height = 16, this.width, this.radius = 10});
  @override
  State<ShimmerBox> createState() => _ShimmerBoxState();
}
class _ShimmerBoxState extends State<ShimmerBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this,
        duration: const Duration(milliseconds: 1200))..repeat();
  }
  @override
  void dispose() { _c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          final x = reduce ? 0.0 : (_c.value * 2 - 1);
          return Container(
            width: widget.width, height: widget.height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.radius),
              gradient: LinearGradient(
                begin: Alignment(-1 + x, 0), end: Alignment(1 + x, 0),
                colors: const [Color(0xFFE9E4D2), Color(0xFFF7F1DE), Color(0xFFE9E4D2)],
              ),
            ),
          );
        },
      ),
    );
  }
}

class SkeletonList extends StatelessWidget {
  final int count;
  final String message;
  const SkeletonList({super.key, this.count = 3, this.message = 'ثواني وبنجيب لك كل حاجة...'});
  @override
  Widget build(BuildContext context) {
    // خلفية كريمي دايمًا حتى لو اتعرضت بره Scaffold (مش سودا).
    return Material(
      color: kCream,
      child: ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
      itemCount: count + 1,
      itemBuilder: (_, i) {
        if (i == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Center(child: AshmounLoader(message: message, compact: true)),
          );
        }
        return Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: kLine)),
          child: Row(
            children: [
              const ShimmerBox(width: 58, height: 58, radius: 14),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    ShimmerBox(height: 16, width: 150),
                    SizedBox(height: 9),
                    ShimmerBox(height: 13, width: 210),
                    SizedBox(height: 9),
                    ShimmerBox(height: 13, width: 110),
                  ],
                ),
              ),
            ],
          ),
        );
      },
      ),
    );
  }
}

// زرار دخول/تسجيل بيتحول لدايرة لودر متحركة أثناء الانتظار،
// ثم يرجع لعرضه الكامل. يحترم تقليل الحركة في إعدادات الجهاز.
class CircularLoaderButton extends StatelessWidget {
  final bool busy;
  final VoidCallback? onPressed;
  final String label;
  final String busyLabel;

  const CircularLoaderButton({
    super.key,
    required this.busy,
    required this.onPressed,
    required this.label,
    this.busyLabel = 'جاري التحميل',
  });

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final fullWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width - 32;
        return Center(
          child: Semantics(
            button: true,
            enabled: onPressed != null && !busy,
            label: busy ? busyLabel : label,
            child: AnimatedContainer(
              duration: reduce
                  ? Duration.zero
                  : const Duration(milliseconds: 380),
              curve: Curves.easeInOutCubic,
              width: busy ? 64 : fullWidth,
              height: busy ? 64 : 58,
              decoration: BoxDecoration(
                color: kGreen,
                borderRadius: BorderRadius.circular(busy ? 32 : 18),
                boxShadow: kShadow,
              ),
              clipBehavior: Clip.antiAlias,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: busy ? null : onPressed,
                  child: AnimatedSwitcher(
                    duration: reduce
                        ? Duration.zero
                        : const Duration(milliseconds: 220),
                    switchInCurve: Curves.easeOut,
                    switchOutCurve: Curves.easeIn,
                    child: busy
                        ? const _CircularAuthLoader(key: ValueKey('loader'))
                        : Center(
                            key: const ValueKey('label'),
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              child: Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w900,
                                  height: 1.25,
                                ),
                              ),
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CircularAuthLoader extends StatefulWidget {
  const _CircularAuthLoader({super.key});

  @override
  State<_CircularAuthLoader> createState() => _CircularAuthLoaderState();
}

class _CircularAuthLoaderState extends State<_CircularAuthLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Center(
      child: SizedBox.square(
        dimension: 42,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (_, __) => CustomPaint(
            painter: _CircularAuthLoaderPainter(
              progress: reduce ? 0.18 : _controller.value,
            ),
          ),
        ),
      ),
    );
  }
}

class _CircularAuthLoaderPainter extends CustomPainter {
  final double progress;

  const _CircularAuthLoaderPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 3;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final track = Paint()
      ..color = Colors.white.withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    final arc = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    final goldArc = Paint()
      ..color = kGoldSoft
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, track);
    canvas.drawArc(rect, progress * 6.283185307179586, 3.9, false, arc);
    canvas.drawArc(
      rect,
      (progress + 0.52) * 6.283185307179586,
      1.15,
      false,
      goldArc,
    );
    canvas.drawCircle(center, 3.2, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _CircularAuthLoaderPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
