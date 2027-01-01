import 'package:flutter/material.dart';
import '../api_service.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'tracking_screen.dart';

// تأكيد الطلب: المنتجات المختارة بالضغط باينة هنا، والكتابة للملحوظة بس.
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
  final note = TextEditingController();
  bool busy = false;

  double get _total => widget.selected
      .fold(0.0, (a, e) => a + e.product.price * e.quantity);

  Future<void> send() async {
    if (name.text.trim().isEmpty || phone.text.trim().isEmpty) {
      _msg('اكتب اسمك ورقم موبايلك');
      return;
    }
    if (widget.selected.isEmpty && note.text.trim().isEmpty) {
      _msg('اختار منتج أو اكتب طلبك في الملحوظة');
      return;
    }
    setState(() => busy = true);
    try {
      final order = await Api.createOrder({
        'shopId': widget.shop.id,
        'customerName': name.text.trim(),
        'customerPhone': phone.text.trim(),
        'address': address.text.trim(),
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

  @override
  Widget build(BuildContext context) {
    final shop = widget.shop;
    return Scaffold(
      appBar: AppBar(title: Text('طلب من ${shop.name}')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
        children: [
          if (widget.selected.isNotEmpty) ...[
            const SectionTitle(title: 'طلبك'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    for (final e in widget.selected)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text('${e.product.name} ×${e.quantity}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700)),
                            ),
                            Text(money(e.product.price * e.quantity),
                                style: const TextStyle(color: kMuted)),
                          ],
                        ),
                      ),
                    const Divider(color: kLine),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Expanded(
                          child: Text('الإجمالي',
                              style: TextStyle(
                                  fontSize: 17, fontWeight: FontWeight.w800)),
                        ),
                        Text(money(_total),
                            style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: kGreen)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Align(
                      alignment: Alignment.centerRight,
                      child: Text('الدفع كاش عند الاستلام، ورسوم التوصيل حسب المحل',
                          style: TextStyle(color: kMuted, fontSize: 13)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),
          ],
          const SectionTitle(title: 'بياناتك'),
          TextField(
            controller: name,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'اسمك',
              prefixIcon: Icon(Icons.person_rounded, color: kGreen),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: phone,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'رقم الموبايل',
              prefixIcon: Icon(Icons.phone_rounded, color: kGreen),
            ),
          ),
          if (shop.delivery) ...[
            const SizedBox(height: 12),
            TextField(
              controller: address,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'العنوان في أشمون',
                hintText: 'الشارع وعلامة مميزة جنب البيت',
                prefixIcon: Icon(Icons.location_on_rounded, color: kGreen),
              ),
            ),
          ],
          const SizedBox(height: 22),
          SectionTitle(
            title: widget.selected.isEmpty
                ? (shop.delivery ? 'اكتب طلبك' : 'اكتب الحجز أو الاستفسار')
                : 'حاجة تانية؟ (اختياري)',
            subtitle: widget.selected.isEmpty
                ? null
                : 'أي حاجة مش موجودة في المنتجات اكتبها هنا',
          ),
          TextField(
            controller: note,
            maxLines: 3,
            decoration: InputDecoration(
              hintText: shop.delivery
                  ? 'مثال: وعايز عيش بلدي لو موجود'
                  : 'مثال: عايز أحجز بكرة الساعة 6',
              prefixIcon: const Icon(Icons.edit_note_rounded, color: kGreen),
            ),
          ),
          const SizedBox(height: 26),
          FilledButton.icon(
            onPressed: busy ? null : send,
            icon: busy
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.5, color: Colors.white),
                  )
                : const Icon(Icons.send_rounded),
            label: Text(busy ? 'جاري الإرسال...' : 'إرسال الطلب'),
          ),
          const SizedBox(height: 10),
          const Text(
            'بعد إرسال الطلب هيظهر لك زرار «اتصل بالمحل» تكلمه وتقوله عايز إيه.',
            textAlign: TextAlign.center,
            style: TextStyle(color: kMuted, fontSize: 13.5),
          ),
        ],
      ),
    );
  }
}
