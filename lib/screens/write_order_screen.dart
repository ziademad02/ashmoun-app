import 'package:flutter/material.dart';
import '../api_service.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'tracking_screen.dart';

// تأكيد الطلب أو الحجز:
// - توصيل: منتجات مختارة + عنوان + ملحوظة اختيارية.
// - حجز: خدمة مختارة + ميعاد مفضل + ملحوظة. من غير عنوان توصيل.
class WriteOrderScreen extends StatefulWidget {
  final Shop shop;
  final List<({Product product, int quantity})> selected;
  const WriteOrderScreen({
    super.key,
    required this.shop,
    this.selected = const [],
  });

  @override
  State<WriteOrderScreen> createState() => _State();
}

class _State extends State<WriteOrderScreen> {
  final name = TextEditingController();
  final phone = TextEditingController();
  final address = TextEditingController();
  final preferredTime = TextEditingController();
  final note = TextEditingController();
  bool busy = false;

  bool get _delivery => widget.shop.delivery;

  double get _total => widget.selected
      .fold(0.0, (a, e) => a + e.product.price * e.quantity);

  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    address.dispose();
    preferredTime.dispose();
    note.dispose();
    super.dispose();
  }

  Future<void> send() async {
    if (name.text.trim().isEmpty || phone.text.trim().isEmpty) {
      _msg('اكتب اسمك ورقم موبايلك');
      return;
    }
    if (widget.selected.isEmpty && note.text.trim().isEmpty) {
      _msg(_delivery
          ? 'اختر منتجًا أو اكتب طلبك في الملحوظة'
          : 'اختر خدمة أو اكتب الحجز أو الاستفسار');
      return;
    }
    setState(() => busy = true);
    try {
      final order = await Api.createOrder({
        'shopId': widget.shop.id,
        'customerName': name.text.trim(),
        'customerPhone': phone.text.trim(),
        if (_delivery) 'address': address.text.trim(),
        if (!_delivery) 'preferredTime': preferredTime.text.trim(),
        'items': widget.selected
            .map((e) => {'productId': e.product.id, 'quantity': e.quantity})
            .toList(),
        'note': note.text.trim(),
      });
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
              builder: (_) =>
                  TrackingScreen(orderId: order.id, shop: widget.shop)),
        );
      }
    } catch (e) {
      _msg(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _msg(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  // خانة عربية مضمونة: اتجاه RTL ومحاذاة يمين وكيبورد نصي.
  Widget _field({
    required TextEditingController controller,
    required String label,
    String? hint,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
  }) {
    return TextField(
      controller: controller,
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.right,
      keyboardType: keyboardType,
      textInputAction:
          maxLines > 1 ? TextInputAction.newline : TextInputAction.next,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon, color: kGreen),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shop = widget.shop;
    return Scaffold(
      appBar: AppBar(
        title: Text(_delivery ? 'تأكيد الطلب' : 'تأكيد الحجز'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 34),
        children: [
          ValueListenableBuilder<bool>(
            valueListenable: Api.demoMode,
            builder: (_, demo, __) =>
                demo ? const OfflineBanner() : const SizedBox.shrink(),
          ),
          _shopSummary(shop),
          const SizedBox(height: 26),
          if (widget.selected.isNotEmpty) ...[
            SectionTitle(title: _delivery ? 'طلبك' : 'الخدمة المختارة'),
            _selectedCard(),
            const SizedBox(height: 26),
          ],
          const SectionTitle(title: 'بيانات التواصل'),
          _field(
            controller: name,
            label: 'الاسم',
            icon: Icons.person_outlined,
          ),
          const SizedBox(height: 13),
          _field(
            controller: phone,
            label: 'رقم الموبايل',
            icon: Icons.phone_outlined,
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: 13),
          if (_delivery)
            _field(
              controller: address,
              label: 'عنوان التوصيل في أشمون',
              hint: 'الشارع وعلامة مميزة قرب المنزل',
              icon: Icons.location_on_outlined,
            )
          else
            _field(
              controller: preferredTime,
              label: 'الميعاد المفضل',
              hint: 'مثال: غدًا الساعة 6 مساءً',
              icon: Icons.schedule_outlined,
            ),
          const SizedBox(height: 26),
          SectionTitle(
            title: widget.selected.isEmpty
                ? (_delivery ? 'اكتب طلبك' : 'اكتب الحجز أو الاستفسار')
                : 'إضافة أخرى؟ (اختياري)',
            subtitle: widget.selected.isEmpty
                ? null
                : (_delivery
                    ? 'أي منتج غير موجود في القائمة اكتبه هنا'
                    : 'أي تفاصيل إضافية عن الحجز اكتبها هنا'),
          ),
          _field(
            controller: note,
            label: _delivery ? 'تفاصيل الطلب' : 'تفاصيل الحجز',
            hint: _delivery
                ? 'مثال: وأريد خبزًا بلديًا إن كان متوفرًا'
                : 'مثال: أريد الحجز غدًا بعد المغرب',
            icon: Icons.edit_note_outlined,
            maxLines: 3,
          ),
          const SizedBox(height: 28),
          FilledButton.icon(
            onPressed: busy ? null : send,
            icon: busy
                ? const SizedBox(
                    width: 21,
                    height: 21,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.5, color: Colors.white),
                  )
                : Icon(_delivery
                    ? Icons.send_outlined
                    : Icons.event_available_outlined),
            label: Text(busy
                ? 'جاري الإرسال...'
                : (_delivery ? 'تأكيد الطلب الآن ←' : 'تأكيد الحجز')),
          ),
          const SizedBox(height: 12),
          Text(
            _delivery
                ? 'بعد إرسال الطلب سيظهر زر الاتصال بالمحل لتأكيد التفاصيل، ثم يمكنك متابعة التوصيل.'
                : 'بعد إرسال الحجز سيظهر زر الاتصال لتأكيد الميعاد مع مقدم الخدمة.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: kMuted, fontSize: 13.5, height: 1.6),
          ),
        ],
      ),
    );
  }

  Widget _shopSummary(Shop shop) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: kGreenDeep,
        borderRadius: BorderRadius.circular(24),
        boxShadow: kShadow,
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: Colors.white12,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white24),
            ),
            child: Icon(
              shop.delivery
                  ? Icons.delivery_dining_outlined
                  : Icons.event_available_outlined,
              color: kGoldSoft,
              size: 27,
            ),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(shop.name,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(
                  shop.delivery
                      ? 'طلب توصيل${shop.etaMinutes == null ? '' : ' • ${shop.etaMinutes} دقيقة تقريبًا'}'
                      : 'حجز أو استفسار • تواصل مباشر بالمكالمة',
                  style: const TextStyle(color: Colors.white70, height: 1.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _selectedCard() {
    final fee = _delivery ? (widget.shop.deliveryFee ?? 0) : 0.0;
    return Container(
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: kLine),
        boxShadow: kShadow,
      ),
      child: Column(
        children: [
          for (final e in widget.selected)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                children: [
                  ShopThumb(
                    imageUrl: e.product.imageUrl,
                    icon: Icons.shopping_bag_outlined,
                    size: 54,
                    radius: 14,
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(e.product.name,
                            style:
                                const TextStyle(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 3),
                        Text('${money(e.product.price)} × ${e.quantity}',
                            style: const TextStyle(
                                color: kMuted, fontSize: 13)),
                      ],
                    ),
                  ),
                  Text(money(e.product.price * e.quantity),
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          const Divider(),
          const SizedBox(height: 12),
          _totalRow('المجموع الفرعي', money(_total)),
          if (_delivery) ...[
            const SizedBox(height: 8),
            _totalRow('رسوم التوصيل', fee == 0 ? 'حسب المحل' : money(fee)),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              const Expanded(
                child: Text('الإجمالي',
                    style:
                        TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              ),
              Text(money(_total + fee),
                  style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: kGreen)),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: kMintSoft,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: kMint),
            ),
            child: Row(
              children: [
                const Icon(Icons.payments_outlined, color: kGreen, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _delivery
                        ? 'طريقة الدفع: نقدًا عند الاستلام'
                        : 'السعر النهائي يُؤكد مع مقدم الخدمة بالمكالمة',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                const Icon(Icons.check_circle_rounded,
                    color: kEmerald, size: 21),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _totalRow(String label, String value) {
    return Row(
      children: [
        Expanded(child: Text(label, style: const TextStyle(color: kMuted))),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
      ],
    );
  }
}
