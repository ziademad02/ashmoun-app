import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../api_service.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'tracking_screen.dart';

// تأكيد طلب التوصيل فقط (صيدليات/مطاعم/سوبر ماركت).
// أماكن الدليل لا تصل هنا: تفاصيل وتقييمات ومكالمة/واتساب فقط.
class WriteOrderScreen extends StatefulWidget {
  final Shop shop;
  final List<({Product product, int quantity})> selected;
  final String initialNote;
  final String initialAddress;
  const WriteOrderScreen({
    super.key,
    required this.shop,
    this.selected = const [],
    this.initialNote = '',
    this.initialAddress = '',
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
  double? customerLat;
  double? customerLng;
  bool locating = false;

  bool get _delivery => widget.shop.delivery;

  double get _total => widget.selected
      .fold(0.0, (a, e) => a + e.product.price * e.quantity);

  @override
  void initState() {
    super.initState();
    final user = Api.currentUser.value;
    if (user != null) {
      name.text = user.name;
      phone.text = user.phone;
    }
    note.text = widget.initialNote;
    address.text = widget.initialAddress;
  }

  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    address.dispose();
    note.dispose();
    super.dispose();
  }

  Future<void> send() async {
    if (name.text.trim().isEmpty || phone.text.trim().isEmpty) {
      _msg('اكتب اسمك ورقم موبايلك');
      return;
    }
    if (widget.selected.isEmpty && note.text.trim().isEmpty) {
      _msg('اختر منتجًا أو اكتب طلبك في الملحوظة');
      return;
    }
    setState(() => busy = true);
    try {
      final order = await Api.createOrder({
        'shopId': widget.shop.id,
        'customerName': name.text.trim(),
        'customerPhone': phone.text.trim(),
        'address': address.text.trim(),
        if (customerLat != null) 'customerLat': customerLat,
        if (customerLng != null) 'customerLng': customerLng,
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
      // Flutter requires TextInputType.multiline when a multiline field
      // uses TextInputAction.newline; TextInputType.text asserts.
      keyboardType:
          maxLines > 1 ? TextInputType.multiline : keyboardType,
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
    if (!_delivery) {
      return Scaffold(
        appBar: AppBar(
            title: Text(shop.name,
                maxLines: 1, overflow: TextOverflow.ellipsis)),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
          children: [
            const EmptyState(
              icon: Icons.storefront_outlined,
              title: 'دليل فقط',
              subtitle: 'المكان ده للعرض والتواصل فقط، مفيهوش طلب ولا حجز',
            ),
            const SizedBox(height: 20),
            Row(children: [
              Expanded(child: CallButton(label: 'اتصال', phone: shop.phone)),
              const SizedBox(width: 12),
              Expanded(child: WhatsAppButton(phone: shop.phone)),
            ]),
          ],
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('مراجعة طلبك'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 34),
        children: [
          _shopSummary(shop),
          const SizedBox(height: 26),
          if (widget.selected.isNotEmpty) ...[
            const SectionTitle(title: 'مراجعة طلبك'),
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
          _field(
            controller: address,
            label: 'عنوان التوصيل في أشمون',
            hint: 'الشارع وعلامة مميزة قرب المنزل',
            icon: Icons.location_on_outlined,
          ),
          const SizedBox(height: 13),
          OutlinedButton.icon(
            onPressed: locating
                ? null
                : () async {
                    setState(() => locating = true);
                    try {
                      var perm = await Geolocator.checkPermission();
                      if (perm == LocationPermission.denied) {
                        perm = await Geolocator.requestPermission();
                      }
                      final pos = await Geolocator.getCurrentPosition()
                          .timeout(const Duration(seconds: 8));
                      if (mounted) {
                        setState(() {
                          customerLat = pos.latitude;
                          customerLng = pos.longitude;
                        });
                      }
                    } catch (_) {
                      _msg('مش قادر أحدد موقعك، اكتب العنوان بس وهيمشي');
                    } finally {
                      if (mounted) setState(() => locating = false);
                    }
                  },
            icon: Icon(customerLat == null
                ? Icons.my_location_outlined
                : Icons.check_circle_outlined),
            label: Text(
              locating
                  ? 'جاري تحديد موقعك...'
                  : customerLat == null
                      ? 'حدد موقعي على الخريطة (اختياري)'
                      : 'تم تحديد موقعك على الخريطة',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(height: 26),
          SectionTitle(
            title: widget.selected.isEmpty ? 'اكتب طلبك' : 'إضافة أخرى؟ (اختياري)',
            subtitle: widget.selected.isEmpty
                ? null
                : 'أي منتج غير موجود في القائمة اكتبه هنا',
          ),
          _field(
            controller: note,
            label: 'تفاصيل الطلب',
            hint: 'مثال: وأريد خبزًا بلديًا إن كان متوفرًا',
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
                : const Icon(Icons.send_outlined),
            label: Text(busy ? 'جاري الإرسال...' : 'تأكيد الطلب الآن ←',
                    maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          const SizedBox(height: 12),
          Text(
            'بعد إرسال الطلب سيظهر زر الاتصال بالمحل لتأكيد التفاصيل، ثم يمكنك متابعة التوصيل.',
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
              Icons.delivery_dining_outlined,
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
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(
                  'طلب توصيل${shop.etaMinutes == null ? '' : ' • ${shop.etaMinutes} دقيقة تقريبًا'}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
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
    final fee = widget.shop.deliveryFee ?? 0;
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
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style:
                                const TextStyle(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 3),
                        Text('${money(e.product.price)} × ${e.quantity}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: kMuted, fontSize: 13)),
                      ],
                    ),
                  ),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 84),
                    child: Text(money(e.product.price * e.quantity),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
          const Divider(),
          const SizedBox(height: 12),
          _totalRow('المجموع الفرعي', money(_total)),
          const SizedBox(height: 8),
          _totalRow('رسوم التوصيل', fee == 0 ? 'حسب المحل' : money(fee)),
          const SizedBox(height: 12),
          Row(
            children: [
              const Expanded(
                child: Text('الإجمالي',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              ),
              Flexible(
                child: Text(money(_total + fee),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: kGreen)),
              ),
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
                    'طريقة الدفع: نقدًا عند الاستلام',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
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
        Expanded(
            child: Text(label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: kMuted))),
        Flexible(
            child: Text(value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: const TextStyle(fontWeight: FontWeight.w600))),
      ],
    );
  }
}
